import 'package:flutter/widgets.dart';

import '../parser/parsers/padding_parser.dart';
import '../parser/parsers/sizing_parser.dart';
import '../parser/wind_class_facts.dart';
import '../parser/wind_parser.dart';
import '../parser/wind_style.dart';
import '../theme/wind_theme.dart';
import '../theme/wind_theme_data.dart';
import '../utils/wind_logger.dart';
import '../utils/wind_perf_counters.dart';

/// [className] with the theme's aliases expanded as the parsers see them, for
/// a decision read from the className text.
///
/// The theme is read only for a non-null className, so a widget styled
/// through `style` alone takes no theme dependency.
String? wExpandThemeAliases(BuildContext context, String? className) {
  if (className == null) return null;
  final WindThemeData? theme = WindTheme.maybeDataOf(context);
  return theme == null
      ? className
      : WindParser.expandedClassName(className, theme);
}

/// Whether the padding needs the containing block's width: [styles] carries a
/// percentage, or [className] names one under any prefix. Reading the text
/// keeps the tree when a `dark:` or `md:` flips.
bool wNeedsPercentPadding(
  BuildContext context, {
  required String? className,
  required WindStyle styles,
}) {
  return styles.paddingFraction != null ||
      (className != null &&
          WindClassFacts.of(wExpandThemeAliases(context, className)!)
              .hasPercentPadding);
}

/// [wNeedsPercentPadding] for a percentage `min-*` or `max-*`. [base] is the
/// widget's `style:`, whose percentage a class can take over in one state and
/// give back in the next.
bool wNeedsPercentLimits(
  BuildContext context, {
  required String? className,
  required WindStyle styles,
  required WindStyle? base,
}) {
  return styles.hasPercentLimit ||
      (base?.hasPercentLimit ?? false) ||
      (className != null &&
          WindClassFacts.of(wExpandThemeAliases(context, className)!)
              .hasPercentLimit);
}

/// Hands [builder] the [styles] with the percentages of the containing block
/// resolved: the padding against the offered width, and the `min-*` and
/// `max-*` limits against the offered width and height. An unbounded width (a
/// `Row` child, a horizontal scroll, an `absolute` child) takes the screen's;
/// an unbounded height leaves the height limits out.
///
/// The resolved padding is `EdgeInsets.zero` at a zero width, and [builder]
/// has to keep its `Padding` then: the width changes without a rebuild from
/// above, so dropping the wrapper would remount the content. Likewise for the
/// box of a limit that is off.
///
/// It runs at layout, after the trace was printed, and on every relayout, so
/// the builder receives no logger, and only its first pass after this
/// build counts toward the perf counters.
Widget wPercentLayout({
  required WindStyle styles,
  required WindLogger? logger,
  required Widget Function(
    BuildContext context,
    WindStyle styles,
    WindLogger? logger,
  )
  builder,
}) {
  logger?.wrapWith(
    "LayoutBuilder",
    "percentages of the containing block: padding ${styles.paddingFraction}, "
        "limits ${styles.minWidthFraction}/${styles.maxWidthFraction} x "
        "${styles.minHeightFraction}/${styles.maxHeightFraction}",
  );
  WindPerfCounters.recordWrapperEmission('LayoutBuilder');
  bool counted = false;

  return LayoutBuilder(
    builder: (BuildContext context, BoxConstraints constraints) {
      Widget resolved() {
        final double width;
        if (constraints.hasBoundedWidth) {
          width = constraints.maxWidth;
        } else {
          width = MediaQuery.sizeOf(context).width;
          WindPerfCounters.recordInheritedRead(
            WindInheritedRead.mediaQuerySize,
          );
        }

        WindStyle at = styles;
        if (at.paddingFraction != null) at = at.resolvePercentPadding(width);
        if (at.hasPercentLimit) {
          at = at.resolvePercentLimits(width, constraints.maxHeight);
        }

        return builder(context, at, null);
      }

      if (counted) return WindPerfCounters.untracked(resolved);
      counted = true;
      return resolved();
    },
  );
}

/// [className] without its percentage padding classes, for a widget that
/// resolves no percentage: left in, they would win their sides and set them
/// to 0. A className without one is returned as given.
String wWithoutPercentPadding(BuildContext context, String className) {
  final String expanded = wExpandThemeAliases(context, className)!;
  // Not [WindClassFacts.hasPercentPadding], which leaves out `[0%]`.
  if (!WindClassFacts.of(expanded).mentionsPercent) return className;
  final String kept = PaddingParser.withoutPercentTokens(expanded);
  return kept == expanded ? className : kept;
}

/// [wWithoutPercentPadding] for the percentage `min-*` and `max-*` classes: left
/// in, they would win their limit and leave it unset.
String wWithoutPercentLimits(BuildContext context, String className) {
  final String expanded = wExpandThemeAliases(context, className)!;
  if (!WindClassFacts.of(expanded).mentionsPercent) return className;
  final String kept = SizingParser.withoutPercentLimitTokens(expanded);
  return kept == expanded ? className : kept;
}

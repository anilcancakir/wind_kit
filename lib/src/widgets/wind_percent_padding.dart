import 'package:flutter/widgets.dart';

import '../parser/parsers/padding_parser.dart';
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

/// Hands [builder] the [styles] with the percentage padding resolved against
/// the offered width, or the screen's when that is unbounded (a `Row` child,
/// a horizontal scroll, an `absolute` child).
///
/// The resolved padding is `EdgeInsets.zero` at a zero width, and [builder]
/// has to keep its `Padding` then: the width changes without a rebuild from
/// above, so dropping the wrapper would remount the content.
///
/// It runs at layout, after the trace was printed, and on every relayout, so
/// the logger it receives writes nowhere, and only its first pass after this
/// build counts toward the perf counters.
Widget wPercentPadding({
  required WindStyle styles,
  required WindLogger logger,
  required String widgetName,
  required Widget Function(
    BuildContext context,
    WindStyle styles,
    WindLogger logger,
  )
  builder,
}) {
  logger.wrapWith(
    "LayoutBuilder",
    "padding ${styles.padding} + ${styles.paddingFraction} of the width",
  );
  WindPerfCounters.recordWrapperEmission('LayoutBuilder');
  final WindLogger layoutLogger = WindLogger(
    debug: false,
    widgetName: widgetName,
  );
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

        return builder(
          context,
          styles.resolvePercentPadding(width),
          layoutLogger,
        );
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

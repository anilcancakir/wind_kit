import 'package:flutter/widgets.dart';

import '../parser/wind_class_facts.dart';
import '../parser/wind_parser.dart';
import '../parser/wind_style.dart';
import '../state/wind_flex_overflow_scope.dart';
import '../utils/wind_logger.dart';
import '../utils/wind_perf_counters.dart';
import 'wind_percent_padding.dart';

/// [box] in the `Expanded` or `Flexible` that [styles] asks for, or [box]
/// itself. An `absolute` box is out of the flow and takes neither.
Widget wFlexWrap(WindStyle styles, Widget box, {WindLogger? logger}) {
  if (styles.positionType == WindPositionType.absolute) return box;
  if (styles.flex != null) {
    logger?.wrapWith("Expanded", "flex: ${styles.flex}");
    WindPerfCounters.recordWrapperEmission('Expanded');

    return Expanded(flex: styles.flex!, child: box);
  }
  if (styles.flexFit == null) return box;

  final int weight = styles.flexLooseWeight ?? 1;
  logger?.wrapWith("Flexible", "flex: $weight, fit: ${styles.flexFit}");
  WindPerfCounters.recordWrapperEmission('Flexible');

  return Flexible(flex: weight, fit: styles.flexFit!, child: box);
}

/// [child] with the flex wrapper of [owner] around it, for a [child] that puts
/// boxes of its own between [owner] and the flex: an anchor, a `Semantics`.
///
/// A `ParentDataWidget` has to reach its flex through components only, so the
/// wrapper [owner] would put on itself asserts from in there. [owner] finds
/// the [WindFlexTakenScope] put here and leaves its own off.
///
/// The classes are read blind to every anchor, with [states] as the only
/// active ones, so a `hover:`, `focus:` or `active:` flex class is not
/// followed: the wrapper would come and go with the pointer and remount the
/// subtree.
Widget wFlexOutside(
  BuildContext context, {
  required Widget owner,
  required String? className,
  required WindStyle? style,
  required Set<String> Function() states,
  required Widget child,
}) {
  final bool mayFlex =
      style?.flex != null ||
      style?.flexFit != null ||
      (className != null &&
          WindClassFacts.of(wExpandThemeAliases(context, className)!)
              .selfWrapsInFlex);
  if (!mayFlex || WindFlexTakenScope.covers(context, owner)) return child;

  // The scope goes on whether or not a wrapper does, so a breakpoint that
  // turns the flex class on leaves [owner] nothing to add from in there.
  final Widget scoped = WindFlexTakenScope(owner: owner, child: child);
  if (WindFlexOverflowScope.maybeOf(context)?.skipExpanded ?? false) {
    return scoped;
  }

  final WindStyle styles = className == null
      ? style!
      : WindParser.parseBlind(
          className,
          context,
          states: states(),
          baseStyle: style,
        );

  return styles.isHidden ? scoped : wFlexWrap(styles, scoped);
}

/// Marks the widget whose flex wrapper [wFlexOutside] put further out.
class WindFlexTakenScope extends InheritedWidget {
  const WindFlexTakenScope({
    super.key,
    required this.owner,
    required super.child,
  });

  final Widget owner;

  /// Whether [box] itself, not an ancestor of it, has its wrapper further out.
  static bool covers(BuildContext context, Widget box) => identical(
    context.dependOnInheritedWidgetOfExactType<WindFlexTakenScope>()?.owner,
    box,
  );

  /// The answer changes only with [owner], and a new owner rebuilds anyway.
  @override
  bool updateShouldNotify(WindFlexTakenScope oldWidget) => false;
}

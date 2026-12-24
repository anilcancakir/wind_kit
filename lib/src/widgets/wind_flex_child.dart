import 'package:flutter/widgets.dart';

import '../parser/wind_class_facts.dart';
import '../parser/wind_parser.dart';
import '../parser/wind_style.dart';
import '../state/wind_anchor_state_provider.dart';
import '../state/wind_flex_overflow_scope.dart';
import '../utils/wind_logger.dart';
import '../utils/wind_perf_counters.dart';
import 'w_anchor.dart';
import 'w_div.dart';
import 'w_text.dart';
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
  if (!_mayFlex(context, className, style) ||
      WindFlexTakenScope.covers(context, owner)) {
    return child;
  }

  // The scope goes on whether or not a wrapper does, so a breakpoint that
  // turns the flex class on leaves [owner] nothing to add from in there.
  final Widget scoped = WindFlexTakenScope(owner: owner, child: child);
  if (WindFlexOverflowScope.maybeOf(context)?.skipExpanded ?? false) {
    return scoped;
  }

  final WindStyle? styles = _activeFlex(context, className, style, states);

  return styles == null ? scoped : wFlexWrap(styles, scoped);
}

/// What [anchor] hands [wFlexOutside]: the `WDiv` or `WText` under it, whose
/// flex classes it puts around itself; null for any other child.
({
  Widget owner,
  String? className,
  WindStyle? style,
  Set<String> Function() states,
})?
wAnchorFlexSource(BuildContext context, WAnchor anchor) {
  final Widget child = anchor.child;
  final (String?, WindStyle?, Set<String>?)? box = switch (child) {
    WDiv() => (
      child.className,
      child.style,
      // A div that draws its own anchor never sees the states of this one.
      {...?child.states, if (!child.anchorsItself(context)) ...?anchor.states},
    ),
    WText() => (child.className, child.style, child.states),
    _ => null,
  };
  if (box == null) return null;
  final (String? className, WindStyle? style, Set<String>? states) = box;

  return (
    owner: child,
    className: className,
    style: style,
    states: () => {
      ...?states,
      if (anchor.isDisabled ||
          (!anchor.hasGestures &&
              (WindAnchorStateProvider.restingOf(context)?.isDisabled ??
                  false)))
        'disabled',
    },
  );
}

/// Whether [anchor] puts a flex wrapper around itself in this context, for a
/// flex around it to leave its own off.
///
/// Reads no [WindFlexOverflowScope]: a parent asks from above the scope it
/// publishes, so it has to apply its own scroll state.
bool wAnchorTakesFlex(BuildContext context, WAnchor anchor) {
  final source = wAnchorFlexSource(context, anchor);

  return source != null &&
      _mayFlex(context, source.className, source.style) &&
      _activeFlex(context, source.className, source.style, source.states) !=
          null;
}

/// Whether any class or [style] field could ask for a wrapper, under any
/// prefix, so the rest skip the parse.
bool _mayFlex(BuildContext context, String? className, WindStyle? style) =>
    style?.flex != null ||
    style?.flexFit != null ||
    (className != null &&
        WindClassFacts.of(wExpandThemeAliases(context, className)!)
            .selfWrapsInFlex);

/// The style [wFlexWrap] wraps by right now, or null when it adds nothing.
WindStyle? _activeFlex(
  BuildContext context,
  String? className,
  WindStyle? style,
  Set<String> Function() states,
) {
  final WindStyle styles = className == null
      ? style!
      : WindParser.parseBlind(
          className,
          context,
          states: states(),
          baseStyle: style,
        );
  final bool takesNone =
      styles.isHidden ||
      styles.positionType == WindPositionType.absolute ||
      (styles.flex == null && styles.flexFit == null);

  return takesNone ? null : styles;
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

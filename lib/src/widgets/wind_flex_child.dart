import 'package:flutter/widgets.dart';

import '../parser/wind_class_facts.dart';
import '../parser/wind_parser.dart';
import '../parser/wind_style.dart';
import '../state/wind_anchor_state_provider.dart';
import '../state/wind_flex_overflow_scope.dart';
import '../utils/wind_logger.dart';
import '../utils/wind_perf_counters.dart';
import 'w_anchor.dart';
import 'w_badge.dart';
import 'w_button.dart';
import 'w_card.dart';
import 'w_checkbox.dart';
import 'w_code_input.dart';
import 'w_date_picker.dart';
import 'w_div.dart';
import 'w_form_checkbox.dart';
import 'w_form_date_picker.dart';
import 'w_form_input.dart';
import 'w_form_select.dart';
import 'w_icon.dart';
import 'w_image.dart';
import 'w_input.dart';
import 'w_popover.dart';
import 'w_radio.dart';
import 'w_select.dart';
import 'w_spacer.dart';
import 'w_svg.dart';
import 'w_switch.dart';
import 'w_tabs.dart';
import 'w_text.dart';
import 'w_tooltip.dart';
import 'w_wheel_picker.dart';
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
  if (WindFlexTakenScope.covers(context, owner)) return child;

  // The scope goes on whether or not a wrapper does, so a breakpoint or a new
  // className that turns the flex class on leaves [owner] nothing to add from
  // in there, and adds no widget around it (#470).
  final Widget scoped = WindFlexTakenScope(owner: owner, child: child);
  if (!_mayFlex(context, className, style) ||
      (WindFlexOverflowScope.maybeOf(context)?.skipExpanded ?? false)) {
    return scoped;
  }

  final WindStyle? styles = wActiveFlex(
    _blindStyle(context, className, style, states()),
  );

  return styles == null ? scoped : wFlexWrap(styles, scoped);
}

/// What [anchor] hands [wFlexOutside]: the `WDiv` or `WText` under it, whose
/// flex classes it puts around itself; null for any other child. [drawn] is the
/// box asked about where it is not the child itself.
({
  Widget owner,
  String? className,
  WindStyle? style,
  Set<String> Function() states,
})?
wAnchorFlexSource(BuildContext context, WAnchor anchor, [Widget? drawn]) {
  final Widget child = drawn ?? anchor.child;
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
      if (_anchorDisables(context, anchor)) 'disabled',
    },
  );
}

/// Whether what [anchor] draws reads `disabled`, from it or through it.
bool _anchorDisables(BuildContext context, WAnchor anchor) =>
    anchor.isDisabled ||
    (!anchor.hasGestures &&
        (WindAnchorStateProvider.restingOf(context)?.isDisabled ?? false));

/// Whether `hidden` leaves [child] without a box of any size now, alone or
/// under a `WAnchor`, under the states the child itself reads. A `WDiv`,
/// `WText`, `WCard`, `WBadge`, `WImage`, `WIcon`, `WSvg` or `WSpacer` does that;
/// a button or an input draws itself under `hidden` too, and a widget of the
/// app cannot be asked.
bool wDrawsNothing(BuildContext context, Widget child) {
  final WAnchor? anchor = child is WAnchor ? child : null;
  final Widget box = switch (anchor?.child ?? child) {
    // Each draws one div from its className.
    WCard(:final className) ||
    WBadge(:final className) => WDiv(className: className),
    final Widget other => other,
  };
  final (String? className, WindStyle? style) = switch (box) {
    WDiv(:final className, :final style) ||
    WText(:final className, :final style) => (className, style),
    WSpacer(:final className) ||
    WImage(:final className) ||
    WIcon(:final className) ||
    WSvg(:final className) => (className, null),
    _ => (null, null),
  };
  // First, so a child that never names `hidden` costs no parse.
  if (!(style?.isHidden ?? false) &&
      !(className != null &&
          WindClassFacts.of(wExpandThemeAliases(context, className)!)
              .mentionsHidden)) {
    return false;
  }

  Set<String>? blind = anchor != null
      ? wAnchorFlexSource(context, anchor, box)?.states() ??
            {
              // A leaf reads its own states under an anchor too.
              ...?switch (box) {
                WImage(:final states) ||
                WIcon(:final states) ||
                WSvg(:final states) => states,
                _ => null,
              },
              if (_anchorDisables(context, anchor)) 'disabled',
            }
      : box is WDiv
      ? box.anchoredFlexStates(context)?.call()
      : null;
  // An anchor without gestures takes over the primary focus of the one around
  // it, and its press unless it is disabled. A flex class is read under
  // neither, so only this asks.
  if (blind != null && !(anchor?.hasGestures ?? false)) {
    if (WindAnchorStateProvider.restingOf(context)?.hasPrimaryFocus ?? false) {
      blind = {...blind, 'focus'};
    }
    // Only a child that names `active:` is rebuilt for a press, which comes
    // with every tap and scroll.
    if (!(anchor?.isDisabled ?? false) &&
        className != null &&
        WindClassFacts.of(wExpandThemeAliases(context, className)!)
            .mentionsActive &&
        (WindAnchorStateProvider.of(context)?.isPressed ?? false)) {
      blind = {...blind, 'active'};
    }
  }
  final WindStyle styles = blind != null
      ? _blindStyle(context, className, style, blind)
      : className == null
      ? style!
      : WindParser.parse(
          className,
          context,
          baseStyle: style,
          states: switch (box) {
            WDiv(:final states) => {
              ...?states,
              ...?WindAnchorStateProvider.restingOf(context)?.customStates,
            },
            WText(:final states) ||
            WImage(:final states) ||
            WIcon(:final states) ||
            WSvg(:final states) => {...?states},
            _ => null,
          },
        );

  return styles.isHidden;
}

/// Whether the flex class of [child], a direct child of the flex built in
/// [context], is on right now, or null for a widget that cannot be asked.
///
/// The one answer a row and a column judge a child by. Each case reads the
/// states the child itself reads, so a child that is on wraps itself in
/// `Expanded` or `Flexible` and one that is off does not; a `WButton` is the
/// exception, it reads no flex class and never wraps itself. The focus inside
/// a `WInput` or a `WCodeInput` is its own: a parent does not see it.
///
/// Reads no [WindFlexOverflowScope]: a parent asks from above the scope it
/// publishes, so it has to apply its own scroll state.
bool? wFlexIsOn(BuildContext context, Widget child) =>
    switch (wFlexStatus(context, child)) {
      null => null,
      final WindFlexStatus status => status == WindFlexStatus.on,
    };

/// What the classes of [child] make of it in its flex now, or null for a
/// widget that cannot be asked ([wFlexIsOn]).
WindFlexStatus? wFlexStatus(
  BuildContext context,
  Widget child,
) => switch (child) {
  WDiv(:final className, :final style) => _statusOf(
    context,
    className,
    style,
    blindStates: () => child.anchoredFlexStates(context)?.call(),
    states: () => {
      ...?child.states,
      ...?WindAnchorStateProvider.restingOf(context)?.customStates,
    },
  ),
  // Each draws one div from its className. What a badge puts before it names
  // no flex class.
  WCard(:final className) ||
  WBadge(:final className) ||
  WWheelPicker(
    :final className,
  ) => wFlexStatus(context, WDiv(className: className)),
  WText(:final className, :final style, :final states) => _statusOf(
    context,
    className,
    style,
    states: () => {...?states},
  ),
  WAnchor() => switch (wAnchorFlexSource(context, child)) {
    null => WindFlexStatus.off,
    final source => _statusOf(
      context,
      source.className,
      source.style,
      blindStates: source.states,
    ),
  },
  WCheckbox(:final className) => _statusOf(
    context,
    className,
    null,
    blindStates: () => child.activeStates(context),
  ),
  WRadio(:final className) => _statusOf(
    context,
    className,
    null,
    blindStates: () => child.activeStates,
  ),
  WSwitch(:final className) => _statusOf(
    context,
    className,
    null,
    blindStates: () => child.activeStates,
  ),
  WButton(:final className) => _statusOf(
    context,
    className,
    null,
    neverHides: true,
    blindStates: () => child.activeStates,
  ),
  WInput(:final className) => _statusOf(
    context,
    className,
    null,
    neverHides: true,
    states: () => {
      ...?child.states,
      if (!child.enabled) 'disabled',
      if (child.readOnly) 'readonly',
    },
  ),
  WCodeInput(:final className) => _statusOf(
    context,
    className,
    null,
    states: () => const {},
  ),
  // The outermost widget of each is a box, whatever its classes: a wrapper it
  // draws sits below that. A `FormField` puts a `Semantics` around its content.
  WIcon() ||
  WImage() ||
  WSvg() ||
  WSpacer() ||
  WTabs() ||
  WTooltip() ||
  WPopover() ||
  WSelect() ||
  WDatePicker() ||
  WFormInput() ||
  WFormSelect() ||
  WFormMultiSelect() ||
  WFormCheckbox() ||
  WFormDatePicker() => WindFlexStatus.off,
  _ => null,
};

/// What the flex class of a child does now.
enum WindFlexStatus {
  /// It gives the child a share.
  on,

  /// It gives none, or there is no flex class.
  off,

  /// The child has a flex class and is hidden.
  hidden,

  /// The child has a flex class and is `absolute`, out of the flow.
  absolute,
}

/// The [WindFlexStatus] of [className] over [style]: under [blindStates] alone
/// when it answers any, else under [states] and whatever the enclosing anchor
/// holds. A widget that [neverHides] draws itself and keeps its flex class
/// under `hidden` and `absolute`.
WindFlexStatus _statusOf(
  BuildContext context,
  String? className,
  WindStyle? style, {
  Set<String>? Function()? blindStates,
  Set<String> Function()? states,
  bool neverHides = false,
}) {
  // First, so a child without a flex class costs no look at an anchor.
  if (!_mayFlex(context, className, style)) return WindFlexStatus.off;

  final Set<String>? blind = blindStates?.call();
  final WindStyle styles = blind != null
      ? _blindStyle(context, className, style, blind)
      : className == null
      ? style!
      : WindParser.parse(
          className,
          context,
          baseStyle: style,
          states: states!(),
        );
  if (!neverHides && styles.isHidden) return WindFlexStatus.hidden;
  if (!neverHides && styles.positionType == WindPositionType.absolute) {
    return WindFlexStatus.absolute;
  }

  return styles.flex == null && styles.flexFit == null
      ? WindFlexStatus.off
      : WindFlexStatus.on;
}

/// Whether any class or [style] field could ask for a wrapper, under any
/// prefix, so the rest skip the parse.
bool _mayFlex(BuildContext context, String? className, WindStyle? style) =>
    style?.flex != null ||
    style?.flexFit != null ||
    (className != null &&
        WindClassFacts.of(wExpandThemeAliases(context, className)!)
            .selfWrapsInFlex);

/// The style [className] over [style] gives with [states] as the only active
/// ones.
WindStyle _blindStyle(
  BuildContext context,
  String? className,
  WindStyle? style,
  Set<String> states,
) => className == null
    ? style!
    : WindParser.parseBlind(
        className,
        context,
        states: states,
        baseStyle: style,
      );

/// [styles] when a box drawn with them takes a flex wrapper, null for one that
/// asks for none, is hidden or has left the flow.
WindStyle? wActiveFlex(WindStyle styles) {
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

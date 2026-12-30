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

/// [box] in the `Expanded` or `Flexible` that [styles] asks for, under [key],
/// or [box] itself. An `absolute` box is out of the flow and takes neither.
Widget wFlexWrap(WindStyle styles, Widget box, {Key? key, WindLogger? logger}) {
  if (styles.positionType == WindPositionType.absolute) return box;
  if (styles.flex != null) {
    logger?.wrapWith("Expanded", "flex: ${styles.flex}");
    WindPerfCounters.recordWrapperEmission('Expanded');

    return Expanded(key: key, flex: styles.flex!, child: box);
  }
  if (styles.flexFit == null) return box;

  final int weight = styles.flexLooseWeight ?? 1;
  logger?.wrapWith("Flexible", "flex: $weight, fit: ${styles.flexFit}");
  WindPerfCounters.recordWrapperEmission('Flexible');

  return Flexible(key: key, flex: weight, fit: styles.flexFit!, child: box);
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
/// followed: outside a flex `WDiv` the wrapper would come and go with the
/// pointer and remount the subtree. Inside one the flex puts the share on
/// ([wFlexShare]) and reads it the same way.
Widget wFlexOutside(
  BuildContext context, {
  required Widget owner,
  required String? className,
  required WindStyle? style,
  required Set<String> Function() states,
  required Widget child,
}) {
  final WindFlexTakenScope? taken = WindFlexTakenScope.over(context, owner);
  if (taken != null && !taken.fromFlex) return child;

  // The scope goes on whether or not a wrapper does, so a breakpoint or a new
  // className that turns the flex class on, here or in the flex around this,
  // adds and drops no widget around [child] (#470).
  final Widget scoped = WindFlexTakenScope(owner: owner, child: child);
  if (taken != null ||
      !_mayFlex(context, className, style) ||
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
/// states the child itself reads, so a child that is on takes an `Expanded` or
/// `Flexible` and one that is off does not; a `WButton` is the exception, it
/// reads no flex class and never wraps itself. The focus inside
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
WindFlexStatus? wFlexStatus(BuildContext context, Widget child) {
  final _FlexSource? source = _flexSourceOf(context, child);
  if (source != null) return _statusOf(context, source);

  return switch (child) {
    // The outermost widget of each is a box, whatever its classes: a wrapper it
    // draws sits below that. A `FormField` puts a `Semantics` around its
    // content.
    WAnchor() ||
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
}

/// The share the flex built in [context] puts around [child] in its place, or
/// null for a child that keeps its own wrapper: one that names no flex class,
/// a kind that never wraps itself (`WButton`, the inputs), a widget that
/// cannot be asked, or one with a [GlobalKey]. That one can move to or from a
/// place where it wraps itself, and an element cannot be moved inside another
/// `Expanded` while it still has its own.
///
/// `box` is what [WindFlexTakenScope] names to leave its wrapper off, [child]
/// or what an anchor holds. `share` is what [wFlexWrap] takes, null while the
/// box would put no wrapper on. It is read under the states the box reads, so
/// the two never disagree.
({Widget box, WindStyle? share})? wFlexShare(
  BuildContext context,
  Widget child,
) {
  final _FlexSource? source = _flexSourceOf(context, child);
  if (child.key is GlobalKey ||
      source == null ||
      !source.wrapsItself ||
      !_mayFlex(context, source.className, source.style)) {
    return null;
  }

  return (box: source.owner, share: wActiveFlex(_stylesOf(context, source)));
}

/// Where the flex class of a child is read from, and under which states.
typedef _FlexSource = ({
  /// The widget that puts the flex wrapper on itself.
  Widget owner,
  String? className,
  WindStyle? style,

  /// The only active states, when it answers any.
  Set<String>? Function()? blindStates,

  /// The states besides those of the enclosing anchor, otherwise.
  Set<String> Function()? states,

  /// Whether it draws itself under `hidden` and `absolute` too.
  bool neverHides,
  bool wrapsItself,
});

/// The [_FlexSource] of [child], or null for one without a flex class to read.
_FlexSource? _flexSourceOf(BuildContext context, Widget child) {
  _FlexSource source({
    required String? className,
    Widget? owner,
    WindStyle? style,
    Set<String>? Function()? blindStates,
    Set<String> Function()? states,
    bool neverHides = false,
    bool wrapsItself = true,
  }) => (
    owner: owner ?? child,
    className: className,
    style: style,
    blindStates: blindStates,
    states: states,
    neverHides: neverHides,
    wrapsItself: wrapsItself,
  );

  switch (child) {
    case WDiv(:final className, :final style):
      return source(
        className: className,
        style: style,
        blindStates: () => child.anchoredFlexStates(context)?.call(),
        states: () => {
          ...?child.states,
          ...?WindAnchorStateProvider.restingOf(context)?.customStates,
        },
      );
    // Each draws one div from its className. What a badge puts before it names
    // no flex class.
    case WCard(:final className) ||
        WBadge(:final className) ||
        WWheelPicker(:final className):
      final _FlexSource div = _flexSourceOf(
        context,
        WDiv(className: className),
      )!;

      return source(
        className: className,
        blindStates: div.blindStates,
        states: div.states,
      );
    case WText(:final className, :final style, :final states):
      return source(
        className: className,
        style: style,
        states: () => {...?states},
      );
    case WAnchor():
      final box = wAnchorFlexSource(context, child);

      return box == null
          ? null
          : source(
              owner: box.owner,
              className: box.className,
              style: box.style,
              blindStates: box.states,
            );
    case WCheckbox(:final className):
      return source(
        className: className,
        blindStates: () => child.activeStates(context),
      );
    case WRadio(:final className):
      return source(
        className: className,
        blindStates: () => child.activeStates,
      );
    case WSwitch(:final className):
      return source(
        className: className,
        blindStates: () => child.activeStates,
      );
    case WButton(:final className):
      return source(
        className: className,
        neverHides: true,
        wrapsItself: false,
        blindStates: () => child.activeStates,
      );
    case WInput(:final className):
      return source(
        className: className,
        neverHides: true,
        wrapsItself: false,
        states: () => {
          ...?child.states,
          if (!child.enabled) 'disabled',
          if (child.readOnly) 'readonly',
        },
      );
    case WCodeInput(:final className):
      return source(
        className: className,
        wrapsItself: false,
        states: () => const {},
      );
    default:
      return null;
  }
}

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

/// The [WindFlexStatus] of [source].
WindFlexStatus _statusOf(BuildContext context, _FlexSource source) {
  // First, so a child without a flex class costs no look at an anchor.
  if (!_mayFlex(context, source.className, source.style)) {
    return WindFlexStatus.off;
  }

  final WindStyle styles = _stylesOf(context, source);
  if (!source.neverHides && styles.isHidden) return WindFlexStatus.hidden;
  if (!source.neverHides && styles.positionType == WindPositionType.absolute) {
    return WindFlexStatus.absolute;
  }

  return styles.flex == null && styles.flexFit == null
      ? WindFlexStatus.off
      : WindFlexStatus.on;
}

/// The style [source] gives now.
WindStyle _stylesOf(BuildContext context, _FlexSource source) {
  final (:String? className, :WindStyle? style) = (
    className: source.className,
    style: source.style,
  );
  final Set<String>? blind = source.blindStates?.call();
  if (blind != null) return _blindStyle(context, className, style, blind);

  return className == null
      ? style!
      : WindParser.parse(
          className,
          context,
          baseStyle: style,
          states: source.states!(),
        );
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

/// Marks the widget whose flex wrapper is further out: [wFlexOutside] put it
/// there, or the flex around it did ([fromFlex]).
class WindFlexTakenScope extends InheritedWidget {
  const WindFlexTakenScope({
    super.key,
    required this.owner,
    this.fromFlex = false,
    required super.child,
  });

  /// Null from a flex that puts no share on now: the widget decides itself.
  final Widget? owner;
  final bool fromFlex;

  static final Expando<Widget> _builtBy = Expando<Widget>();

  /// [box], which [owner] builds to draw itself from its own className: what
  /// covers [owner] covers [box] too.
  static W passOn<W extends Widget>(Widget owner, W box) {
    _builtBy[box] = owner;

    return box;
  }

  /// The nearest scope, when it is about [box] itself and not about an
  /// ancestor of it.
  static WindFlexTakenScope? over(BuildContext context, Widget box) {
    final WindFlexTakenScope? scope = context
        .dependOnInheritedWidgetOfExactType<WindFlexTakenScope>();
    final Widget? owner = scope?.owner;
    if (owner == null) return null;

    return identical(owner, box) || identical(owner, _builtBy[box])
        ? scope
        : null;
  }

  /// Whether [box] has its wrapper further out.
  static bool covers(BuildContext context, Widget box) =>
      over(context, box) != null;

  /// A new [owner] rebuilds anyway; one that comes or goes need not.
  @override
  bool updateShouldNotify(WindFlexTakenScope oldWidget) =>
      (owner == null) != (oldWidget.owner == null);
}

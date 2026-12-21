import 'package:flutter/widgets.dart';

import 'wind_style.dart';

/// Which state-dependent wrappers a className can emit in any of its states.
///
/// A widget builds a wrapper only when its parsed style carries the input
/// (a `DecoratedBox` for a decoration, a `Padding` for a non-zero padding), so
/// a `focus:`, `hover:` or custom state class that adds one changes the depth
/// of the tree and every child below it remounts: a focused input inside a
/// `focus:ring-2` card lost its focus and its `State` (#389). A widget whose
/// className carries a state variant emits each wrapper flagged here at every
/// state instead, with a no-op value (an empty `BoxDecoration`,
/// `EdgeInsets.zero`, an opacity of 1) while the state that needs it is off.
///
/// Resolved once per className and context by `WindParser.parseWithShape`,
/// beside the style, so it covers every combination of the className's
/// states. A className without a state variant has no shape, and its widget
/// keeps the elided tree.
@immutable
class WindStateShape {
  /// Creates a shape from its flags; [WindStateShape.union] is the usual way.
  const WindStateShape({
    this.box = false,
    this.decoration = false,
    this.constraints = false,
    this.constraintsTween = false,
    this.padding = false,
    this.ring = false,
    this.size = false,
    this.margin = false,
    this.text = false,
    this.opacity = false,
    this.cursor = false,
    this.transition = false,
    this.fraction = false,
  });

  /// Some state builds the box: a decoration, a shadow, a ring or a size.
  final bool box;

  /// Some state paints a decoration (a background, a border or a shadow).
  final bool decoration;

  /// Some state constrains the box (`w-*`, `h-*`, `min-*`, `max-*`).
  final bool constraints;

  /// Every state constrains the box with the same bounded axes, so an
  /// animated box can tween its constraints. Otherwise the tween would meet
  /// unbounded and finite bounds on one axis, which `BoxConstraints.lerp`
  /// refuses, and the bounds switch at once instead.
  final bool constraintsTween;

  /// Some state insets the content: a padding or a border width.
  final bool padding;

  /// Some state draws a ring (`WindStyle.ringOutline`).
  final bool ring;

  /// Some state sets an explicit `w-*` or `h-*`.
  final bool size;

  /// Some state sets a margin.
  final bool margin;

  /// Some state sets a text style, alignment, wrap, overflow or line count.
  final bool text;

  /// Some state sets an opacity.
  final bool opacity;

  /// Some state sets a mouse cursor.
  final bool cursor;

  /// Some state sets a `duration-*`, which swaps each static wrapper for its
  /// animated twin.
  final bool transition;

  /// Some state sets a fractional size (`w-full`, `h-1/2`), which a button
  /// turns into a `ConstrainedBox`.
  final bool fraction;

  /// The decoration a held `DecoratedBox` carries while its state is off.
  ///
  /// It paints nothing and never claims a pointer: a plain empty
  /// `BoxDecoration` answers `hitTest` true across its whole rectangle, so an
  /// idle `selected:bg-*` div swallowed the taps of what lies beneath it, and
  /// an idle ring around a rounded box claimed its corners. It lerps as any
  /// `BoxDecoration` does, so a transition still tweens to the live one.
  static const BoxDecoration idleDecoration = _IdleDecoration();

  /// The shape that holds a wrapper whenever one of [styles] needs it.
  factory WindStateShape.union(Iterable<WindStyle> styles) {
    bool decoration = false;
    bool constraints = false;
    bool constraintsTween = styles.isNotEmpty;
    String? bounds;
    bool padding = false;
    bool ring = false;
    bool size = false;
    bool margin = false;
    bool text = false;
    bool opacity = false;
    bool cursor = false;
    bool transition = false;
    bool fraction = false;
    bool ringShadow = false;

    for (final WindStyle style in styles) {
      decoration |=
          style.decoration != null || (style.boxShadow?.isNotEmpty ?? false);
      ringShadow |= style.ringShadow?.isNotEmpty ?? false;
      final bool constrained =
          style.width != null ||
          style.height != null ||
          style.constraints != null;
      constraints |= constrained;
      final String axes = _boundedAxes(style);
      constraintsTween &= constrained && (bounds ?? axes) == axes;
      bounds ??= axes;
      // A percentage padding resolves into the padding at layout, so it pads
      // the box as a pixel one does.
      padding |=
          _insets(style.padding) ||
          _insets(style.paddingFraction) ||
          _insets(style.decoration?.padding);
      ring |= style.ringOutline != null;
      size |= style.width != null || style.height != null;
      margin |= _insets(style.margin);
      text |=
          style.toTextStyle() != const TextStyle() ||
          style.textAlign != null ||
          style.softWrap != null ||
          style.textOverflow != null ||
          style.maxLines != null;
      opacity |= style.opacity != null;
      cursor |= style.mouseCursor != null;
      transition |= style.transitionDuration != null;
      fraction |= style.widthFactor != null || style.heightFactor != null;
    }

    return WindStateShape(
      box: decoration || ringShadow || constraints || ring,
      decoration: decoration,
      constraints: constraints,
      constraintsTween: constraintsTween,
      padding: padding,
      ring: ring,
      size: size,
      margin: margin,
      text: text,
      opacity: opacity,
      cursor: cursor,
      transition: transition,
      fraction: fraction,
    );
  }

  /// This shape for a widget that also carries [base] under its className.
  ///
  /// A base field holds its wrapper in every state, since a className can
  /// override its value but never remove it, so its own flags join this
  /// shape's without a reparse. Only the constraints tween is lost when both
  /// constrain the box, because which axes the mix bounds is not known.
  WindStateShape withBase(WindStyle base) {
    final WindStateShape own = WindStateShape.union([base]);

    return WindStateShape(
      box: box || own.box,
      decoration: decoration || own.decoration,
      constraints: constraints || own.constraints,
      constraintsTween: own.constraints ? !constraints : constraintsTween,
      padding: padding || own.padding,
      ring: ring || own.ring,
      size: size || own.size,
      margin: margin || own.margin,
      text: text || own.text,
      opacity: opacity || own.opacity,
      cursor: cursor || own.cursor,
      transition: transition || own.transition,
      fraction: fraction || own.fraction,
    );
  }

  /// Which axes [style] bounds the box on, as `WDiv` combines its size and
  /// its `min-*` and `max-*` constraints.
  static String _boundedAxes(WindStyle style) {
    final BoxConstraints? limits = style.constraints;
    bool bounded(double? size, double? max) =>
        (max?.isFinite ?? false) || (size?.isFinite ?? false);

    return '${bounded(style.width, limits?.maxWidth)}:'
        '${bounded(style.height, limits?.maxHeight)}';
  }

  static bool _insets(EdgeInsetsGeometry? insets) =>
      insets != null && insets != EdgeInsets.zero;
}

/// An empty [BoxDecoration] that no pointer hits; see
/// [WindStateShape.idleDecoration].
class _IdleDecoration extends BoxDecoration {
  const _IdleDecoration();

  @override
  bool hitTest(Size size, Offset position, {TextDirection? textDirection}) =>
      false;
}

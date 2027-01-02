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
    this.scale = false,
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

  /// Every state hands the box constraints whose minimum and maximum are
  /// finite on the same sides, so an animated box can tween them. Otherwise
  /// the tween would meet an infinite and a finite bound, which
  /// `BoxConstraints.lerp` refuses, and the bounds switch at once instead.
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

  /// Some state scales the box.
  final bool scale;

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
    bool scale = false;
    bool cursor = false;
    bool transition = false;
    bool fraction = false;
    bool ringShadow = false;

    for (final WindStyle style in styles) {
      decoration |=
          style.decoration != null || (style.boxShadow?.isNotEmpty ?? false);
      ringShadow |= style.ringShadow?.isNotEmpty ?? false;
      constraints |=
          style.width != null ||
          style.height != null ||
          style.constraints != null ||
          style.hasPercentLimit;
      final String finite = _finiteBounds(style);
      constraintsTween &= (bounds ?? finite) == finite;
      bounds ??= finite;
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
      scale |= style.scale != null;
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
      scale: scale,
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
  /// size the box, because which bounds the mix makes finite is not known.
  WindStateShape withBase(WindStyle base) {
    final WindStateShape own = WindStateShape.union([base]);
    final bool baseSizes = own.constraints || own.fraction;

    return WindStateShape(
      box: box || own.box,
      decoration: decoration || own.decoration,
      constraints: constraints || own.constraints,
      constraintsTween: baseSizes
          ? !(constraints || fraction)
          : constraintsTween,
      padding: padding || own.padding,
      ring: ring || own.ring,
      size: size || own.size,
      margin: margin || own.margin,
      text: text || own.text,
      opacity: opacity || own.opacity,
      scale: scale || own.scale,
      cursor: cursor || own.cursor,
      transition: transition || own.transition,
      fraction: fraction || own.fraction,
    );
  }

  /// Which of the minimum and maximum width and height of the constraints a
  /// `WDiv` box receives under [style] are finite.
  ///
  /// It cuts the size to the `min-*` and `max-*` bounds as `WDiv` does, and
  /// a held box without either receives an empty `BoxConstraints`. A full
  /// factor (`w-full`) then tightens its axis to an infinite size, which
  /// clamps both bounds to the maximum, so a size beside it stays.
  static String _finiteBounds(WindStyle style) {
    BoxConstraints limits = style.constraints ?? const BoxConstraints();
    // A partial fraction takes its limits to the box around the share, which
    // leaves this one without bounds on that axis.
    if (style.widthFactor != null && style.widthFactor != 1.0) {
      limits = limits.copyWith(minWidth: 0, maxWidth: double.infinity);
    }
    if (style.heightFactor != null && style.heightFactor != 1.0) {
      limits = limits.copyWith(minHeight: 0, maxHeight: double.infinity);
    }

    final BoxConstraints bounds = limits
        .tighten(width: style.width, height: style.height)
        .tighten(
          width: style.widthFactor == 1.0 ? double.infinity : null,
          height: style.heightFactor == 1.0 ? double.infinity : null,
        );

    return [
      bounds.minWidth,
      bounds.maxWidth,
      bounds.minHeight,
      bounds.maxHeight,
    ].map((double bound) => bound.isFinite).join(':');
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

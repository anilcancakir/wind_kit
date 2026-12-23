import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Gives [child] a fraction of the width the parent offers, or leaves it at
/// its own width where the parent offers no bound.
///
/// What a width fraction on a text composes to. A text sits directly in rows
/// and horizontal scrolls, whose width is unbounded, and the `SizedBox` and
/// `FractionallySizedBox` a `WDiv` uses fail there.
class WindFractionWidthBox extends SingleChildRenderObjectWidget {
  /// Creates a [WindFractionWidthBox].
  const WindFractionWidthBox({
    super.key,
    required this.factor,
    required this.limits,
    required super.child,
  });

  /// The share of the offered width, `1.0` for `w-full`; null while the class
  /// that sets it is inactive, which leaves the child at its own width.
  final double? factor;

  /// The `min-w-*` and `max-w-*` that cut the share.
  final BoxConstraints limits;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderFractionWidth(factor, limits);

  @override
  void updateRenderObject(
    BuildContext context,
    covariant RenderObject renderObject,
  ) {
    (renderObject as _RenderFractionWidth)
      ..factor = factor
      ..limits = limits;
  }
}

class _RenderFractionWidth extends RenderProxyBox {
  _RenderFractionWidth(this._factor, this._limits);

  double? _factor;
  set factor(double? value) {
    if (value == _factor) return;
    _factor = value;
    markNeedsLayout();
  }

  BoxConstraints _limits;
  set limits(BoxConstraints value) {
    if (value == _limits) return;
    _limits = value;
    markNeedsLayout();
  }

  double _share(double offered) {
    final double? factor = _factor;

    return factor != null && offered.isFinite
        ? math.min(offered, _limits.constrainWidth(offered * factor))
        : offered;
  }

  BoxConstraints _within(BoxConstraints constraints) =>
      _factor != null && constraints.hasBoundedWidth
      ? constraints.tighten(width: _share(constraints.maxWidth))
      : constraints;

  @override
  double computeMinIntrinsicHeight(double width) =>
      super.computeMinIntrinsicHeight(_share(width));

  @override
  double computeMaxIntrinsicHeight(double width) =>
      super.computeMaxIntrinsicHeight(_share(width));

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      super.computeDryLayout(_within(constraints));

  @override
  double? computeDryBaseline(
    BoxConstraints constraints,
    TextBaseline baseline,
  ) => super.computeDryBaseline(_within(constraints), baseline);

  @override
  void performLayout() {
    final RenderBox text = child!;
    text.layout(_within(constraints), parentUsesSize: true);
    size = text.size;
  }
}

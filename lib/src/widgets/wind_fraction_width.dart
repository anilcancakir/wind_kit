import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Gives [child] a fraction of the width, and of the height, the parent offers,
/// or leaves an axis as the parent gave it where that axis has no bound.
///
/// What a fraction on a text or an image composes to. Both sit directly in rows
/// and scroll views, whose main axis is unbounded, and the `SizedBox` and
/// `FractionallySizedBox` a `WDiv` uses fail there.
class WindFractionWidthBox extends SingleChildRenderObjectWidget {
  /// Creates a [WindFractionWidthBox].
  const WindFractionWidthBox({
    super.key,
    required this.widthFactor,
    this.heightFactor,
    required this.limits,
    required super.child,
  });

  /// The share of the offered width, `1.0` for `w-full`; null while the class
  /// that sets it is inactive, which leaves the child at its own width.
  final double? widthFactor;

  /// The share of the offered height, `1.0` for `h-full`; null as
  /// [widthFactor] is.
  final double? heightFactor;

  /// The `min-*` and `max-*` that cut a share, each on the axis that has one.
  final BoxConstraints limits;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderFractionSize(widthFactor, heightFactor, limits);

  @override
  void updateRenderObject(
    BuildContext context,
    covariant RenderObject renderObject,
  ) {
    (renderObject as _RenderFractionSize)
      ..widthFactor = widthFactor
      ..heightFactor = heightFactor
      ..limits = limits;
  }
}

class _RenderFractionSize extends RenderProxyBox {
  _RenderFractionSize(this._widthFactor, this._heightFactor, this._limits);

  double? _widthFactor;
  set widthFactor(double? value) {
    if (value == _widthFactor) return;
    _widthFactor = value;
    markNeedsLayout();
  }

  double? _heightFactor;
  set heightFactor(double? value) {
    if (value == _heightFactor) return;
    _heightFactor = value;
    markNeedsLayout();
  }

  BoxConstraints _limits;
  set limits(BoxConstraints value) {
    if (value == _limits) return;
    _limits = value;
    markNeedsLayout();
  }

  double _width(double offered) {
    final double? factor = _widthFactor;

    return factor != null && offered.isFinite
        ? math.min(offered, _limits.constrainWidth(offered * factor))
        : offered;
  }

  double _height(double offered) {
    final double? factor = _heightFactor;

    return factor != null && offered.isFinite
        ? math.min(offered, _limits.constrainHeight(offered * factor))
        : offered;
  }

  BoxConstraints _within(BoxConstraints constraints) => constraints.tighten(
    width: _widthFactor != null && constraints.hasBoundedWidth
        ? _width(constraints.maxWidth)
        : null,
    height: _heightFactor != null && constraints.hasBoundedHeight
        ? _height(constraints.maxHeight)
        : null,
  );

  @override
  double computeMinIntrinsicWidth(double height) =>
      super.computeMinIntrinsicWidth(_height(height));

  @override
  double computeMaxIntrinsicWidth(double height) =>
      super.computeMaxIntrinsicWidth(_height(height));

  @override
  double computeMinIntrinsicHeight(double width) =>
      super.computeMinIntrinsicHeight(_width(width));

  @override
  double computeMaxIntrinsicHeight(double width) =>
      super.computeMaxIntrinsicHeight(_width(width));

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
    final RenderBox box = child!;
    box.layout(_within(constraints), parentUsesSize: true);
    size = box.size;
  }
}

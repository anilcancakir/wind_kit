import 'dart:math' as math;

import 'package:flutter/foundation.dart' show clampDouble;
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

/// What a partial fraction on a `WDiv` composes to when a `min-*` or `max-*` is
/// named: the share of what the parent offers, then the limits, as in CSS.
///
/// As a `FractionallySizedBox`, and unlike [WindFractionWidthBox], it goes under
/// the size a tight parent states and centres the child in it. A limit never
/// takes an axis past what the parent offers. An axis without a factor, or with
/// `1.0`, is cut by its maximum only, so a tight parent keeps its size there.
class WindFractionShareBox extends SingleChildRenderObjectWidget {
  /// Creates a [WindFractionShareBox].
  const WindFractionShareBox({
    super.key,
    this.widthFactor,
    this.heightFactor,
    required this.limits,
    super.child,
  });

  /// The share of the offered width; null to leave the width to the parent.
  final double? widthFactor;

  /// The share of the offered height; null as [widthFactor] is.
  final double? heightFactor;

  /// The `min-*` and `max-*` of both axes, normalised.
  final BoxConstraints limits;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderFractionShare(widthFactor, heightFactor, limits);

  @override
  void updateRenderObject(
    BuildContext context,
    covariant RenderObject renderObject,
  ) {
    (renderObject as _RenderFractionShare)
      ..widthFactor = widthFactor
      ..heightFactor = heightFactor
      ..limits = limits;
  }
}

class _RenderFractionShare extends RenderAligningShiftedBox {
  _RenderFractionShare(this._widthFactor, this._heightFactor, this._limits)
    : super(alignment: Alignment.center, textDirection: null);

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

  /// The range one axis hands the child, out of the parent's [min] to [max].
  static (double, double) _range(
    double? factor,
    double min,
    double max,
    double lower,
    double upper,
  ) {
    if (factor == null || factor == 1.0) {
      final double cut = clampDouble(upper, min, max);
      if (factor == null) return (min, cut);

      return cut.isFinite ? (cut, cut) : (min, max);
    }

    // Without a bound the share is taken of the maximum, and without either the
    // axis is `auto`, as a percentage of an indefinite size is in CSS.
    final double offered = max.isFinite ? max : upper;
    if (!offered.isFinite) return (math.max(min, lower), max);
    final double share = offered * factor;
    final double side = math.min(
      clampDouble(share, lower, upper),
      math.max(offered, share),
    );

    return (side, side);
  }

  BoxConstraints _within(BoxConstraints constraints) {
    final (double minWidth, double maxWidth) = _range(
      _widthFactor,
      constraints.minWidth,
      constraints.maxWidth,
      _limits.minWidth,
      _limits.maxWidth,
    );
    final (double minHeight, double maxHeight) = _range(
      _heightFactor,
      constraints.minHeight,
      constraints.maxHeight,
      _limits.minHeight,
      _limits.maxHeight,
    );

    return BoxConstraints(
      minWidth: minWidth,
      maxWidth: maxWidth,
      minHeight: minHeight,
      maxHeight: maxHeight,
    );
  }

  @override
  double computeMinIntrinsicWidth(double height) => _limits.constrainWidth(
    super.computeMinIntrinsicWidth(height * (_heightFactor ?? 1.0)) /
        (_widthFactor ?? 1.0),
  );

  @override
  double computeMaxIntrinsicWidth(double height) => _limits.constrainWidth(
    super.computeMaxIntrinsicWidth(height * (_heightFactor ?? 1.0)) /
        (_widthFactor ?? 1.0),
  );

  @override
  double computeMinIntrinsicHeight(double width) => _limits.constrainHeight(
    super.computeMinIntrinsicHeight(width * (_widthFactor ?? 1.0)) /
        (_heightFactor ?? 1.0),
  );

  @override
  double computeMaxIntrinsicHeight(double width) => _limits.constrainHeight(
    super.computeMaxIntrinsicHeight(width * (_widthFactor ?? 1.0)) /
        (_heightFactor ?? 1.0),
  );

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final BoxConstraints inner = _within(constraints);

    return constraints.constrain(
      child?.getDryLayout(inner) ?? inner.constrain(Size.zero),
    );
  }

  @override
  double? computeDryBaseline(
    BoxConstraints constraints,
    TextBaseline baseline,
  ) {
    final RenderBox? box = child;
    if (box == null) return null;
    final BoxConstraints inner = _within(constraints);
    final double? result = box.getDryBaseline(inner, baseline);
    if (result == null) return null;
    final Offset free =
        getDryLayout(constraints) - box.getDryLayout(inner) as Offset;

    return result + resolvedAlignment.alongOffset(free).dy;
  }

  @override
  void performLayout() {
    final BoxConstraints inner = _within(constraints);
    final RenderBox? box = child;
    if (box == null) {
      size = constraints.constrain(inner.constrain(Size.zero));
      return;
    }

    box.layout(inner, parentUsesSize: true);
    size = constraints.constrain(box.size);
    alignChild();
  }
}

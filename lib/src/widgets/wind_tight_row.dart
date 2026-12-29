import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'wind_self_placement.dart';

/// A two-child row where the first child fills what the second leaves, and the
/// second moves under the first once that would be less than the first's
/// narrowest width: `flex-stack-tight`.
///
/// Both children answer intrinsic sizes, so neither can hold a `LayoutBuilder`.
/// Their `Expanded` and `Flexible` wrappers are accepted and read by nothing.
@internal
class WindTightRow extends MultiChildRenderObjectWidget {
  const WindTightRow({
    super.key,
    required this.gapX,
    required this.gapY,
    required this.crossAxisAlignment,
    required this.textDirection,
    required this.textBaseline,
    required this.stacksAtStart,
    required super.children,
  }) : assert(children.length == 2);

  /// The room between the two on one line.
  final double gapX;

  /// The room between the two once stacked.
  final double gapY;

  /// How the two stand against each other on one line.
  final CrossAxisAlignment crossAxisAlignment;

  /// The direction the row runs in, `flex-row-reverse` applied.
  final TextDirection textDirection;

  /// The baseline of `items-baseline`, else null.
  final TextBaseline? textBaseline;

  /// Whether the stacked second child stands at the start, not the far end.
  final bool stacksAtStart;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderTightRow(
    gapX: gapX,
    gapY: gapY,
    crossAxisAlignment: crossAxisAlignment,
    textDirection: textDirection,
    textBaseline: textBaseline,
    stacksAtStart: stacksAtStart,
  );

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenderTightRow)
      ..gapX = gapX
      ..gapY = gapY
      ..crossAxisAlignment = crossAxisAlignment
      ..textDirection = textDirection
      ..textBaseline = textBaseline
      ..stacksAtStart = stacksAtStart;
  }
}

/// Where the two children of a [_RenderTightRow] go under one constraint.
typedef _Placed = ({
  Size size,
  bool stacked,
  BoxConstraints first,
  BoxConstraints second,
  Offset firstAt,
  Offset secondAt,
});

/// The parent data is [FlexParentData], so a child that wraps itself in
/// `Expanded` or `Flexible` sits here as it does in a `Row`.
class _RenderTightRow extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, FlexParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, FlexParentData> {
  _RenderTightRow({
    required this._gapX,
    required this._gapY,
    required this._crossAxisAlignment,
    required this._textDirection,
    required this._textBaseline,
    required this._stacksAtStart,
  });

  double _gapX;
  set gapX(double value) {
    if (value == _gapX) return;
    _gapX = value;
    markNeedsLayout();
  }

  double _gapY;
  set gapY(double value) {
    if (value == _gapY) return;
    _gapY = value;
    markNeedsLayout();
  }

  CrossAxisAlignment _crossAxisAlignment;
  set crossAxisAlignment(CrossAxisAlignment value) {
    if (value == _crossAxisAlignment) return;
    _crossAxisAlignment = value;
    markNeedsLayout();
  }

  TextDirection _textDirection;
  set textDirection(TextDirection value) {
    if (value == _textDirection) return;
    _textDirection = value;
    markNeedsLayout();
  }

  TextBaseline? _textBaseline;
  set textBaseline(TextBaseline? value) {
    if (value == _textBaseline) return;
    _textBaseline = value;
    markNeedsLayout();
  }

  bool _stacksAtStart;
  set stacksAtStart(bool value) {
    if (value == _stacksAtStart) return;
    _stacksAtStart = value;
    markNeedsLayout();
  }

  /// Whether the last layout moved the second child under the first.
  bool _stacked = false;

  RenderBox get _first => firstChild!;
  RenderBox get _second => lastChild!;

  @override
  void setupParentData(RenderObject child) {
    if (child.parentData is! FlexParentData) {
      child.parentData = FlexParentData();
    }
  }

  /// Whether the second child leaves the first its narrowest width in [width].
  bool _fits(double width) =>
      _first.getMinIntrinsicWidth(double.infinity) +
          _gapX +
          _second.getMaxIntrinsicWidth(double.infinity) <=
      width + precisionErrorTolerance;

  /// [constraints], or for a child that places itself those as high as its
  /// content.
  static BoxConstraints _held(RenderBox child, BoxConstraints constraints) {
    // Through the boxes that pass constraints on, as those of a `WAnchor` do.
    RenderObject? box = child;
    while (box is RenderProxyBox &&
        box is! RenderConstrainedBox &&
        box is! RenderLimitedBox) {
      box = box.child;
    }
    if (box is! RenderSelfAlign) return constraints;

    return constraints.copyWith(maxHeight: box.contentHeight(constraints));
  }

  _Placed _place(
    BoxConstraints constraints,
    ChildLayouter layoutChild,
    double? Function(RenderBox child, BoxConstraints constraints) baselineOf,
  ) {
    final double maxWidth = constraints.maxWidth;
    final bool stacked = maxWidth.isFinite && !_fits(maxWidth);
    final double maxHeight = constraints.maxHeight;

    // 1. The second child takes its widest width, the first what is left; once
    // stacked, each has the whole width.
    BoxConstraints first;
    BoxConstraints second;
    if (stacked) {
      first = BoxConstraints(
        minWidth: maxWidth,
        maxWidth: maxWidth,
        maxHeight: maxHeight,
      );
      second = BoxConstraints(maxWidth: maxWidth, maxHeight: maxHeight);
    } else {
      final double secondWidth = _second.getMaxIntrinsicWidth(double.infinity);
      final double firstWidth = maxWidth.isFinite
          ? math.max(0, maxWidth - _gapX - secondWidth)
          : _first.getMaxIntrinsicWidth(double.infinity);
      first = BoxConstraints(
        minWidth: firstWidth,
        maxWidth: firstWidth,
        maxHeight: maxHeight,
      );
      second = BoxConstraints(maxWidth: secondWidth, maxHeight: maxHeight);
    }
    // Stacked, the two share the height, and a `self-*` child takes all of a
    // bounded one, so it is held to what its content takes. Nothing else is
    // asked of a child: a lazy list answers no intrinsic height.
    if (stacked && maxHeight.isFinite) {
      first = _held(_first, first);
      second = _held(_second, second);
    }
    Size firstSize = layoutChild(_first, first);
    Size secondSize = layoutChild(_second, second);
    final double width = constraints.constrainWidth(
      maxWidth.isFinite ? maxWidth : first.maxWidth + _gapX + secondSize.width,
    );

    // 2. The height and the two tops.
    double height;
    double firstTop = 0;
    double secondTop = 0;
    if (stacked) {
      secondTop = firstSize.height + _gapY;
      height = secondTop + secondSize.height;
    } else {
      height = math.max(firstSize.height, secondSize.height);
      if (_crossAxisAlignment == CrossAxisAlignment.stretch) {
        // Without a bound the two stretch to the taller, as CSS does, where a
        // `Row` would throw.
        final double tall = maxHeight.isFinite
            ? maxHeight
            : math.max(height, constraints.minHeight);
        first = first.tighten(height: tall);
        second = second.tighten(height: tall);
        firstSize = layoutChild(_first, first);
        secondSize = layoutChild(_second, second);
        height = tall;
      } else if (_textBaseline != null) {
        final double? above = baselineOf(_first, first);
        final double? below = baselineOf(_second, second);
        if (above != null && below != null) {
          firstTop = math.max(0, below - above);
          secondTop = math.max(0, above - below);
          height = math.max(
            firstTop + firstSize.height,
            secondTop + secondSize.height,
          );
        }
      }
    }
    final Size size = Size(width, constraints.constrainHeight(height));
    if (!stacked) {
      final double factor = switch (_crossAxisAlignment) {
        CrossAxisAlignment.center => 0.5,
        CrossAxisAlignment.end => 1,
        _ => 0,
      };
      if (factor != 0) {
        firstTop = (size.height - firstSize.height) * factor;
        secondTop = (size.height - secondSize.height) * factor;
      }
    }

    // 3. Placed left to right, then mirrored.
    final double secondLeft = stacked && _stacksAtStart
        ? 0
        : width - secondSize.width;
    double mirrored(double left, double childWidth) =>
        _textDirection == TextDirection.rtl ? width - left - childWidth : left;

    return (
      size: size,
      stacked: stacked,
      first: first,
      second: second,
      firstAt: Offset(mirrored(0, firstSize.width), firstTop),
      secondAt: Offset(mirrored(secondLeft, secondSize.width), secondTop),
    );
  }

  @override
  void performLayout() {
    final _Placed placed = _place(constraints, ChildLayoutHelper.layoutChild, (
      RenderBox child,
      BoxConstraints _,
    ) {
      return child.getDistanceToBaseline(_textBaseline!, onlyReal: true);
    });
    _stacked = placed.stacked;
    size = placed.size;
    (_first.parentData! as FlexParentData).offset = placed.firstAt;
    (_second.parentData! as FlexParentData).offset = placed.secondAt;
  }

  _Placed _dryPlace(BoxConstraints constraints) => _place(
    constraints,
    ChildLayoutHelper.dryLayoutChild,
    (RenderBox child, BoxConstraints box) =>
        child.getDryBaseline(box, _textBaseline!),
  );

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      _dryPlace(constraints).size;

  @override
  double? computeDryBaseline(
    BoxConstraints constraints,
    TextBaseline baseline,
  ) {
    final _Placed placed = _dryPlace(constraints);
    final double? first = _first.getDryBaseline(placed.first, baseline);
    final double? top = first == null ? null : first + placed.firstAt.dy;
    if (placed.stacked && top != null) return top;

    final double? second = _second.getDryBaseline(placed.second, baseline);
    if (second == null) return top;
    final double low = second + placed.secondAt.dy;

    return top == null ? low : math.min(top, low);
  }

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) => _stacked
      ? defaultComputeDistanceToFirstActualBaseline(baseline)
      : defaultComputeDistanceToHighestActualBaseline(baseline);

  @override
  double computeMinIntrinsicWidth(double height) => math.max(
    _first.getMinIntrinsicWidth(double.infinity),
    _second.getMinIntrinsicWidth(double.infinity),
  );

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _first.getMaxIntrinsicWidth(double.infinity) +
      _gapX +
      _second.getMaxIntrinsicWidth(double.infinity);

  @override
  double computeMinIntrinsicHeight(double width) => _intrinsicHeight(
    width,
    (RenderBox child, double w) => child.getMinIntrinsicHeight(w),
  );

  @override
  double computeMaxIntrinsicHeight(double width) => _intrinsicHeight(
    width,
    (RenderBox child, double w) => child.getMaxIntrinsicHeight(w),
  );

  double _intrinsicHeight(
    double width,
    double Function(RenderBox child, double width) heightOf,
  ) {
    // Baselines push one child down, which only laying both out tells.
    if (_textBaseline != null && (!width.isFinite || _fits(width))) {
      return _dryPlace(BoxConstraints(maxWidth: width)).size.height;
    }
    if (!width.isFinite) {
      return math.max(heightOf(_first, width), heightOf(_second, width));
    }
    final double secondWidth = _second.getMaxIntrinsicWidth(double.infinity);
    if (_fits(width)) {
      return math.max(
        heightOf(_first, math.max(0, width - _gapX - secondWidth)),
        heightOf(_second, secondWidth),
      );
    }

    return heightOf(_first, width) + _gapY + heightOf(_second, width);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);
}

/// The classNames already told that `flex-stack-tight` needs two children.
final Set<String> _toldTwoChildren = {};

/// Says once per [className] that a `flex-stack-tight` row with [count]
/// children lays out as a plain row.
@internal
void wWarnTightRowChildren(String className, int count) {
  if (!kDebugMode || !_toldTwoChildren.add(className)) return;
  debugPrint(
    "Wind: 'flex-stack-tight' needs two children and '$className' has $count; "
    'it lays out as a plain row.',
  );
}

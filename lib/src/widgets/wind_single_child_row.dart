import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// The [Row] of a `flex` box with a single `child:`.
///
/// A share of the row (`Expanded`, `Flexible`) needs a width to divide, and
/// `Flex` throws for one where its parent bounds none. With a single child
/// there is nothing to divide it with, so that row lays the child out at its
/// own width instead, as one without a share.
class WindSingleChildRow extends Row {
  WindSingleChildRow({
    super.key,
    super.mainAxisAlignment,
    super.mainAxisSize,
    super.crossAxisAlignment,
    super.textDirection,
    super.textBaseline,
    required Widget child,
  }) : super(children: [child]);

  @override
  RenderFlex createRenderObject(BuildContext context) {
    return _RenderSingleChildRow(
      mainAxisAlignment: mainAxisAlignment,
      mainAxisSize: mainAxisSize,
      crossAxisAlignment: crossAxisAlignment,
      textDirection: getEffectiveTextDirection(context),
      verticalDirection: verticalDirection,
      textBaseline: textBaseline,
      clipBehavior: clipBehavior,
    );
  }
}

class _RenderSingleChildRow extends RenderFlex {
  _RenderSingleChildRow({
    super.mainAxisAlignment,
    super.mainAxisSize,
    super.crossAxisAlignment,
    super.textDirection,
    super.verticalDirection,
    super.textBaseline,
    super.clipBehavior,
  });

  /// Runs [layout] with the share of the child taken off where [constraints]
  /// bound no width to take it of.
  T _withinBounds<T>(BoxConstraints constraints, T Function() layout) {
    final FlexParentData? data = firstChild?.parentData as FlexParentData?;
    final int? flex = data?.flex;
    if (flex == null || constraints.hasBoundedWidth) return layout();

    data!.flex = null;
    try {
      return layout();
    } finally {
      data.flex = flex;
    }
  }

  @override
  void performLayout() => _withinBounds(constraints, super.performLayout);

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) =>
      _withinBounds(constraints, () => super.computeDryLayout(constraints));

  @override
  double? computeDryBaseline(
    covariant BoxConstraints constraints,
    TextBaseline baseline,
  ) => _withinBounds(
    constraints,
    () => super.computeDryBaseline(constraints, baseline),
  );
}

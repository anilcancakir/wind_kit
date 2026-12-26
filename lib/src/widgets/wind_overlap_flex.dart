import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Draws each child of a flex [overlap] pixels over the one before it, later
/// children on top: `-space-x-*` and `-space-y-*`.
///
/// `Flex` refuses a negative `spacing` at construction, but its render object
/// reads the [spacing] getter for every size, position and intrinsic, so a
/// negative one there makes the flex exactly as long as its children less the
/// overlaps.
mixin WindOverlaps on RenderFlex {
  double _overlap = 0;

  /// Zero leaves the flex as `Flex.spacing` lays it out.
  set overlap(double value) {
    if (value == _overlap) return;
    _overlap = value;
    markNeedsLayout();
  }

  Set<int> _hidden = const {};

  /// Indices of the children that are `hidden`, which pull nothing over.
  set hidden(Set<int> value) {
    if (setEquals(value, _hidden)) return;
    _hidden = value;
    markNeedsLayout();
  }

  /// The overlaps of the children on screen, shared over every pair: the flex
  /// only takes one value, and the sum is what sizes it.
  @override
  double get spacing {
    if (_overlap == 0) return super.spacing;
    final int shown = childCount - _hidden.length;

    return shown < 2 ? 0 : -_overlap * (shown - 1) / (childCount - 1);
  }

  // Overlaps longer than the children sum below nothing, which an intrinsic
  // size may not be: the parent would take it off a sibling.
  @override
  double computeMinIntrinsicWidth(double height) =>
      math.max(0, super.computeMinIntrinsicWidth(height));

  @override
  double computeMaxIntrinsicWidth(double height) =>
      math.max(0, super.computeMaxIntrinsicWidth(height));

  @override
  double computeMinIntrinsicHeight(double width) =>
      math.max(0, super.computeMinIntrinsicHeight(width));

  @override
  double computeMaxIntrinsicHeight(double width) =>
      math.max(0, super.computeMaxIntrinsicHeight(width));

  @override
  void performLayout() {
    super.performLayout();
    placeAroundHidden();
  }

  /// Moves each child from where the shared [spacing] put it to where only the
  /// children on screen pull it.
  ///
  /// The dry baseline is not corrected: an `items-baseline` row around a
  /// `-space-y-*` column with a `hidden` child above its first text reads a
  /// dry baseline that differs from the laid out one.
  @protected
  void placeAroundHidden() {
    if (_overlap == 0 || _hidden.isEmpty) return;

    final bool horizontal = direction == Axis.horizontal;
    final bool flipped = horizontal
        ? textDirection == TextDirection.rtl
        : verticalDirection == VerticalDirection.up;
    final List<RenderBox> children = getChildrenAsList();
    final double shared = spacing;
    int shownBefore = 0;
    for (int i = 0; i < children.length; i++) {
      final int index = flipped ? children.length - 1 - i : i;
      if (_hidden.contains(index)) continue;
      // Towards the end of the main axis in the order drawn.
      final double shift = -shared * i - _overlap * shownBefore;
      final FlexParentData data = children[index].parentData! as FlexParentData;
      data.offset += horizontal ? Offset(shift, 0) : Offset(0, shift);
      shownBefore++;
    }
  }
}

/// A [Row] whose children overlap by [overlap].
class WindOverlapRow extends Row {
  const WindOverlapRow({
    super.key,
    super.mainAxisAlignment,
    super.mainAxisSize,
    super.crossAxisAlignment,
    super.textDirection,
    super.textBaseline,
    super.spacing,
    super.children,
    required this.overlap,
    required this.hidden,
  });

  /// How far each child covers the one before it.
  final double overlap;

  /// Indices into [children] of the `hidden` ones.
  final Set<int> hidden;

  @override
  RenderFlex createRenderObject(BuildContext context) =>
      _RenderOverlapRow(
          mainAxisAlignment: mainAxisAlignment,
          mainAxisSize: mainAxisSize,
          crossAxisAlignment: crossAxisAlignment,
          textDirection: getEffectiveTextDirection(context),
          verticalDirection: verticalDirection,
          textBaseline: textBaseline,
          spacing: spacing,
        )
        ..overlap = overlap
        ..hidden = hidden;

  @override
  void updateRenderObject(
    BuildContext context,
    covariant RenderFlex renderObject,
  ) {
    super.updateRenderObject(context, renderObject);
    (renderObject as _RenderOverlapRow)
      ..overlap = overlap
      ..hidden = hidden;
  }
}

class _RenderOverlapRow extends RenderFlex with WindOverlaps {
  _RenderOverlapRow({
    super.mainAxisAlignment,
    super.mainAxisSize,
    super.crossAxisAlignment,
    super.textDirection,
    super.verticalDirection,
    super.textBaseline,
    super.spacing,
  });
}

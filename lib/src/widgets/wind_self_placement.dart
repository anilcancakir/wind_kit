import 'package:flutter/foundation.dart' show internal;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../parser/wind_style.dart';
import '../utils/wind_logger.dart';
import '../utils/wind_perf_counters.dart';
import 'w_button.dart';
import 'w_div.dart';

/// Tells the children of a `WDiv` flex, wrap or grid which axis their
/// `self-*` classes act on.
///
/// A child cannot see its parent's axis, and the composer does not always
/// hand it an unbounded main axis: a row wraps it in `Flexible`, a grid cell
/// gives it a tight width, a wrap run a bounded one. There an `Align` fills
/// the main axis and a lone `self-*` moved the child along it. Every such
/// container publishes this, whether or not a child places itself: adding it
/// with the first `self-*` child would remount all the others.
class WindSelfPlacementScope extends InheritedWidget {
  const WindSelfPlacementScope({
    super.key,
    required this.mainAxis,
    required this.children,
    required super.child,
    this.mayStackTight = false,
  });

  /// The main axis of the flex or wrap; null for a grid, whose cells place a
  /// child on both axes (`self-*` vertically, `justify-self-*`
  /// horizontally).
  final Axis? mainAxis;

  /// The container's own children, so a descendant further down, which
  /// finds this scope too, can tell it is not one of them.
  final List<Widget> children;

  /// Whether the flex can be the tight row, by the text of its className, so
  /// that a breakpoint never changes the widget around a child.
  final bool mayStackTight;

  /// The scope whose flex, wrap or grid lays out the box of [owner], or null
  /// when none does. [context] is the owner's own or one below it.
  ///
  /// The owner counts as a child when it is one, or when it is the box of one:
  /// the `WDiv` a `WCard` or a `WBadge` renders through, or one inside a
  /// `WAnchor` or an `Expanded`. The walk up from it ends without a match at
  /// anything that lays its child out itself: another `WDiv`, a `WButton`, a
  /// `SizedBox`, or a render object that does not pass its constraints on.
  static WindSelfPlacementScope? of(BuildContext context, Widget owner) {
    final WindSelfPlacementScope? scope = context
        .dependOnInheritedWidgetOfExactType<WindSelfPlacementScope>();
    if (scope == null) return null;

    bool isChild(Widget widget) =>
        scope.children.any((Widget child) => identical(child, widget));
    if (isChild(owner)) return scope;

    bool matched = false;
    context.visitAncestorElements((Element ancestor) {
      final Widget widget = ancestor.widget;
      if (identical(widget, scope)) return false;
      if (!identical(widget, owner) && (widget is WDiv || widget is WButton)) {
        return false;
      }
      if (ancestor is RenderObjectElement) {
        final RenderObject box = ancestor.renderObject;
        if (box is! RenderProxyBox || _constrains(box)) return false;
      }
      matched = isChild(widget);
      return !matched;
    });

    return matched ? scope : null;
  }

  /// Whether [box] hands its child other constraints than its own. Flutter
  /// types these as proxy boxes too.
  static bool _constrains(RenderProxyBox box) => switch (box) {
    RenderConstrainedBox() ||
    RenderLimitedBox() ||
    RenderAspectRatio() ||
    RenderIntrinsicWidth() ||
    RenderIntrinsicHeight() ||
    RenderFittedBox() => true,
    _ => false,
  };

  @override
  bool updateShouldNotify(WindSelfPlacementScope oldWidget) {
    return oldWidget.mainAxis != mainAxis ||
        oldWidget.mayStackTight != mayStackTight;
  }
}

/// Places [child], the box of [owner], by [WindStyle.alignSelf] and
/// [WindStyle.justifySelf].
///
/// - In a flex or wrap ([WindSelfPlacementScope.mainAxis] set) only the
///   cross axis moves: `self-*` places on it, the main axis passes its
///   constraints through, and `justify-self-*` is ignored, as in CSS.
/// - In a grid cell `self-*` places vertically and `justify-self-*`
///   horizontally; an axis with no class passes through.
/// - Anywhere else `justify-self-*` places horizontally and `self-*`
///   vertically. A lone `self-*` takes both axes, so under a plain Flutter
///   `Row` or `Column`, whose main axis is unbounded and hugs the child, it
///   still moves the child on the cross axis; a lone `justify-self-*`
///   centres vertically, as `Align(alignment: centerStart)` does.
Widget wPlaceSelf(
  BuildContext context, {
  required Widget owner,
  required WindStyle styles,
  required Widget child,
  WindLogger? logger,
}) {
  final WindSelfPlacement? align = styles.alignSelf;
  final WindSelfPlacement? justify = styles.justifySelf;
  if (align == null && justify == null) return child;

  // `auto` leaves its axis to the parent. It differs from no class only
  // outside a container: there an unset horizontal axis falls back to the
  // `self-*` value, and an axis reset by `justify-self-auto` does not.
  WindSelfPlacement? placed(WindSelfPlacement? placement) =>
      placement == WindSelfPlacement.auto ? null : placement;

  final WindSelfPlacementScope? scope = WindSelfPlacementScope.of(
    context,
    owner,
  );
  final (
    WindSelfPlacement? horizontal,
    WindSelfPlacement? vertical,
  ) = switch (scope?.mainAxis) {
    Axis.horizontal => (null, placed(align)),
    Axis.vertical => (placed(align), null),
    null when scope != null => (placed(justify), placed(align)),
    null => (
      justify == null ? placed(align) : placed(justify),
      placed(align) ??
          (placed(justify) == null ? null : WindSelfPlacement.center),
    ),
  };
  if (horizontal == null && vertical == null) return child;

  // Two aligned axes are exactly an `Align`, the cheaper and familiar node.
  if (horizontal != null &&
      vertical != null &&
      horizontal != WindSelfPlacement.stretch &&
      vertical != WindSelfPlacement.stretch) {
    final AlignmentGeometry alignment = AlignmentDirectional(
      horizontal.offset,
      vertical.offset,
    );
    logger?.wrapWith("Align", "$alignment");
    WindPerfCounters.recordWrapperEmission('Align');
    return Align(alignment: alignment, child: child);
  }

  logger?.wrapWith(
    "WindSelfAlign",
    "horizontal: $horizontal, vertical: $vertical",
  );
  WindPerfCounters.recordWrapperEmission('WindSelfAlign');
  return WindSelfAlign(
    horizontal: horizontal,
    vertical: vertical,
    child: child,
  );
}

/// What a stacked tight row lays its two children out with: they share its
/// height, so a [WindSelfAlign] that receives it takes its child's height and
/// fills nothing. A box that makes its own constraints drops it, and `==` tells
/// it from plain constraints, so the layout caches stay right.
@internal
class WindSharedHeightConstraints extends BoxConstraints {
  const WindSharedHeightConstraints({
    super.minWidth,
    super.maxWidth,
    super.minHeight,
    super.maxHeight,
  });

  WindSharedHeightConstraints.of(BoxConstraints box)
    : super(
        minWidth: box.minWidth,
        maxWidth: box.maxWidth,
        minHeight: box.minHeight,
        maxHeight: box.maxHeight,
      );
}

/// Places its child on each axis by a [WindSelfPlacement], or leaves the
/// axis alone.
///
/// Per axis: null passes the constraints through and takes the child's
/// extent; [WindSelfPlacement.stretch] tightens a bounded axis to its
/// maximum; start, center and end loosen the axis, fill it when bounded, as
/// [Align] does, and offset the child. [Align] loosens both axes, which let a
/// `self-*` child take a `Flexible` share or a grid cell's width and move
/// along it.
class WindSelfAlign extends SingleChildRenderObjectWidget {
  const WindSelfAlign({
    super.key,
    required this.horizontal,
    required this.vertical,
    required Widget super.child,
  });

  final WindSelfPlacement? horizontal;

  final WindSelfPlacement? vertical;

  @override
  RenderObject createRenderObject(BuildContext context) {
    return _RenderSelfAlign(
      horizontal: horizontal,
      vertical: vertical,
      textDirection: Directionality.maybeOf(context),
    );
  }

  @override
  void updateRenderObject(
    BuildContext context,
    covariant RenderObject renderObject,
  ) {
    (renderObject as _RenderSelfAlign)
      ..placements = (horizontal, vertical)
      ..textDirection = Directionality.maybeOf(context);
  }
}

class _RenderSelfAlign extends RenderAligningShiftedBox {
  _RenderSelfAlign({
    required WindSelfPlacement? horizontal,
    required WindSelfPlacement? vertical,
    super.textDirection,
  }) : _horizontal = horizontal,
       _vertical = vertical,
       super(alignment: _alignmentFor(horizontal, vertical));

  WindSelfPlacement? _horizontal;
  WindSelfPlacement? _vertical;

  set placements((WindSelfPlacement?, WindSelfPlacement?) value) {
    if (value == (_horizontal, _vertical)) return;
    _horizontal = value.$1;
    _vertical = value.$2;
    alignment = _alignmentFor(_horizontal, _vertical);
    markNeedsLayout();
  }

  /// Only an aligned axis reads its component: on the others the box is as
  /// long as the child.
  static AlignmentGeometry _alignmentFor(
    WindSelfPlacement? horizontal,
    WindSelfPlacement? vertical,
  ) {
    return AlignmentDirectional(horizontal?.offset ?? 0, vertical?.offset ?? 0);
  }

  static (double, double) _childRange(
    WindSelfPlacement? placement,
    double min,
    double max,
  ) {
    return switch (placement) {
      null => (min, max),
      WindSelfPlacement.stretch => max.isFinite ? (max, max) : (min, max),
      _ => (0, max),
    };
  }

  static double _extent(
    WindSelfPlacement? placement,
    double max,
    double childExtent,
  ) {
    final bool fills =
        placement != null &&
        placement != WindSelfPlacement.stretch &&
        max.isFinite;
    return fills ? max : childExtent;
  }

  BoxConstraints _childConstraints(BoxConstraints constraints) {
    final bool shared = constraints is WindSharedHeightConstraints;
    final (double minWidth, double maxWidth) = _childRange(
      _horizontal,
      constraints.minWidth,
      constraints.maxWidth,
    );
    final (double minHeight, double maxHeight) = _childRange(
      // A stretch would fill the height as the others do.
      shared && _vertical != null ? WindSelfPlacement.start : _vertical,
      constraints.minHeight,
      constraints.maxHeight,
    );
    final BoxConstraints range = BoxConstraints(
      minWidth: minWidth,
      maxWidth: maxWidth,
      minHeight: minHeight,
      maxHeight: maxHeight,
    );
    // Passed on to a box of this kind further in, as under `mx-auto`.
    return shared ? WindSharedHeightConstraints.of(range) : range;
  }

  Size _sizeFor(BoxConstraints constraints, Size childSize) {
    return constraints.constrain(
      Size(
        _extent(_horizontal, constraints.maxWidth, childSize.width),
        constraints is WindSharedHeightConstraints
            ? childSize.height
            : _extent(_vertical, constraints.maxHeight, childSize.height),
      ),
    );
  }

  @override
  @protected
  Size computeDryLayout(covariant BoxConstraints constraints) {
    // [WindSelfAlign] requires its child, so the box always has one.
    return _sizeFor(
      constraints,
      child!.getDryLayout(_childConstraints(constraints)),
    );
  }

  @override
  void performLayout() {
    final RenderBox child = this.child!;
    child.layout(_childConstraints(constraints), parentUsesSize: true);
    size = _sizeFor(constraints, child.size);
    alignChild();
  }
}

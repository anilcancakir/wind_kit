import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../parser/wind_class_facts.dart';
import '../parser/wind_style.dart';
import '../utils/wind_perf_counters.dart';
import 'w_button.dart';
import 'w_div.dart';
import 'wind_percent_padding.dart';

/// Where a child of a `relative` box is painted among the others: by its
/// `z-*` first, then by its place in the list.
typedef WindPaintRank = ({int zIndex, int index});

/// Wraps the box of an in-flow child in its [WindPaintPlace].
typedef WindPlaceBox = Widget Function(Widget box, {WindStyle? styles});

/// The rank of the in-flow children that are not lifted. CSS paints them over
/// a negative `z-*` and under every positioned box.
const WindPaintRank wFlowRank = (zIndex: 0, index: -1);

/// The `z-*` that lifts an in-flow child of [styles] out of the flow's paint,
/// or null for a plain one. `relative` alone counts as 0.
int? wLiftedZIndex(WindStyle styles) =>
    styles.zIndex ??
    (styles.positionType == WindPositionType.relative ? 0 : null);

/// The [Stack] of a `relative` box, which paints and hit tests its children,
/// and hands them to semantics, by [WindPaintRank] instead of their order in
/// the tree.
///
/// The order is the render object's alone: a `z-*` that a state or a breakpoint
/// changes moves no element, so no child loses its State. Every `relative` box
/// with several children takes this widget, whether or not one of them names a
/// `z-*`: switching with the first one that does would remount the others.
class WindPaintOrderStack extends Stack {
  const WindPaintOrderStack({
    super.key,
    super.alignment,
    super.fit,
    super.clipBehavior,
    required this.siblings,
    required this.ranks,
    required super.children,
  }) : assert(ranks.length == children.length);

  /// The children of the `relative` box as the caller listed them, in-flow and
  /// absolute, which is what gives a lifted child its index.
  final List<Widget> siblings;

  /// The rank of each of [children].
  final List<WindPaintRank> ranks;

  @override
  RenderPaintOrderStack createRenderObject(BuildContext context) {
    return RenderPaintOrderStack(
      siblings: siblings,
      ranks: ranks,
      alignment: alignment,
      textDirection: textDirection ?? Directionality.maybeOf(context),
      fit: fit,
      clipBehavior: clipBehavior,
    );
  }

  @override
  void updateRenderObject(
    BuildContext context,
    covariant RenderPaintOrderStack renderObject,
  ) {
    super.updateRenderObject(context, renderObject);
    renderObject
      ..siblings = siblings
      ..ranks = ranks;
  }
}

/// The render object of [WindPaintOrderStack].
class RenderPaintOrderStack extends RenderStack {
  RenderPaintOrderStack({
    required this._siblings,
    required this._ranks,
    super.alignment,
    super.textDirection,
    super.fit,
    super.clipBehavior,
  });

  List<Widget> _siblings;
  set siblings(List<Widget> value) {
    if (identical(_siblings, value)) return;
    _siblings = value;
    if (_places.isNotEmpty) _markOrderChanged();
  }

  List<WindPaintRank> _ranks;
  set ranks(List<WindPaintRank> value) {
    if (listEquals(_ranks, value)) return;
    _ranks = value;
    _markOrderChanged();
  }

  void _markOrderChanged() {
    markNeedsPaint();
    markNeedsSemanticsUpdate();
  }

  /// The in-flow children that can be lifted, in the order they were mounted.
  final List<RenderPaintPlace> _places = [];

  /// Whether the tree order is the paint order, as it is without a lifted child
  /// and a `z-*`.
  bool get _isInTreeOrder =>
      _ranks.every((WindPaintRank rank) => rank.zIndex == 0) &&
      !_places.any((RenderPaintPlace place) => place.isLifted);

  /// Every box this stack paints itself, from the bottom up, with its offset.
  List<({WindPaintRank rank, RenderBox box, Offset offset})> _layers() {
    final List<({WindPaintRank rank, RenderBox box, Offset offset})> layers =
        [];

    int position = 0;
    for (
      RenderBox? child = firstChild;
      child != null;
      child = childAfter(child)
    ) {
      layers.add((
        rank: _ranks[position++],
        box: child,
        offset: (child.parentData! as StackParentData).offset,
      ));
    }

    for (final RenderPaintPlace place in _places) {
      if (!place.isLifted) continue;
      layers.add((
        rank: (zIndex: place.zIndex!, index: _indexOf(place)),
        box: place.child!,
        offset: place.localToGlobal(Offset.zero, ancestor: this),
      ));
    }

    return layers..sort((a, b) {
      final int byZIndex = a.rank.zIndex.compareTo(b.rank.zIndex);

      return byZIndex != 0 ? byZIndex : a.rank.index.compareTo(b.rank.index);
    });
  }

  /// Where the child [place] belongs to stands in [_siblings].
  ///
  /// One constant widget can stand there twice. The tree then tells which one
  /// it is, with the ones that are not lifted counted too.
  int _indexOf(RenderPaintPlace place) {
    final Widget sibling = place.sibling.widget;
    final List<int> indices = [
      for (final (int index, Widget child) in _siblings.indexed)
        if (identical(child, sibling)) index,
    ];
    if (indices.length == 1) return indices.single;

    return indices[_places
        .where(
          (RenderPaintPlace other) =>
              !identical(other, place) &&
              identical(other.sibling.widget, sibling) &&
              _isBefore(other, place),
        )
        .length];
  }

  /// Whether [a] comes before [b] in the tree, neither being inside the other.
  static bool _isBefore(RenderObject a, RenderObject b) {
    RenderObject fromA = a;
    RenderObject fromB = b;
    while (!identical(a, b)) {
      final int byDepth = a.depth.compareTo(b.depth);
      if (byDepth >= 0) {
        fromA = a;
        a = a.parent!;
      }
      if (byDepth <= 0) {
        fromB = b;
        b = b.parent!;
      }
    }

    RenderObject? first;
    a.visitChildren((RenderObject child) {
      if (identical(child, fromA) || identical(child, fromB)) first ??= child;
    });

    return identical(first, fromA);
  }

  @override
  @protected
  void paintStack(PaintingContext context, Offset offset) {
    if (_isInTreeOrder) return super.paintStack(context, offset);

    for (final layer in _layers()) {
      context.paintChild(layer.box, offset + layer.offset);
    }
  }

  // Assistive technology takes the last visited box for the top one.
  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    if (_isInTreeOrder) return super.visitChildrenForSemantics(visitor);

    for (final layer in _layers()) {
      visitor(layer.box);
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    if (_isInTreeOrder) {
      return super.hitTestChildren(result, position: position);
    }

    return _layers().reversed.any(
      (layer) => result.addWithPaintOffset(
        offset: layer.offset,
        position: position,
        hitTest: (BoxHitTestResult result, Offset local) =>
            layer.box.hitTest(result, position: local),
      ),
    );
  }
}

/// Names the in-flow children of a `relative` box to the widgets below it, so
/// one can tell that it is such a child and may be lifted.
class WindPaintOrderScope extends InheritedWidget {
  const WindPaintOrderScope({
    super.key,
    required this.children,
    required super.child,
  });

  final List<Widget> children;

  /// The element of the in-flow child that [owner], built in [context], is or
  /// is the box of; null when there is none.
  ///
  /// Only components may stand between the two (a `WCard`, a caller's own
  /// widget): a render object there would be painted and hit tested without the
  /// box it wraps.
  static Element? _siblingOf(BuildContext context, Widget owner) {
    final WindPaintOrderScope? scope = context
        .dependOnInheritedWidgetOfExactType<WindPaintOrderScope>();
    if (scope == null) return null;

    bool isChild(Widget widget) =>
        scope.children.any((Widget child) => identical(child, widget));
    // A text with a link builds itself one element further down, and only the
    // element that holds the child is found among the siblings.
    if (identical(context.widget, owner) && isChild(owner)) {
      return context as Element;
    }

    Element? sibling;
    context.visitAncestorElements((Element ancestor) {
      final Widget widget = ancestor.widget;
      if (identical(widget, scope) ||
          ancestor is RenderObjectElement ||
          widget is WDiv ||
          widget is WButton) {
        return false;
      }
      if (isChild(widget)) sibling = ancestor;

      return sibling == null;
    });

    return sibling;
  }

  @override
  bool updateShouldNotify(WindPaintOrderScope oldWidget) => false;
}

/// Marks the box of an in-flow child of a `relative` box, which its
/// [WindPaintOrderStack] paints and hit tests in its own place while [zIndex]
/// is set. It is laid out as if it were not there.
///
/// [of] adds one for a className that names `relative` or a `z-*` under any
/// prefix and keeps it while the prefix is off, so a state change never
/// remounts the child.
class WindPaintPlace extends SingleChildRenderObjectWidget {
  const WindPaintPlace._({
    required this._sibling,
    required this.zIndex,
    required this.isReported,
    required Widget super.child,
  });

  /// The function that wraps the box of [owner], built in [context], in its
  /// place, or null when it can have none.
  ///
  /// It takes the box and its live style. Without a style the place waits for
  /// [report], for a widget that learns its own state only below the anchor it
  /// draws: the anchor has to be inside, or it would miss the pointer.
  static WindPlaceBox? of(
    BuildContext context, {
    required Widget owner,
    required String? className,
    WindStyle? style,
  }) {
    final Element? sibling = WindPaintOrderScope._siblingOf(context, owner);
    if (sibling == null) return null;

    final bool canBeLifted =
        (style != null && wLiftedZIndex(style) != null) ||
        (className != null &&
            WindClassFacts.of(wExpandThemeAliases(context, className)!)
                .setsPaintOrder);
    if (!canBeLifted) return null;

    return (Widget box, {WindStyle? styles}) {
      WindPerfCounters.recordWrapperEmission('WindPaintPlace');

      return WindPaintPlace._(
        sibling: sibling,
        zIndex: styles == null ? null : wLiftedZIndex(styles),
        isReported: styles == null,
        child: box,
      );
    };
  }

  /// Hands [styles] to the place [of] put around the anchor above [context].
  static void report(BuildContext context, WindStyle styles) {
    context.findAncestorRenderObjectOfType<RenderPaintPlace>()!.zIndex =
        wLiftedZIndex(styles);
  }

  final Element _sibling;

  /// The `z-*` it is painted by, or null to stay in the flow.
  final int? zIndex;

  /// Whether [zIndex] comes from [report] instead.
  final bool isReported;

  @override
  RenderPaintPlace createRenderObject(BuildContext context) {
    return RenderPaintPlace(sibling: _sibling, zIndex: zIndex);
  }

  @override
  void updateRenderObject(
    BuildContext context,
    covariant RenderPaintPlace renderObject,
  ) {
    renderObject.sibling = _sibling;
    if (!isReported) renderObject.zIndex = zIndex;
  }
}

/// The render object of [WindPaintPlace].
class RenderPaintPlace extends RenderProxyBox {
  RenderPaintPlace({required this.sibling, required this._zIndex});

  /// The child of the `relative` box this is the box of. The element and not
  /// its widget: a parent can replace the widget without rebuilding what is
  /// below it.
  Element sibling;

  int? get zIndex => _zIndex;
  int? _zIndex;
  set zIndex(int? value) {
    if (_zIndex == value) return;
    _zIndex = value;
    markNeedsPaint();
    markNeedsSemanticsUpdate();
  }

  RenderPaintOrderStack? _stack;

  /// Whether the stack paints this box, and not the flow it is laid out in.
  bool get isLifted => _zIndex != null && _stack != null;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    RenderObject? ancestor = parent;
    while (ancestor != null && ancestor is! RenderPaintOrderStack) {
      ancestor = ancestor.parent;
    }
    _stack = (ancestor as RenderPaintOrderStack?)?.._places.add(this);
  }

  @override
  void detach() {
    _stack?._places.remove(this);
    _stack = null;
    super.detach();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (!isLifted) super.paint(context, offset);
  }

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    if (!isLifted) super.visitChildrenForSemantics(visitor);
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    return !isLifted && super.hitTest(result, position: position);
  }
}

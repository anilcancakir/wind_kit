import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals, setEquals;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'wind_overlap_flex.dart';

/// A row that sizes every child to the height of the tallest, measured by a
/// REAL two-pass layout rather than the intrinsic-sizing protocol.
///
/// This is the intrinsic-free replacement for `IntrinsicHeight` + a
/// `Row(crossAxisAlignment: stretch)` in the grid `items-stretch` path.
/// `IntrinsicHeight` measures through the intrinsic protocol, which a
/// `LayoutBuilder` cannot answer, so it asserts `LayoutBuilder does not support
/// returning intrinsic dimensions` the moment it has to stretch a cell carrying
/// one (issue #139). Flex cross-axis stretch, `h-full` and `basis-*` each did
/// when that was filed and are render objects now, but a nested `grid` still
/// does, and a cell subtree is arbitrary caller content either way. This widget
/// instead lays each child out for real with a loose height to measure it, then
/// lays it out again to the row's max height via a MIN constraint (never a tight
/// one). Real layout is exactly what `LayoutBuilder` supports, so a `flex
/// flex-col` cell stretches without asserting; and because a cell is never
/// forced BELOW its own content height, a stretched cell leaves no residual
/// `RenderFlex overflowed` warning the way a tight re-lay could on fractional
/// (sub-pixel) content (issue #141). A child flagged in [keepsHeight] sets its
/// own height and is never stretched.
///
/// The incoming width is split into [columns] equal columns, each
/// `(maxWidth - spacing * (columns - 1)) / columns` wide, and each child spans
/// [spans] of them, so its width is `span * unit + (span - 1) * spacing` and the next child
/// starts one [spacing] after it. With neither given, [columns] is the child
/// count and every span is 1: an equal share per child. A row shorter than
/// [columns] keeps its columns aligned by leaving the right-hand ones empty, so
/// no blank padding children are needed. [spacing] is the horizontal gap
/// between columns.
class WindEqualHeightRow extends MultiChildRenderObjectWidget {
  /// Horizontal gap inserted between each column.
  final double spacing;

  /// Number of equal columns the width is divided into. Defaults to the sum of
  /// [spans] when only spans are given, otherwise to the child count.
  final int? columns;

  /// Columns each child occupies, one positive entry per child. Defaults to 1
  /// for every child.
  final List<int>? spans;

  /// Whether each child has a height of its own, one entry per child. Such a
  /// child stays as tall as it is, at the top of the row. Defaults to false for
  /// every child.
  final List<bool>? keepsHeight;

  const WindEqualHeightRow({
    super.key,
    this.spacing = 0,
    this.columns,
    this.spans,
    this.keepsHeight,
    required super.children,
  }) : assert(
         spacing >= 0 && spacing < double.infinity,
         'WindEqualHeightRow.spacing must be finite and non-negative.',
       ),
       assert(
         columns == null || columns > 0,
         'WindEqualHeightRow.columns must be positive.',
       );

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderEqualHeightRow(
        spacing: spacing,
        columns: columns,
        spans: spans,
        keepsHeight: keepsHeight,
      );

  @override
  void updateRenderObject(
    BuildContext context,
    covariant RenderObject renderObject,
  ) {
    (renderObject as _RenderEqualHeightRow)
      ..spacing = spacing
      ..columns = columns
      ..spans = spans
      ..keepsHeight = keepsHeight;
  }
}

class _EqualHeightParentData extends ContainerBoxParentData<RenderBox> {}

class _RenderEqualHeightRow extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _EqualHeightParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _EqualHeightParentData> {
  _RenderEqualHeightRow({
    required this._spacing,
    required this._columns,
    required this._spans,
    required this._keepsHeight,
  });

  double _spacing;
  set spacing(double value) {
    assert(
      value >= 0 && value < double.infinity,
      'WindEqualHeightRow.spacing must be finite and non-negative.',
    );
    if (value == _spacing) return;
    _spacing = value;
    markNeedsLayout();
  }

  int? _columns;
  set columns(int? value) {
    assert(
      value == null || value > 0,
      'WindEqualHeightRow.columns must be positive.',
    );
    if (value == _columns) return;
    _columns = value;
    markNeedsLayout();
  }

  List<int>? _spans;
  set spans(List<int>? value) {
    if (listEquals(value, _spans)) return;
    _spans = value;
    markNeedsLayout();
  }

  List<bool>? _keepsHeight;
  set keepsHeight(List<bool>? value) {
    if (listEquals(value, _keepsHeight)) return;
    _keepsHeight = value;
    markNeedsLayout();
  }

  /// The width of the child at [index] spanning its columns, given the width of
  /// one column and the [columns] in the row. A span of every column is the
  /// whole row, even when the row is narrower than its gaps. Otherwise a row
  /// too narrow for its gaps has no column width at all, so a span must not
  /// grow past it on the strength of the gaps inside it.
  double _cellWidth(int index, double unit, int columns) {
    final int span = _spans?[index] ?? 1;
    if (span >= columns && constraints.maxWidth.isFinite) {
      return constraints.maxWidth;
    }
    if (unit == 0) return 0;
    return span * unit + (span - 1) * _spacing;
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _EqualHeightParentData) {
      child.parentData = _EqualHeightParentData();
    }
  }

  @override
  void performLayout() {
    final int count = childCount;
    if (count == 0) {
      size = constraints.smallest;
      return;
    }

    final List<int>? spans = _spans;
    assert(
      spans == null ||
          (spans.length == count &&
              spans.every((int span) => span > 0) &&
              (_columns == null ||
                  spans.fold(0, (a, b) => a + b) <= _columns!)),
      'WindEqualHeightRow.spans needs one positive entry per child, '
      'totalling at most columns.',
    );
    final int columns =
        _columns ?? (spans == null ? count : spans.fold(0, (a, b) => a + b));

    final double totalSpacing = _spacing * (columns - 1);
    // A grid always lives in a bounded-width parent; fall back to 0 (degenerate,
    // never in practice) rather than an infinite width if it does not.
    final double raw =
        (constraints.maxWidth.isFinite ? constraints.maxWidth : 0.0) -
        totalSpacing;
    final double unit = raw > 0 ? raw / columns : 0.0;

    // Pass 1: lay each cell out at its natural height (loose height) to find the
    // tallest. This is a real layout, so LayoutBuilder-bearing cells are fine.
    double maxHeight = 0;
    int index = 0;
    RenderBox? child = firstChild;
    while (child != null) {
      final double cellWidth = _cellWidth(index++, unit, columns);
      child.layout(
        BoxConstraints(
          minWidth: cellWidth,
          maxWidth: cellWidth,
          maxHeight: constraints.maxHeight,
        ),
        parentUsesSize: true,
      );
      if (child.size.height > maxHeight) maxHeight = child.size.height;
      child = childAfter(child);
    }

    // Honor the incoming height constraint: if the parent forces a taller (or
    // caps at a shorter) row, cells stretch to that height, not just the
    // measured tallest, so the row and its cells stay consistent.
    final double target = maxHeight.clamp(
      constraints.minHeight,
      constraints.maxHeight,
    );

    // Pass 2: re-lay each cell with a MIN height of `target` (never a tight
    // height) to settle the true row height. A tight height would squeeze a
    // cell whose content, laid out for real, needs a hair more than the
    // loose-measured max (sub-pixel text/flex rounding), producing a
    // "RenderFlex overflowed by ~2px" warning (#141). A min constraint instead
    // lets such a cell keep its own (larger) height, so `rowHeight` ends up >=
    // every cell's content and no cell is ever squeezed.
    double rowHeight = target;
    index = 0;
    child = firstChild;
    while (child != null) {
      final double cellWidth = _cellWidth(index, unit, columns);
      child.layout(
        _cellConstraints(index++, cellWidth, target),
        parentUsesSize: true,
      );
      if (child.size.height > rowHeight) rowHeight = child.size.height;
      child = childAfter(child);
    }
    rowHeight = rowHeight.clamp(constraints.minHeight, constraints.maxHeight);

    // Pass 3: lay every cell to the settled `rowHeight` (still a MIN height, so
    // no squeeze) and position it. This equalizes any cell that measured shorter
    // than a sibling which grew in pass 2, so all cells share the row height.
    double dx = 0;
    index = 0;
    child = firstChild;
    while (child != null) {
      final double cellWidth = _cellWidth(index, unit, columns);
      child.layout(
        _cellConstraints(index++, cellWidth, rowHeight),
        parentUsesSize: true,
      );
      (child.parentData as _EqualHeightParentData).offset = Offset(dx, 0);
      dx += cellWidth + _spacing;
      child = childAfter(child);
    }

    final double width = constraints.maxWidth.isFinite
        ? constraints.maxWidth
        : (dx - _spacing).clamp(0.0, double.infinity);
    size = constraints.constrain(Size(width, rowHeight));
  }

  /// The constraints of the cell at [index] in the passes that stretch it to
  /// [minHeight]. A cell that keeps its own height stays loose.
  BoxConstraints _cellConstraints(int index, double width, double minHeight) =>
      BoxConstraints(
        minWidth: width,
        maxWidth: width,
        minHeight: (_keepsHeight?[index] ?? false) ? 0 : minHeight,
        maxHeight: constraints.maxHeight,
      );

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}

/// Marks everything under an `items-stretch` grid, whose cells get the row's
/// height: a flex column there is built as a [WindFlexColumn].
class WindStretchGridScope extends InheritedWidget {
  const WindStretchGridScope({super.key, required super.child});

  /// Whether [context] is under such a grid.
  static bool covers(BuildContext context) =>
      context.getInheritedWidgetOfExactType<WindStretchGridScope>() != null;

  @override
  bool updateShouldNotify(WindStretchGridScope oldWidget) => false;
}

/// A [Column] with the two parts of a CSS flex column that `RenderFlex` lacks.
///
/// The children at [autoTopMargins] (`mt-auto`) get the free height above
/// them, before `justify-content` is applied. With [growsNaturally], a column
/// with no bounded height takes the height of its content, or the minimum it
/// is given, and shares what is left among its `flex-1` children, instead of
/// asserting on a share of an unbounded height.
class WindFlexColumn extends Column {
  const WindFlexColumn({
    super.key,
    super.mainAxisAlignment,
    super.mainAxisSize,
    super.crossAxisAlignment,
    super.verticalDirection,
    super.textBaseline,
    super.spacing,
    super.children,
    required this.autoTopMargins,
    required this.growsNaturally,
    this.overlap = 0,
    this.hidden = const {},
  });

  /// How far each child covers the one before it (`-space-y-*`).
  final double overlap;

  /// Indices into [children] of the `hidden` ones, which pull nothing over.
  final Set<int> hidden;

  /// Indices into [children] of the children with an auto top margin.
  final Set<int> autoTopMargins;

  /// Whether a `flex-1` child is sized this way when the column has no bounded
  /// height.
  final bool growsNaturally;

  @override
  RenderFlex createRenderObject(BuildContext context) =>
      _RenderFlexColumn(
          autoTopMargins: autoTopMargins,
          growsNaturally: growsNaturally,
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
    (renderObject as _RenderFlexColumn)
      ..autoTopMargins = autoTopMargins
      ..growsNaturally = growsNaturally
      ..overlap = overlap
      ..hidden = hidden;
  }
}

class _RenderFlexColumn extends RenderFlex with WindOverlaps {
  _RenderFlexColumn({
    required this._autoTopMargins,
    required this._growsNaturally,
    super.mainAxisAlignment,
    super.mainAxisSize,
    super.crossAxisAlignment,
    super.textDirection,
    super.verticalDirection,
    super.textBaseline,
    super.spacing,
  }) : super(direction: Axis.vertical);

  Set<int> _autoTopMargins;
  set autoTopMargins(Set<int> value) {
    if (setEquals(value, _autoTopMargins)) return;
    _autoTopMargins = value;
    markNeedsLayout();
  }

  bool _growsNaturally;
  set growsNaturally(bool value) {
    if (value == _growsNaturally) return;
    _growsNaturally = value;
    markNeedsLayout();
  }

  @override
  void performLayout() {
    if (_growsNaturally && !constraints.hasBoundedHeight) {
      _layoutUnbounded();
    } else {
      super.performLayout();
    }
    if (_autoTopMargins.isEmpty) return;
    final double free = size.height - _contentHeight((child) => child.size);
    if (free > 0) _placeFromTop(free);
  }

  /// Without this a dry layout of a `flex-1` child under an unbounded height
  /// asserts, as `RenderFlex` cannot share what it was never given.
  @override
  Size computeDryLayout(covariant BoxConstraints constraints) {
    if (!_growsNaturally || constraints.hasBoundedHeight) {
      return super.computeDryLayout(constraints);
    }

    final Map<RenderBox, int> flexes = _takeGrowingFlexes();
    final Size content = super.computeDryLayout(constraints);
    if (flexes.isEmpty) return content;
    _restoreFlexes(flexes);

    final BoxConstraints natural =
        crossAxisAlignment == CrossAxisAlignment.stretch
        ? BoxConstraints.tightFor(width: constraints.maxWidth)
        : BoxConstraints(maxWidth: constraints.maxWidth);

    return _grownSize(
      constraints,
      content,
      flexes,
      (child) => child.getDryLayout(natural),
    );
  }

  /// Lays the growing children out as ordinary ones to find their content
  /// height, sizes the column so every share holds its content (as CSS and
  /// Flutter's own intrinsic height do), then gives each its share.
  void _layoutUnbounded() {
    final Map<RenderBox, int> flexes = _takeGrowingFlexes();
    super.performLayout();
    if (flexes.isEmpty) return;
    _restoreFlexes(flexes);
    size = _grownSize(constraints, size, flexes, (child) => child.size);

    // Only a minimum height, never a maximum: a tight box, as `w-full` or
    // `items-stretch` would make it, is a relayout boundary, and content growing
    // inside it later would not measure the column, and the row, again.
    final double totalFlex = flexes.values.fold(0, (a, b) => a + b);
    final double unit =
        (size.height - _fixedHeight(flexes, (child) => child.size)) / totalFlex;
    final double minWidth = crossAxisAlignment == CrossAxisAlignment.stretch
        ? constraints.maxWidth
        : 0;
    flexes.forEach((RenderBox child, int flex) {
      child.layout(
        BoxConstraints(
          minWidth: minWidth,
          maxWidth: constraints.maxWidth,
          minHeight: unit * flex,
        ),
        parentUsesSize: true,
      );
    });
    _placeFromTop(0);
  }

  /// Makes the `flex-1` children ordinary ones for a pass at their content
  /// height and returns their flex factors for [_restoreFlexes].
  Map<RenderBox, int> _takeGrowingFlexes() {
    final Map<RenderBox, int> flexes = {};
    for (final RenderBox child in getChildrenAsList()) {
      final FlexParentData data = child.parentData! as FlexParentData;
      // A loose child (`shrink`) takes its content height as it stands.
      if ((data.flex ?? 0) == 0 || data.fit == FlexFit.loose) continue;
      flexes[child] = data.flex!;
      data.flex = 0;
    }
    return flexes;
  }

  void _restoreFlexes(Map<RenderBox, int> flexes) {
    flexes.forEach(
      (RenderBox child, int flex) =>
          (child.parentData! as FlexParentData).flex = flex,
    );
  }

  /// [content], grown until every share of [flexes] holds the content of its
  /// child. [sizeOf] is the natural size of a child, real or dry.
  Size _grownSize(
    BoxConstraints constraints,
    Size content,
    Map<RenderBox, int> flexes,
    Size Function(RenderBox child) sizeOf,
  ) {
    double totalFlex = 0;
    double natural = 0;
    flexes.forEach((RenderBox child, int flex) {
      totalFlex += flex;
      natural = math.max(natural, sizeOf(child).height / flex);
    });

    return constraints.constrain(
      Size(
        content.width,
        math.max(
          content.height,
          _fixedHeight(flexes, sizeOf) + natural * totalFlex,
        ),
      ),
    );
  }

  /// The height of everything but the [flexes] children, gaps included.
  double _fixedHeight(
    Map<RenderBox, int> flexes,
    Size Function(RenderBox child) sizeOf,
  ) =>
      _contentHeight(sizeOf) -
      flexes.keys.fold<double>(
        0,
        (double total, RenderBox child) => total + sizeOf(child).height,
      );

  /// Places the children top to bottom, with [free] height in equal parts above
  /// the auto margins. Both callers have used up the rest of the height, so
  /// `justify-content` has nothing left to place.
  void _placeFromTop(double free) {
    final List<RenderBox> children = getChildrenAsList();
    final bool reversed = verticalDirection == VerticalDirection.up;
    double y = 0;
    for (int i = 0; i < children.length; i++) {
      final int index = reversed ? children.length - 1 - i : i;
      final RenderBox child = children[index];
      if (_autoTopMargins.contains(index)) y += free / _autoTopMargins.length;
      final FlexParentData data = child.parentData! as FlexParentData;
      data.offset = Offset(data.offset.dx, y);
      y += child.size.height + spacing;
    }
    placeAroundHidden();
  }

  double _contentHeight(Size Function(RenderBox child) sizeOf) =>
      getChildrenAsList().fold(
        spacing * math.max(0, childCount - 1),
        (double total, RenderBox child) => total + sizeOf(child).height,
      );
}

/// Stretches its child to the enclosing column's cross-axis (width) when that
/// width is bounded, and passes the child through unchanged when it is not.
///
/// This is the intrinsic-safe replacement for the `LayoutBuilder` +
/// `SizedBox(width: double.infinity)` pair that used to gate `flex flex-col`
/// smart cross-axis stretch (and now also drives explicit `items-stretch`
/// columns). Because it is a real [RenderProxyBox] it answers intrinsic and
/// dry-layout queries by delegating to its child, so a stretched column renders
/// under an intrinsic-measuring ancestor (`IntrinsicHeight`, a `Table`, a
/// Flutter grid cell) without the `LayoutBuilder does not support returning
/// intrinsic dimensions` assert. When the incoming width is unbounded (a bare
/// `Row` main-axis slot, `UnconstrainedBox`, a horizontal scroll) it degrades to
/// the child's content width instead of forcing an infinite width.
class WindCrossStretch extends SingleChildRenderObjectWidget {
  const WindCrossStretch({
    super.key,
    this.stretches = true,
    required super.child,
  });

  /// False lays the child out as if bare. The widget stays in the tree, so a
  /// stretch that comes and goes does not mount the child again.
  final bool stretches;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderCrossStretch(stretches);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenderCrossStretch).stretches = stretches;
  }
}

class _RenderCrossStretch extends RenderProxyBox {
  _RenderCrossStretch(this._stretches);

  bool _stretches;
  set stretches(bool value) {
    if (value == _stretches) return;
    _stretches = value;
    markNeedsLayout();
  }

  @override
  void performLayout() {
    final RenderBox? child = this.child;
    if (child == null) {
      size = constraints.smallest;
      return;
    }
    if (_stretches && constraints.maxWidth.isFinite) {
      child.layout(
        BoxConstraints(
          minWidth: constraints.maxWidth,
          maxWidth: constraints.maxWidth,
          minHeight: constraints.minHeight,
          maxHeight: constraints.maxHeight,
        ),
        parentUsesSize: true,
      );
    } else {
      child.layout(constraints, parentUsesSize: true);
    }
    size = child.size;
  }
}

/// A mutable carrier for a flex's resolved main-axis extent, written by
/// [WindMainExtentProvider] during layout and read by [WindFractionBasis]. The
/// same instance is shared (via the widget tree) between the provider and the
/// fractional-basis children it feeds.
class WindMainExtentPort {
  /// The most recent main-axis extent (row width / column height) published by
  /// the enclosing [WindMainExtentProvider]; `null` before the first layout.
  double? value;

  /// Set by `_applyMainAxisBasis` when a FRACTIONAL basis child was wrapped, so
  /// the caller only pays for a [WindMainExtentProvider] when the extent is
  /// actually read (fixed `basis-[Npx]` resolves to a plain `SizedBox`).
  bool needsProvider = false;

  final Set<RenderObject> _dependents = <RenderObject>{};

  /// Registers a consumer render object so it is re-laid out when [value]
  /// changes. A basis child's OWN constraints do not change when the flex's
  /// extent does (a flex hands non-flex children an unbounded main axis), so it
  /// would otherwise skip layout and read a stale extent.
  void addDependent(RenderObject dependent) => _dependents.add(dependent);

  /// Unregisters a consumer render object (on detach or a port swap).
  void removeDependent(RenderObject dependent) => _dependents.remove(dependent);

  /// Publishes a new extent and marks every registered consumer for layout when
  /// the value actually changed.
  void publish(double newValue) {
    if (newValue == value) return;
    value = newValue;
    for (final dependent in _dependents) {
      dependent.markNeedsLayout();
    }
  }
}

/// Publishes the enclosing flex's own main-axis extent (row width / column
/// height) through [port] during layout, so fractional `basis-*` children can
/// resolve their fraction without a `LayoutBuilder`.
///
/// It is a real [RenderProxyBox], so it answers intrinsic/dry-layout queries by
/// delegating to the flex, keeping the whole `basis-*` path intrinsic-safe.
class WindMainExtentProvider extends SingleChildRenderObjectWidget {
  /// The shared carrier the flex's basis children read at layout time.
  final WindMainExtentPort port;

  /// Whether the enclosing flex is a column (main axis is vertical).
  final bool isColumn;

  const WindMainExtentProvider({
    super.key,
    required this.port,
    required this.isColumn,
    required super.child,
  });

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderMainExtentProvider(port, isColumn);

  @override
  void updateRenderObject(
    BuildContext context,
    covariant RenderObject renderObject,
  ) {
    (renderObject as _RenderMainExtentProvider)
      ..port = port
      ..isColumn = isColumn;
  }
}

class _RenderMainExtentProvider extends RenderProxyBox {
  _RenderMainExtentProvider(this._port, this._isColumn);

  WindMainExtentPort _port;
  set port(WindMainExtentPort value) => _port = value;

  bool _isColumn;
  set isColumn(bool value) {
    if (value == _isColumn) return;
    _isColumn = value;
    markNeedsLayout();
  }

  @override
  void performLayout() {
    // Publish the flex's own bounded main extent BEFORE laying it out, so the
    // WindFractionBasis children the flex lays out (top-down) resolve against a
    // fresh value. `publish` marks the registered basis children for layout
    // when the extent changed (they otherwise skip layout with a stale value,
    // since a flex hands them unchanged unbounded main-axis constraints). The
    // marking is done inside `invokeLayoutCallback`, the sanctioned hook for
    // dirtying the subtree during layout. Intrinsic queries never call
    // performLayout, so this stays intrinsic-safe.
    invokeLayoutCallback<Constraints>((_) {
      _port.publish(_isColumn ? constraints.maxHeight : constraints.maxWidth);
    });
    super.performLayout();
  }
}

/// Sizes its child along the flex main axis to [factor] of the extent published
/// by [port] (a fraction of the flex container), matching CSS `flex-basis` for
/// `basis-1/2`, `basis-full`, etc.
///
/// When the published extent is `null` or infinite (an unbounded flex) it
/// passes the child through at its natural size, mirroring the documented
/// degradation of fractional basis on an unbounded main axis. Intrinsic and
/// dry-layout queries delegate to the child, so a fractional `basis-*` renders
/// under an intrinsic-measuring ancestor without a `LayoutBuilder`.
class WindFractionBasis extends SingleChildRenderObjectWidget {
  /// The shared carrier written by the enclosing [WindMainExtentProvider].
  final WindMainExtentPort port;

  /// The main-axis fraction of the flex container (e.g. `0.5` for `basis-1/2`).
  final double factor;

  /// Whether the enclosing flex is a column (basis sizes height, not width).
  final bool isColumn;

  const WindFractionBasis({
    super.key,
    required this.port,
    required this.factor,
    required this.isColumn,
    required super.child,
  });

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderFractionBasis(port, factor, isColumn);

  @override
  void updateRenderObject(
    BuildContext context,
    covariant RenderObject renderObject,
  ) {
    (renderObject as _RenderFractionBasis)
      ..port = port
      ..factor = factor
      ..isColumn = isColumn;
  }
}

class _RenderFractionBasis extends RenderProxyBox {
  _RenderFractionBasis(this._port, this._factor, this._isColumn);

  WindMainExtentPort _port;
  set port(WindMainExtentPort value) {
    if (identical(value, _port)) return;
    if (attached) _port.removeDependent(this);
    _port = value;
    if (attached) _port.addDependent(this);
    markNeedsLayout();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _port.addDependent(this);
  }

  @override
  void detach() {
    _port.removeDependent(this);
    super.detach();
  }

  double _factor;
  set factor(double value) {
    if (value == _factor) return;
    _factor = value;
    markNeedsLayout();
  }

  bool _isColumn;
  set isColumn(bool value) {
    if (value == _isColumn) return;
    _isColumn = value;
    markNeedsLayout();
  }

  @override
  void performLayout() {
    final RenderBox? child = this.child;
    if (child == null) {
      size = constraints.smallest;
      return;
    }
    final double? extent = _port.value;
    if (extent != null && extent.isFinite) {
      final double main = _factor * extent;
      child.layout(
        _isColumn
            ? BoxConstraints(
                minWidth: constraints.minWidth,
                maxWidth: constraints.maxWidth,
                minHeight: main,
                maxHeight: main,
              )
            : BoxConstraints(
                minWidth: main,
                maxWidth: main,
                minHeight: constraints.minHeight,
                maxHeight: constraints.maxHeight,
              ),
        parentUsesSize: true,
      );
    } else {
      child.layout(constraints, parentUsesSize: true);
    }
    size = child.size;
  }
}

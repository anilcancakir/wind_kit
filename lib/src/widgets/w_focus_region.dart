import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../theme/defaults/ring_widths.dart';
import '../theme/wind_theme.dart';
import '../theme/wind_theme_data.dart';

/// **A Focus Region With Memory and Reveal**
///
/// `WFocusRegion` groups the focusable controls of one area (a nav menu, a
/// horizontal card row, a page body) for keyboard and remote navigation:
///
/// - **Grouping:** a [FocusTraversalGroup] with the inherited policy, so Tab
///   finishes the region before it leaves.
/// - **Memory:** the region remembers which descendant held focus last. When
///   an arrow (the D-pad included) or Tab brings focus back from outside, it
///   lands on that descendant instead of the one traversal picked. A tap, a
///   click, or a `requestFocus()` call from code is never redirected, with one
///   exception: a call made while an arrow or Tab press is being handled reads
///   as that key's move. Regions nest: when one focus change enters several,
///   the outermost one restores, so a page body returns to its last row and
///   the row inside it stands aside. `remember: false` turns memory off and
///   keeps the grouping and the reveal.
/// - **Reveal:** a descendant that gains focus is scrolled fully into view in
///   every enclosing scroll view, with room for the theme's focus lift
///   (`WindThemeData.focusScale`) and ring. The region nearest the descendant
///   decides. A [FocusScopeNode] is no control: the focus a route gives its own
///   scope as it opens scrolls nothing.
///
/// ### Example Usage:
///
/// ```dart
/// WFocusRegion(
///   restoreId: 'home/continue-row',
///   child: SizedBox(
///     height: 180,
///     child: ListView(
///       scrollDirection: Axis.horizontal,
///       children: [for (final movie in movies) MovieCard(movie)],
///     ),
///   ),
/// )
/// ```
///
/// A pointer or touch app pays for one traversal group and one [FocusManager]
/// listener per region, plus one [HardwareKeyboard] handler shared by every
/// region. Each focus move inside a region walks its element subtree once to
/// find the control's position.
class WFocusRegion extends StatefulWidget {
  /// The subtree whose focusable descendants belong to the region.
  final Widget child;

  /// Keeps the remembered position when the region's State is recreated (a
  /// tab switch, a lazy list rebuilding).
  ///
  /// The position is stored in the nearest [PageStorage] as the index of the
  /// focused descendant among the region's traversal descendants, in tree
  /// order, and is used only when the remembered node itself is gone or sits
  /// on a route a push covered in a [Navigator] inside the region. Controls on
  /// a covered route or under a [WFocusUncounted] are not counted. When that
  /// index does not exist any
  /// more, traversal's choice stands. Give each region an id unique within
  /// its route. Every route owns its storage, so a
  /// page popped and pushed again starts empty unless a [PageStorage] inside
  /// the page names a bucket that outlives it. When null the memory lives as
  /// long as the State. Changing the id empties the memory until focus moves
  /// again.
  final String? restoreId;

  /// Whether a descendant that gains focus is scrolled fully into view.
  ///
  /// Covers the descendants no nested region holds; those follow their own
  /// region. Defaults to true.
  final bool reveal;

  /// Whether the region remembers its last focused descendant and returns
  /// keyboard and remote entry to it.
  ///
  /// When false the region stores nothing, [restoreId] included, and entry
  /// lands where traversal picks, as it would without the region; grouping and
  /// [reveal] are unchanged. A nested region that remembers still restores on
  /// entry, because one that does not stands aside. Turning memory off drops
  /// what was remembered. Defaults to true.
  final bool remember;

  /// Creates a focus region around [child].
  const WFocusRegion({
    super.key,
    required this.child,
    this.restoreId,
    this.reveal = true,
    this.remember = true,
  });

  @override
  State<WFocusRegion> createState() => _WFocusRegionState();
}

/// **A Stop a Focus Region Does Not Count**
///
/// Marks controls that are there on one visit and gone on the next (a
/// promoted card between two others, a notice in a rail). [WFocusRegion]
/// remembers a position as an index, and such a control would shift every
/// index after it.
///
/// Arrows and Tab reach the controls inside as before, and the region returns
/// to one of them while it is still mounted. Only the index leaves them out:
/// once such a control is gone, the region returns to the counted control the
/// user was on last.
///
/// ```dart
/// WFocusRegion(
///   restoreId: 'home/continue-row',
///   child: Row(
///     children: [
///       MovieCard(first),
///       if (offer != null) WFocusUncounted(child: OfferCard(offer)),
///       for (final movie in rest) MovieCard(movie),
///     ],
///   ),
/// )
/// ```
///
/// A region built anew uses the index too, so it returns to the counted
/// control even while the marked one is there. Outside a [WFocusRegion] the
/// marker changes nothing.
///
/// A flex `WDiv` reads the layout classes of its direct children, and a marker
/// between the two hides them, as any wrapper does. Give the marker a `WDiv`
/// of its own there, `WDiv(child: WFocusUncounted(...))`, with the child's
/// layout classes on it when it has any.
class WFocusUncounted extends StatelessWidget {
  /// The subtree whose focusable descendants are not counted.
  final Widget child;

  /// Creates a marker around [child].
  const WFocusUncounted({super.key, required this.child});

  @override
  Widget build(BuildContext context) => child;
}

class _WFocusRegionState extends State<WFocusRegion> {
  /// How long a reveal scrolls for: short enough to keep up with a held
  /// arrow key, long enough for the eye to follow the row.
  static const Duration _revealDuration = Duration(milliseconds: 200);

  /// Decelerates into place, as a remote-driven row settles on its item.
  static const Curve _revealCurve = Curves.easeOutCubic;

  /// The non-focusable node whose `hasFocus` tells whether focus is inside.
  final FocusNode _regionNode = FocusNode(debugLabel: 'WFocusRegion');

  /// The descendant that held primary focus last, held weakly so a disposed
  /// node is never kept alive.
  WeakReference<FocusNode>? _remembered;

  /// The remembered descendant's index among the traversal descendants.
  ///
  /// Null until something inside is focused; the stored index under
  /// [WFocusRegion.restoreId] is read in its place then.
  int? _index;

  /// Whether focus was inside the region at the last focus change, so a
  /// change can be told apart as an entry from outside.
  bool _hadFocus = false;

  /// The primary focus as of the last focus change, held weakly, so the
  /// change being handled can tell whether it also entered an enclosing
  /// region.
  WeakReference<FocusNode>? _previousPrimary;

  /// The keys Flutter's default shortcuts move focus with; the D-pad and the
  /// remote arrive as the arrows. Enter or a letter that moves focus does so
  /// through the app's own code, whose choice stands.
  static final Set<LogicalKeyboardKey> _traversalKeys = {
    LogicalKeyboardKey.arrowUp,
    LogicalKeyboardKey.arrowDown,
    LogicalKeyboardKey.arrowLeft,
    LogicalKeyboardKey.arrowRight,
    LogicalKeyboardKey.tab,
  };

  /// Whether the focus change being applied was requested while a traversal
  /// key was being dispatched; shared by every region.
  static bool _keyed = false;

  /// How many regions are mounted, so the shared key handler lives exactly as
  /// long as one of them does.
  static int _mounted = 0;

  @override
  void initState() {
    super.initState();
    if (_mounted++ == 0) HardwareKeyboard.instance.addHandler(_markKeyed);
    FocusManager.instance.addListener(_handleFocusChange);
    _previousPrimary = _weakly(FocusManager.instance.primaryFocus);
  }

  @override
  void didUpdateWidget(covariant WFocusRegion oldWidget) {
    super.didUpdateWidget(oldWidget);

    // Memory recorded under another identity must not apply to this one.
    if (widget.restoreId != oldWidget.restoreId) {
      _remembered = null;
      _index = null;
    }

    // A region told to forget keeps nothing that could outlive the switch,
    // the stored index included, which a later State would otherwise read.
    // The index sits under the id it was written with, which the same rebuild
    // may have changed.
    if (!widget.remember && oldWidget.remember) _forget(oldWidget.restoreId);
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_handleFocusChange);
    if (--_mounted == 0) HardwareKeyboard.instance.removeHandler(_markKeyed);
    _regionNode.dispose();
    super.dispose();
  }

  /// The one handler every region shares. It only marks: a key is never
  /// consumed here, so shortcuts and text fields see it as before.
  ///
  /// This runs before the key reaches the shortcuts, and the focus manager
  /// applies what they request in a microtask queued after the outer one here.
  /// The inner one therefore clears the mark right after that change, so a
  /// key that moved nothing cannot claim a later click or `requestFocus()`.
  static bool _markKeyed(KeyEvent event) {
    if (event is! KeyUpEvent && _traversalKeys.contains(event.logicalKey)) {
      _keyed = true;
      scheduleMicrotask(() => scheduleMicrotask(() => _keyed = false));
    }

    return false;
  }

  /// Runs on every primary focus change in the app.
  ///
  /// A move inside the region never notifies the region's own node (it stays
  /// on the focus path), so the manager's listener is the one that sees
  /// every descendant gain focus.
  void _handleFocusChange() {
    // 1. Classify the change before the flags are reset for the next one.
    final bool hasFocus = _regionNode.hasFocus;
    final bool entered = hasFocus && !_hadFocus;
    final FocusNode? previous = _previousPrimary?.target;
    final FocusNode? primary = FocusManager.instance.primaryFocus;
    _hadFocus = hasFocus;
    _previousPrimary = _weakly(primary);

    if (!hasFocus || primary == null) return;

    // 2. Keyboard or remote entry goes back to the remembered descendant;
    //    the change that request makes runs this method again. A region inside
    //    the restoring one stops here too: [primary] is only traversal's pick
    //    on the way, and remembering it would replace the card the user left.
    if (entered && _keyed) {
      final _WFocusRegionState? outermost = _outermostEntered(previous);
      final FocusNode? target = outermost?._restoreTarget();
      if (target != null && !identical(target, primary)) {
        if (identical(outermost, this)) target.requestFocus();

        return;
      }
    }

    // 3. Remember and reveal where focus landed. The region nearest the
    //    control decides about the reveal, so a row can opt out of a page's.
    if (widget.remember) _remember(primary);
    final bool nearest = identical(
      primary.context?.findAncestorStateOfType<_WFocusRegionState>(),
      this,
    );
    if (widget.reveal && nearest) _reveal(primary);
  }

  /// The outermost remembering region the change from [previous] entered,
  /// this one included; it restores and the ones inside it stand aside. Null
  /// when none of the entered regions remembers.
  ///
  /// Every region requests focus from its own listener and the last request
  /// wins, so an inner row's memory would overwrite the page's. The walk up
  /// ends at the first region that already held [previous], because every
  /// region around that one held it too. A region with `remember` off is
  /// walked through, never picked. Each is searched downwards, as in
  /// [_restoreTarget].
  _WFocusRegionState? _outermostEntered(FocusNode? previous) {
    _WFocusRegionState? remembering;
    _WFocusRegionState region = this;
    while (true) {
      if (region.widget.remember) remembering = region;
      final _WFocusRegionState? enclosing = region.context
          .findAncestorStateOfType<_WFocusRegionState>();
      if (enclosing == null ||
          (previous != null &&
              enclosing._regionNode.descendants.contains(previous))) {
        return remembering;
      }
      region = enclosing;
    }
  }

  static WeakReference<FocusNode>? _weakly(FocusNode? node) {
    return node == null ? null : WeakReference<FocusNode>(node);
  }

  /// The live remembered node, else the descendant at the remembered index.
  FocusNode? _restoreTarget() {
    final FocusNode? live = _remembered?.target;
    // Walked down from the region, not up from the node: a node a widget let
    // go of can keep a stale parent link while the region no longer lists it.
    if (live != null &&
        live.canRequestFocus &&
        _regionNode.descendants.contains(live) &&
        !_isCovered(live)) {
      return live;
    }
    _remembered = null;

    final int? index = _index ?? _storedIndex();
    if (index == null) return null;

    return _stopsInTreeOrder().elementAtOrNull(index);
  }

  /// The region's traversal descendants in the order the widget tree lists
  /// them, without those under a [WFocusUncounted].
  ///
  /// The focus tree lists them in the order they attached, which a row that
  /// loads late or a lazy list scrolled back changes, so an index into it
  /// names another control once the region is built anew. Positions on screen
  /// would not do either: they move with every scroll offset.
  List<FocusNode> _stopsInTreeOrder() {
    final Map<BuildContext?, List<FocusNode>> byContext = {};
    for (final FocusNode node in _regionNode.traversalDescendants) {
      if (_isCovered(node)) continue;
      byContext.putIfAbsent(node.context, () => []).add(node);
    }

    final List<FocusNode> ordered = [];
    void visit(Element element) {
      if (element.widget is WFocusUncounted) return;

      ordered.addAll(byContext[element] ?? const []);
      element.visitChildren(visit);
    }

    (context as Element).visitChildren(visit);

    return ordered;
  }

  /// Whether [node] sits on a route a push covered, inside a [Navigator] the
  /// region holds.
  ///
  /// The route sets `skipTraversal` on its own scope only and leaves its
  /// controls focusable, so `traversalDescendants` keeps them. Any other
  /// scope that skips traversal skips only itself, and Flutter's traversal
  /// still visits its children, so a scope counts only when it is the top
  /// scope of a route of the [Navigator] directly above it and that route is
  /// not current. Only the scopes below the region count: a scope above it
  /// (the region's own page while a push covers it) says nothing about which
  /// of the region's controls are visible.
  bool _isCovered(FocusNode node) {
    return node.ancestors
        .takeWhile((FocusNode ancestor) => !identical(ancestor, _regionNode))
        .any(_isCoveredRouteScope);
  }

  static bool _isCoveredRouteScope(FocusNode node) {
    final BuildContext? context = node.context;
    if (node is! FocusScopeNode || !node.skipTraversal || context == null) {
      return false;
    }

    // 1. A route's scope sits directly under its navigator's node; so does a
    //    scope an overlay entry (a popover) builds, hence step 2.
    final NavigatorState? navigator = Navigator.maybeOf(context);
    if (navigator == null || !identical(node.parent, navigator.focusNode)) {
      return false;
    }

    // 2. Only a route's own scope finds a route of that navigator above it;
    //    an overlay entry finds the route hosting the navigator, if any. The
    //    lookup registers the scope's element as a dependent of the route's
    //    status, which the route rebuilds on every status change anyway.
    final ModalRoute<Object?>? route = ModalRoute.of(context);

    return route != null &&
        identical(route.navigator, navigator) &&
        !route.isCurrent;
  }

  void _remember(FocusNode primary) {
    _remembered = WeakReference<FocusNode>(primary);

    // A node that skips traversal or is not counted has no index; the last
    // one stays.
    final int index = _stopsInTreeOrder().indexOf(primary);
    if (index < 0) return;

    _index = index;
    final String? restoreId = widget.restoreId;
    if (restoreId != null) {
      PageStorage.maybeOf(context)
          ?.writeState(context, index, identifier: _storageKey(restoreId));
    }
  }

  /// Empties the memory and the index stored under [restoreId].
  void _forget(String? restoreId) {
    _remembered = null;
    _index = null;
    if (restoreId != null) {
      PageStorage.maybeOf(context)
          ?.writeState(context, null, identifier: _storageKey(restoreId));
    }
  }

  int? _storedIndex() {
    final String? restoreId = widget.restoreId;
    if (restoreId == null) return null;

    final Object? stored = PageStorage.maybeOf(context)
        ?.readState(context, identifier: _storageKey(restoreId));

    return stored is int ? stored : null;
  }

  /// Namespaced, so a region's id cannot collide with another widget's raw
  /// string identifier in the same bucket.
  (String, String) _storageKey(String restoreId) => ('WFocusRegion', restoreId);

  /// Scrolls [node]'s box into view in every enclosing scroll view, inflated
  /// by the room its lift and ring paint into.
  ///
  /// The lift grows the box around its centre by `(focusScale - 1) / 2` of
  /// its extent on each side, per axis, so a wide row is not inflated
  /// vertically by its width. The ring allowance is the bare `ring` width
  /// plus the `ring-offset-2` offset, the pair a focus ring is usually drawn
  /// with.
  void _reveal(FocusNode node) {
    // A scope holds the focus while no control does: a route that just opened
    // gives it to its own, whose box is the whole page.
    if (node is FocusScopeNode) return;

    // A Focus around a sliver has no box to inflate.
    final RenderObject? object = node.context?.findRenderObject();
    if (object is! RenderBox || !object.hasSize) return;

    final WindThemeData? theme = WindTheme.maybeDataOf(context);
    final double scale = theme?.focusScale ?? 1.0;
    final double ring =
        (theme?.ringWidths ?? WindRingWidths.widths)['DEFAULT']! +
        (theme?.ringOffsets ?? WindRingWidths.offsets)['2']!;

    final Size size = object.size;
    final double dx = size.width * (scale - 1) / 2 + ring;
    final double dy = size.height * (scale - 1) / 2 + ring;

    object.showOnScreen(
      rect: Rect.fromLTRB(-dx, -dy, size.width + dx, size.height + dy),
      duration: _revealDuration,
      curve: _revealCurve,
    );
  }

  @override
  Widget build(BuildContext context) {
    return FocusTraversalGroup(
      // Left null, the group would fall back to reading order.
      policy: FocusTraversalGroup.maybeOf(context),
      child: Focus(
        focusNode: _regionNode,
        canRequestFocus: false,
        skipTraversal: true,
        includeSemantics: false,
        child: widget.child,
      ),
    );
  }
}

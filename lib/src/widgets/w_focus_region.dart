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
///   focus comes back from outside by the keyboard or the remote (an arrow,
///   Tab, the D-pad), it lands on that descendant instead of the one
///   traversal picked. A tap, a click, or a `requestFocus()` call from code
///   that focuses a child is never redirected: only a focus change that a key
///   press caused is. Regions nest: when one focus change enters several, the
///   outermost one restores, so a page body returns to its last row and the
///   row inside it stands aside.
/// - **Reveal:** a descendant that gains focus is scrolled fully into view in
///   every enclosing scroll view, with room for the theme's focus lift
///   (`WindThemeData.focusScale`) and ring.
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
/// A pointer or touch app pays for one traversal group, one pointer
/// [Listener] and one [FocusManager] listener per region, plus one
/// [HardwareKeyboard] handler shared by every region that counts key presses;
/// nothing else runs until focus moves.
class WFocusRegion extends StatefulWidget {
  /// The subtree whose focusable descendants belong to the region.
  final Widget child;

  /// Keeps the remembered position when the region's State is recreated (a
  /// tab switch, a route popped and pushed again, a lazy list rebuilding).
  ///
  /// The position is stored in the nearest [PageStorage] as the index of the
  /// focused descendant among the region's traversal descendants, and is used
  /// only when the remembered node itself is gone. When that index does not
  /// exist any more, traversal's choice stands. Give each region a key unique
  /// within its route. When null the memory lives as long as the State.
  final String? restoreId;

  /// Whether a descendant that gains focus is scrolled fully into view.
  ///
  /// Defaults to true.
  final bool reveal;

  /// Creates a focus region around [child].
  const WFocusRegion({
    super.key,
    required this.child,
    this.restoreId,
    this.reveal = true,
  });

  @override
  State<WFocusRegion> createState() => _WFocusRegionState();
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

  /// Counts the key presses and repeats the app has seen, across regions.
  ///
  /// A key release does not count: it follows the press that moved focus, so
  /// it would make the next focus change from code read as a key's.
  static int _keySequence = 0;

  /// How many regions are mounted, so the shared key handler lives exactly as
  /// long as one of them does.
  static int _mounted = 0;

  /// [_keySequence] as of the last focus change; a focus change arrived by a
  /// key only when the count has moved since.
  int _seenSequence = _keySequence;

  /// [_keySequence] when a pointer last went down inside the region.
  ///
  /// A key that moved no focus (a modifier, a letter typed in a field outside)
  /// leaves the count moved, so the click after it would read as a key's.
  /// While the count still equals this value no key has come since the press.
  /// Clearing it on pointer up would be too early, because a tap's focus
  /// request lands after the up event has passed this region.
  int? _pointerSequence;

  @override
  void initState() {
    super.initState();
    if (_mounted++ == 0) HardwareKeyboard.instance.addHandler(_countKey);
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
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_handleFocusChange);
    if (--_mounted == 0) HardwareKeyboard.instance.removeHandler(_countKey);
    _regionNode.dispose();
    super.dispose();
  }

  void _handlePointerDown(PointerDownEvent event) {
    _pointerSequence = _keySequence;
  }

  /// The one handler every region shares. It only counts: a key is never
  /// consumed here, so shortcuts and text fields see it as before.
  static bool _countKey(KeyEvent event) {
    if (event is! KeyUpEvent) _keySequence++;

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
    final bool keyed =
        _keySequence != _seenSequence && _keySequence != _pointerSequence;
    final FocusNode? previous = _previousPrimary?.target;
    final FocusNode? primary = FocusManager.instance.primaryFocus;
    _hadFocus = hasFocus;
    _previousPrimary = _weakly(primary);
    _seenSequence = _keySequence;

    if (!hasFocus || primary == null) return;

    // 2. Keyboard or remote entry goes back to the remembered descendant;
    //    the change that request makes runs this method again.
    final bool byKeys =
        FocusManager.instance.highlightMode == FocusHighlightMode.traditional;
    if (entered &&
        byKeys &&
        keyed &&
        !_enclosingRegionEntered(previous) &&
        _restore(primary)) {
      return;
    }

    // 3. Remember and reveal where focus landed.
    _remember(primary);
    if (widget.reveal) _reveal(primary);
  }

  /// Whether the nearest enclosing region was entered by the same change,
  /// that is, [previous] focus was outside it too.
  ///
  /// The outermost entered region restores and the ones inside it stand
  /// aside: every region requests focus from its own listener, the last
  /// request wins, and an inner row's memory would overwrite the page's.
  /// Only the nearest one is asked, because focus already inside it is
  /// inside every region around it. Walked down from that region, as in
  /// [_restoreTarget].
  bool _enclosingRegionEntered(FocusNode? previous) {
    final _WFocusRegionState? enclosing = context
        .findAncestorStateOfType<_WFocusRegionState>();
    if (enclosing == null) return false;

    return previous == null ||
        !enclosing._regionNode.descendants.contains(previous);
  }

  static WeakReference<FocusNode>? _weakly(FocusNode? node) {
    return node == null ? null : WeakReference<FocusNode>(node);
  }

  /// Moves focus to the remembered descendant; false when there is none or
  /// it already has focus.
  bool _restore(FocusNode primary) {
    final FocusNode? target = _restoreTarget();
    if (target == null || identical(target, primary)) return false;

    target.requestFocus();

    return true;
  }

  /// The live remembered node, else the descendant at the remembered index.
  FocusNode? _restoreTarget() {
    final FocusNode? live = _remembered?.target;
    // Walked down from the region, not up from the node: a node a widget let
    // go of can keep a stale parent link while the region no longer lists it.
    if (live != null &&
        live.canRequestFocus &&
        _regionNode.descendants.contains(live)) {
      return live;
    }
    _remembered = null;

    final int? index = _index ?? _storedIndex();
    if (index == null) return null;

    return _regionNode.traversalDescendants.elementAtOrNull(index);
  }

  void _remember(FocusNode primary) {
    _remembered = WeakReference<FocusNode>(primary);

    // A node that skips traversal has no index; the last one stays.
    final int index = _regionNode.traversalDescendants.toList().indexOf(
      primary,
    );
    if (index < 0) return;

    _index = index;
    final String? restoreId = widget.restoreId;
    if (restoreId != null) {
      PageStorage.maybeOf(context)
          ?.writeState(context, index, identifier: _storageKey(restoreId));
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
      child: Focus(
        focusNode: _regionNode,
        canRequestFocus: false,
        skipTraversal: true,
        includeSemantics: false,
        child: Listener(onPointerDown: _handlePointerDown, child: widget.child),
      ),
    );
  }
}

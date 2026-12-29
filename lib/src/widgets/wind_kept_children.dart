import 'dart:math' as math;

import 'package:flutter/foundation.dart' show internal;
import 'package:flutter/widgets.dart';

/// Builds a flex from the widgets its wrappers go around, so that a wrapper
/// which comes or goes never mounts a child again (#470).
///
/// Flutter matches siblings by the type and key of the outermost widget, which
/// a `Flexible` or a stretch around one child changes, for that child and for
/// the unkeyed ones between it and the next that did not change. So each child
/// is put under a [GlobalKey] of its own, and its element moves to wherever the
/// wrappers put it. The key is handed from one build to the next by the child's
/// key. Without one it stays at its position while as many children stand
/// there and no key moves, as in any flex. Else it follows the two ends of the
/// list while type and wrapper classes agree, and between those the order of the
/// children of one type: a box that leaves from before an equal typed one does
/// not hand it its State.
///
/// One move cannot be made: an element is activated at its new place with the
/// widgets it was last built with, so a child that wrapped itself in `Expanded`
/// or `Flexible` cannot be moved inside another one. It is mounted again, as
/// the box under its own wrapper would be anyway.
@internal
class WindKeptChildren extends StatefulWidget {
  const WindKeptChildren({
    super.key,
    required this.children,
    required this.shapeOf,
    required this.builder,
  });

  /// The children of the flex, in the order it draws them.
  final List<Widget> children;

  /// What decides the wrapper of a child, which tells two of one type apart.
  final String Function(Widget child) shapeOf;

  /// Builds the flex out of what [WindKept] holds for each of [children].
  final Widget Function(BuildContext context, WindKept kept) builder;

  @override
  State<WindKeptChildren> createState() => _WindKeptChildrenState();
}

class _WindKeptChildrenState extends State<WindKeptChildren> {
  WindKept _kept = WindKept._(const [], const []);

  @override
  Widget build(BuildContext context) {
    // The flex cannot report two siblings with one key: it sees the keys below.
    assert(!debugChildrenHaveDuplicateKeys(widget, widget.children));
    _kept = _kept._next(widget.children, widget.shapeOf);

    return widget.builder(context, _kept);
  }
}

/// The children of one build of a flex, each to be taken once: [bare] as the
/// flex child itself, or [wrapped] for inside a wrapper: a `Flexible`, an
/// `Expanded`, a stretch or a `basis-*` box.
@internal
class WindKept {
  WindKept._(this._children, this._keys)
    : _isWrapped = List<bool>.filled(_children.length, false),
      _wasWrapped = List<bool>.filled(_children.length, false);

  final List<Widget> _children;
  final List<GlobalKey?> _keys;

  /// Whether each child goes inside a wrapper, in this build and in the one
  /// before.
  final List<bool> _isWrapped;
  final List<bool> _wasWrapped;

  /// Whether [child] is kept under a key: all but a gap, which holds nothing,
  /// and one with a [GlobalKey], which moves by itself.
  static bool _isKept(Widget child) =>
      child.key is! GlobalKey && !(child is SizedBox && child.child == null);

  /// The child at [index] as it is.
  Widget bare(int index) => _held(index);

  /// The child at [index], for inside a wrapper.
  Widget wrapped(int index) {
    _isWrapped[index] = true;
    if (!_wasWrapped[index] && _drawsFlexWrapper(_keys[index])) {
      _keys[index] = GlobalKey();
    }

    return _held(index);
  }

  /// Whether what stands under [key] puts an `Expanded` or `Flexible` above its
  /// first box. Read off the elements, so it answers for a widget of the app
  /// too; during this build they are still the ones of the build before.
  static bool _drawsFlexWrapper(GlobalKey? key) {
    bool found = false;
    void visit(Element element) {
      if (element.widget is Flexible) {
        found = true;
      } else if (element is! RenderObjectElement) {
        element.visitChildren(visit);
      }
    }

    (key?.currentContext as Element?)?.visitChildren(visit);

    return found;
  }

  Widget _held(int index) {
    final Widget child = _children[index];
    final GlobalKey? key = _keys[index];

    return key == null ? child : KeyedSubtree(key: key, child: child);
  }

  /// The holder of [next], with the key of each child handed on.
  WindKept _next(List<Widget> next, String Function(Widget child) shapeOf) {
    final List<int?> from = _carriedOn(next, shapeOf);
    final WindKept kept = WindKept._(List<Widget>.of(next), [
      for (final (int i, Widget child) in next.indexed)
        if (!_isKept(child))
          null
        else
          (from[i] == null ? null : _keys[from[i]!]) ?? GlobalKey(),
    ]);
    for (int i = 0; i < next.length; i++) {
      if (from[i] case final int old) {
        kept._wasWrapped[i] = _isWrapped[old];
      }
    }

    return kept;
  }

  /// For each of [next], the index of the child before that it carries on, or
  /// null for a new one.
  List<int?> _carriedOn(
    List<Widget> next,
    String Function(Widget child) shapeOf,
  ) {
    final List<int?> from = List<int?>.filled(next.length, null);

    // 1. A keyed child is found by its key, wherever it stands.
    final Map<Key, int> keyed = {
      for (final (int i, Widget child) in _children.indexed)
        if (child.key case final Key key) key: i,
    };
    for (final (int i, Widget child) in next.indexed) {
      final int? old = keyed[child.key];
      if (old != null && Widget.canUpdate(_children[old], child)) {
        from[i] = old;
      }
    }

    // 2. As many as before and no key moved: by position, as Flutter does, so a
    // className that shifts onto a neighbour moves no State.
    if (next.length == _children.length &&
        next.indexed.every(
          (entry) => entry.$2.key == _children[entry.$1].key,
        )) {
      for (int i = 0; i < next.length; i++) {
        if (next[i].key == null && Widget.canUpdate(_children[i], next[i])) {
          from[i] = i;
        }
      }

      return from;
    }

    // 3. The ends that agree, which is the whole list in most of the rest.
    bool agrees(int old, int now) =>
        Widget.canUpdate(_children[old], next[now]) &&
        shapeOf(_children[old]) == shapeOf(next[now]);
    int start = 0;
    while (start < _children.length &&
        start < next.length &&
        agrees(start, start)) {
      from[start] = start;
      start++;
    }
    int oldEnd = _children.length;
    int newEnd = next.length;
    while (oldEnd > start && newEnd > start && agrees(oldEnd - 1, newEnd - 1)) {
      from[--newEnd] = --oldEnd;
    }

    // 4. The best order-keeping pairing of what is left between them: 2 for the
    // same type and flex classes, 1 for the same type, 0 for two that cannot
    // carry each other on.
    final List<int> before = [
      for (int i = start; i < oldEnd; i++)
        if (_children[i].key == null && _isKept(_children[i])) i,
    ];
    final List<int> after = [
      for (int i = start; i < newEnd; i++)
        if (next[i].key == null && _isKept(next[i])) i,
    ];
    int score(int a, int b) {
      if (agrees(before[a], after[b])) return 2;

      return Widget.canUpdate(_children[before[a]], next[after[b]]) ? 1 : 0;
    }

    // A middle that agrees one for one, as around two keys that traded places,
    // has one best pairing and needs no search.
    if (before.length == after.length &&
        Iterable<int>.generate(before.length).every((i) => score(i, i) == 2)) {
      for (int i = 0; i < before.length; i++) {
        from[after[i]] = before[i];
      }

      return from;
    }

    final List<List<int>> best = List.generate(
      before.length + 1,
      (_) => List<int>.filled(after.length + 1, 0),
    );
    for (int a = before.length - 1; a >= 0; a--) {
      for (int b = after.length - 1; b >= 0; b--) {
        final int pair = score(a, b);
        best[a][b] = math.max(
          pair == 0 ? 0 : pair + best[a + 1][b + 1],
          math.max(best[a + 1][b], best[a][b + 1]),
        );
      }
    }
    for (int a = 0, b = 0; a < before.length && b < after.length;) {
      final int pair = score(a, b);
      if (pair > 0 && best[a][b] == pair + best[a + 1][b + 1]) {
        from[after[b++]] = before[a++];
      } else if (best[a][b] == best[a + 1][b]) {
        a++;
      } else {
        b++;
      }
    }

    return from;
  }
}

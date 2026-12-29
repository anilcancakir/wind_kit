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
/// key, else by position, as Flutter does, while as many children stand there
/// and each can take over from the one before. Once they come or go it follows
/// their order between two of one type, where one with the same className is
/// preferred: a box that leaves from before an equal typed one does not hand it
/// its State.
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
    required this.classNameOf,
    required this.builder,
  });

  /// The children of the flex, in the order it draws them.
  final List<Widget> children;

  /// The className of a child, which tells two children of one type apart.
  final String? Function(Widget child) classNameOf;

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
    _kept = _kept._next(widget.children, widget.classNameOf);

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
  WindKept _next(
    List<Widget> next,
    String? Function(Widget child) classNameOf,
  ) {
    final List<int?> from = _carriedOn(next, classNameOf);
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
    String? Function(Widget child) classNameOf,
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

    // 2. The rest keep their order: 2 for the same type and className, 1 for
    // the same type, 0 for two that cannot carry each other on.
    final List<int> before = [
      for (final (int i, Widget child) in _children.indexed)
        if (child.key == null && _isKept(child)) i,
    ];
    final List<int> after = [
      for (final (int i, Widget child) in next.indexed)
        if (child.key == null && _isKept(child)) i,
    ];
    int score(int a, int b) {
      final Widget old = _children[before[a]];
      final Widget now = next[after[b]];
      if (!Widget.canUpdate(old, now)) return 0;

      return classNameOf(old) == classNameOf(now) ? 2 : 1;
    }

    // 3. As many as before, each able to take over in place: by position, so a
    // className that shifts onto a neighbour moves no State.
    if (before.length == after.length &&
        Iterable<int>.generate(before.length).every((i) => score(i, i) > 0)) {
      for (int i = 0; i < before.length; i++) {
        from[after[i]] = before[i];
      }

      return from;
    }

    // 4. The ends that agree in full need no search, which is the whole list in
    // most rebuilds.
    int start = 0;
    while (start < before.length &&
        start < after.length &&
        score(start, start) == 2) {
      from[after[start]] = before[start];
      start++;
    }
    int oldEnd = before.length;
    int newEnd = after.length;
    while (oldEnd > start &&
        newEnd > start &&
        score(oldEnd - 1, newEnd - 1) == 2) {
      from[after[--newEnd]] = before[--oldEnd];
    }

    // 5. The best order-keeping pairing of what is left between them.
    final List<List<int>> best = List.generate(
      oldEnd - start + 1,
      (_) => List<int>.filled(newEnd - start + 1, 0),
    );
    for (int a = oldEnd - 1; a >= start; a--) {
      for (int b = newEnd - 1; b >= start; b--) {
        final int pair = score(a, b);
        best[a - start][b - start] = math.max(
          pair == 0 ? 0 : pair + best[a - start + 1][b - start + 1],
          math.max(
            best[a - start + 1][b - start],
            best[a - start][b - start + 1],
          ),
        );
      }
    }
    for (int a = start, b = start; a < oldEnd && b < newEnd;) {
      final int pair = score(a, b);
      if (pair > 0 &&
          best[a - start][b - start] ==
              pair + best[a - start + 1][b - start + 1]) {
        from[after[b++]] = before[a++];
      } else if (best[a - start][b - start] == best[a - start + 1][b - start]) {
        a++;
      } else {
        b++;
      }
    }

    return from;
  }
}

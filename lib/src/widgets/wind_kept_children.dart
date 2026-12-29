import 'package:flutter/foundation.dart' show internal;
import 'package:flutter/widgets.dart';

/// Builds a flex from the widgets its wrappers go around, so that a wrapper
/// which comes or goes never mounts a child again (#470).
///
/// Flutter matches siblings by the type and key of the outermost widget, which
/// a `Flexible` or a stretch around one child changes, for that child and for
/// the unkeyed ones between it and the next that did not change. So each child
/// is put under a [GlobalKey] of its own, and its element moves to wherever the
/// wrappers put it. The key is handed from one build to the next as Flutter
/// matches the children themselves, wrappers aside: by the child's key, else by
/// position, so no State moves that would not move without the flex.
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
    required this.builder,
  });

  /// The children of the flex, in the order it draws them.
  final List<Widget> children;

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
    _kept = _kept._next(widget.children);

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
  WindKept _next(List<Widget> next) {
    final List<int?> from = _carriedOn(next);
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
  List<int?> _carriedOn(List<Widget> next) {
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

    // 2. The rest as Flutter matches children, wrappers aside: by position in a
    // list as long as before, else from the top and from the bottom.
    bool carries(int old, int now) =>
        next[now].key == null && Widget.canUpdate(_children[old], next[now]);
    if (next.length == _children.length) {
      for (int i = 0; i < next.length; i++) {
        if (carries(i, i)) from[i] = i;
      }
    } else {
      int start = 0;
      while (start < _children.length &&
          start < next.length &&
          Widget.canUpdate(_children[start], next[start])) {
        from[start] = start;
        start++;
      }
      int oldEnd = _children.length;
      int newEnd = next.length;
      while (oldEnd > start &&
          newEnd > start &&
          Widget.canUpdate(_children[oldEnd - 1], next[newEnd - 1])) {
        from[--newEnd] = --oldEnd;
      }
    }

    return from;
  }
}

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
/// key. Without one it passes from the two ends of the list, first between
/// children that agree in type and wrapper classes, then in type alone, and what
/// is left between is new. Only a row that clips or spreads also pairs the middle,
/// place for place ([WindKeptChildren.pairsMiddle]): a State that reaches another
/// child can show what was typed there.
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
    required this.pairsMiddle,
    required this.builder,
  });

  /// The children of the flex, in the order it draws them.
  final List<Widget> children;

  /// What decides the wrapper of a child, which tells two of one type apart.
  final String Function(Widget child) shapeOf;

  /// Whether a child between the two ends may be handed the State at its place:
  /// only in a row that clips, or spreads with no child growing.
  final bool pairsMiddle;

  /// Builds the flex out of what [WindKept] holds for each of [children].
  final Widget Function(BuildContext context, WindKept kept) builder;

  @override
  State<WindKeptChildren> createState() => _WindKeptChildrenState();
}

class _WindKeptChildrenState extends State<WindKeptChildren> {
  WindKept _kept = WindKept._(const [], const [], pairsMiddle: false);

  @override
  Widget build(BuildContext context) {
    _kept = _kept._next(
      widget.children,
      widget.shapeOf,
      pairsMiddle: widget.pairsMiddle,
    );

    final Widget flex = widget.builder(context, _kept);
    assert(_reportDuplicateKeys());

    return flex;
  }

  /// Reports two siblings with one key where the flex cannot: it sees the keys
  /// below them, unless both went into a wrapper, which carries their key.
  /// Reported and not thrown, so the flex still draws.
  bool _reportDuplicateKeys() {
    final Map<Key, int> seen = {};
    for (final (int i, Widget child) in widget.children.indexed) {
      final Key? key = child.key;
      if (key == null) continue;
      final int first = seen.putIfAbsent(key, () => i);
      if (first == i || _kept._isWrapped[first] && _kept._isWrapped[i]) {
        continue;
      }
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: FlutterError(
            'Duplicate keys found.\n'
            'Two children of a flex have the key $key.',
          ),
          library: 'wind_kit',
        ),
      );
    }

    return true;
  }
}

/// The children of one build of a flex, each to be taken once: [bare] as the
/// flex child itself, or [wrapped] for inside a wrapper: a `Flexible`, an
/// `Expanded`, a stretch or a `basis-*` box.
@internal
class WindKept {
  WindKept._(this._children, this._keys, {required this._pairsMiddle})
    : _isWrapped = List<bool>.filled(_children.length, false),
      _wasWrapped = List<bool>.filled(_children.length, false);

  final List<Widget> _children;
  final List<GlobalKey?> _keys;

  /// [WindKeptChildren.pairsMiddle] of this build.
  final bool _pairsMiddle;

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
    String Function(Widget child) shapeOf, {
    required bool pairsMiddle,
  }) {
    // Both builds have to wrap alike for a child in the middle to stay put.
    final List<int?> from = _carriedOn(
      next,
      shapeOf,
      pairsMiddle: pairsMiddle && _pairsMiddle,
    );
    final WindKept kept = WindKept._(List<Widget>.of(next), [
      for (final (int i, Widget child) in next.indexed)
        if (!_isKept(child))
          null
        else
          (from[i] == null ? null : _keys[from[i]!]) ?? GlobalKey(),
    ], pairsMiddle: pairsMiddle);
    for (int i = 0; i < next.length; i++) {
      if (from[i] case final int old) {
        kept._wasWrapped[i] = _isWrapped[old];
      }
    }

    return kept;
  }

  /// For each of [next], the index of the child before that it carries on, or
  /// null for a new one. Each child before is carried on once, so two children
  /// never share a key.
  List<int?> _carriedOn(
    List<Widget> next,
    String Function(Widget child) shapeOf, {
    required bool pairsMiddle,
  }) {
    final List<int?> from = List<int?>.filled(next.length, null);
    final Set<int> taken = {};
    bool claim(int old, int now) {
      if (from[now] != null) return from[now] == old;
      if (!taken.add(old)) return false;
      from[now] = old;

      return true;
    }

    bool sameType(int old, int now) =>
        Widget.canUpdate(_children[old], next[now]);
    final int shorter = next.length < _children.length
        ? next.length
        : _children.length;

    // 1. A keyed child is found by its key: at its own place if it still stands
    // there, which keeps two with one key apart, else wherever it stands.
    for (int i = 0; i < shorter; i++) {
      if (next[i].key != null &&
          next[i].key == _children[i].key &&
          sameType(i, i)) {
        claim(i, i);
      }
    }
    final Map<Key, int> keyed = {
      for (final (int i, Widget child) in _children.indexed)
        if (child.key case final Key key) key: i,
    };
    for (final (int i, Widget child) in next.indexed) {
      final int? old = keyed[child.key];
      if (old != null && sameType(old, i)) claim(old, i);
    }

    // 2. From the two ends, as Flutter matches: first those that agree in type
    // and wrapper classes, then in type alone, which finds a child whose own
    // wrapper classes changed.
    bool agrees(int old, int now) =>
        sameType(old, now) && shapeOf(_children[old]) == shapeOf(next[now]);
    int start = 0;
    int oldEnd = _children.length;
    int newEnd = next.length;
    for (final bool Function(int, int) matches in [agrees, sameType]) {
      while (start < oldEnd &&
          start < newEnd &&
          matches(start, start) &&
          claim(start, start)) {
        start++;
      }
      while (oldEnd > start &&
          newEnd > start &&
          matches(oldEnd - 1, newEnd - 1) &&
          claim(oldEnd - 1, newEnd - 1)) {
        oldEnd--;
        newEnd--;
      }
    }
    if (!pairsMiddle) return from;

    // 3. In such a row, two without a key at one place between the ends, which
    // is how wrappers of one type around every child match them. Pairing them
    // by order instead would find a field further along than any flex would.
    for (int i = start; i < oldEnd && i < newEnd; i++) {
      if (_children[i].key == null && next[i].key == null && sameType(i, i)) {
        claim(i, i);
      }
    }

    return from;
  }
}

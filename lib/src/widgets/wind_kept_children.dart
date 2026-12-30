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
/// key. Without one it passes from the two ends of the list: as a flex of the
/// wrappers alone would match them (by the slots of [WindKept.match]), where the
/// types agree too, then between children that agree in type and wrapper
/// classes, then once at each end where only the wrapper classes differ. What is
/// left is new: a State that reaches another child can show what was typed there.
///
/// One move cannot be made: an element is activated at its new place with the
/// widgets it was last built with, so a child that wrapped itself in `Expanded`
/// or `Flexible` cannot be moved inside another one. It is mounted again. A
/// Wind box does not wrap itself here, since the flex puts its share on
/// (`wFlexShare`); a widget of the app that draws a box with one still does.
@internal
class WindKeptChildren extends StatefulWidget {
  const WindKeptChildren({
    super.key,
    required this.children,
    required this.shapeOf,
    required this.restOf,
    required this.builder,
  });

  /// The children of the flex, in the order it draws them.
  final List<Widget> children;

  /// What decides the wrapper of a child, which tells two of one type apart.
  final String Function(Widget child) shapeOf;

  /// The classes of a child that decide no wrapper.
  final String Function(Widget child) restOf;

  /// Builds the flex out of what [WindKept] holds for each of [children].
  final Widget Function(BuildContext context, WindKept kept) builder;

  @override
  State<WindKeptChildren> createState() => _WindKeptChildrenState();
}

class _WindKeptChildrenState extends State<WindKeptChildren> {
  WindKept? _kept;

  @override
  Widget build(BuildContext context) {
    final WindKept kept = WindKept._(
      List<Widget>.of(widget.children),
      widget.shapeOf,
      widget.restOf,
      before: _kept,
    );
    _kept = kept;

    final Widget flex = widget.builder(context, kept);
    assert(_reportDuplicateKeys(kept));

    return flex;
  }

  /// Reports two siblings with one key where the flex cannot: it sees the keys
  /// below them, unless both went into a wrapper, which carries their key.
  /// Reported and not thrown, so the flex still draws.
  bool _reportDuplicateKeys(WindKept kept) {
    final Map<Key, int> seen = {};
    for (final (int i, Widget child) in widget.children.indexed) {
      final Key? key = child.key;
      if (key == null) continue;
      final int first = seen.putIfAbsent(key, () => i);
      if (first == i || kept._isWrapped[first] && kept._isWrapped[i]) {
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
  WindKept._(
    this._children,
    this._shapeOf,
    this._restOf, {
    required this._before,
  }) : _isWrapped = List<bool>.filled(_children.length, false),
       _wasWrapped = List<bool>.filled(_children.length, false);

  final List<Widget> _children;
  final String Function(Widget child) _shapeOf;
  final String Function(Widget child) _restOf;

  /// The build before, until [match] has read it.
  WindKept? _before;

  late final List<GlobalKey?> _keys;
  late final List<Object> _slots;

  /// Whether each child goes inside a wrapper, in this build and in the one
  /// before.
  final List<bool> _isWrapped;
  final List<bool> _wasWrapped;

  /// Hands the key of each child on from the build before. [slots] holds, for
  /// each child, what a flex of wrappers alone would match it by. Called once,
  /// before a child is taken.
  void match(List<Object> slots) {
    final WindKept? before = _before;
    _before = null;
    _slots = slots;
    final List<int?> from = before == null
        ? List<int?>.filled(_children.length, null)
        : _carriedOn(before);
    _keys = [
      for (final (int i, Widget child) in _children.indexed)
        if (!_isKept(child))
          null
        else
          (from[i] == null ? null : before!._keys[from[i]!]) ?? GlobalKey(),
    ];
    for (int i = 0; i < _children.length; i++) {
      if (from[i] case final int old) {
        _wasWrapped[i] = before!._isWrapped[old];
      }
    }
  }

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

  /// For each child, the index of the child of [before] that it carries on, or
  /// null for a new one. Each child before is carried on once, so two children
  /// never share a key.
  List<int?> _carriedOn(WindKept before) {
    final List<Widget> old = before._children;
    final List<Widget> next = _children;
    final List<int?> from = List<int?>.filled(next.length, null);
    final Set<int> taken = {};
    bool claim(int was, int now) {
      if (from[now] != null) return from[now] == was;
      if (!taken.add(was)) return false;
      from[now] = was;

      return true;
    }

    bool sameType(int was, int now) => Widget.canUpdate(old[was], next[now]);
    final int shorter = math.min(old.length, next.length);

    // 1. A keyed child is found by its key: at its own place if it still stands
    // there, which keeps two with one key apart, else wherever it stands.
    for (int i = 0; i < shorter; i++) {
      if (next[i].key != null && next[i].key == old[i].key && sameType(i, i)) {
        claim(i, i);
      }
    }
    final Map<Key, int> keyed = {
      for (final (int i, Widget child) in old.indexed)
        if (child.key case final Key key) key: i,
    };
    for (final (int i, Widget child) in next.indexed) {
      final int? was = keyed[child.key];
      if (was != null && sameType(was, i)) claim(was, i);
    }

    // 2. As Flutter matches the wrappers themselves, from both ends, where the
    // child inside is of one type too. First, so that a State a flex of wrappers
    // alone would keep is kept.
    bool sameSlot(int was, int now) =>
        before._slots[was] == _slots[now] && old[was].key == next[now].key;
    void pair(int was, int now) {
      if (sameType(was, now)) claim(was, now);
    }

    int top = 0;
    int oldBottom = old.length;
    int newBottom = next.length;
    while (top < oldBottom && top < newBottom && sameSlot(top, top)) {
      pair(top, top);
      top++;
    }
    while (oldBottom > top &&
        newBottom > top &&
        sameSlot(oldBottom - 1, newBottom - 1)) {
      pair(--oldBottom, --newBottom);
    }

    // 3. From the two ends, those left that agree in type and wrapper classes.
    bool agrees(int was, int now) =>
        sameType(was, now) && _shapeOf(old[was]) == _shapeOf(next[now]);
    int start = 0;
    int oldEnd = old.length;
    int newEnd = next.length;
    while (start < oldEnd &&
        start < newEnd &&
        agrees(start, start) &&
        claim(start, start)) {
      start++;
    }
    while (oldEnd > start &&
        newEnd > start &&
        agrees(oldEnd - 1, newEnd - 1) &&
        claim(oldEnd - 1, newEnd - 1)) {
      oldEnd--;
      newEnd--;
    }
    if (start == oldEnd || start == newEnd) return from;

    // 4. A child whose own wrapper classes changed, next to one that agreed:
    // one that differs in another class too is taken for another child.
    void rewrapped(int was, int now) {
      if (_restOf(old[was]) == _restOf(next[now])) pair(was, now);
    }

    rewrapped(start, start);
    rewrapped(oldEnd - 1, newEnd - 1);

    return from;
  }
}

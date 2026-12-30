import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../utils/wind_perf_counters.dart';
import 'w_div.dart';
import 'w_text.dart';
import 'wind_flex_child.dart';

/// The cylinder's diameter relative to the viewport height: the curve iOS
/// pickers draw (`CupertinoPicker`'s default).
const double _kDiameterRatio = 1.07;

/// How long a programmatic move (a tap, a mouse wheel notch, an external
/// [WWheelPicker.value], the step off a disabled item) takes.
const Duration _kMoveDuration = Duration(milliseconds: 200);

const Curve _kMoveCurve = Curves.easeInOut;

const String _kDefaultItemClassName =
    'text-lg text-gray-500 dark:text-gray-400';

const String _kDefaultSelectedItemClassName =
    'text-lg font-semibold text-gray-900 dark:text-white';

const String _kDefaultDisabledItemClassName =
    'text-lg text-gray-300 dark:text-gray-600';

const String _kDefaultSelectionClassName =
    'bg-gray-100 dark:bg-gray-800 rounded-lg';

/// **A Utility-First Wheel Picker**
///
/// `WWheelPicker` is one rotating column in the iOS style: the items sit on a
/// 3D cylinder, the wheel snaps to whole items, and the centred row is the
/// selection. It behaves the same on iOS, Android and the web, because it is
/// built from `ListWheelScrollView` rather than a platform picker; a mouse can
/// drag it and a mouse wheel notch of at least [itemExtent] moves exactly one
/// item, while smaller scroll deltas add up.
///
/// This is a controlled widget: [value] is the selection and [onChanged]
/// reports the item the wheel settles on, once per settle and only when it
/// differs from [value]. Put several side by side in a `Row` (wrapped in
/// `Expanded`) for a multi-column picker such as a date.
///
/// Rows off the centre are not faded by opacity: [itemClassName] mutes them,
/// so every colour on the wheel comes from a className and its `dark:` peer.
///
/// ```dart
/// WWheelPicker<int>(
///   items: List<int>.generate(31, (int i) => i + 1),
///   value: day,
///   onChanged: (int next) => setState(() => day = next),
///   isEnabled: (int d) => d <= daysInMonth,
///   semanticLabel: 'Day',
/// )
/// ```
class WWheelPicker<T> extends StatefulWidget {
  /// Every value the wheel offers, in wheel order. Must not be empty.
  final List<T> items;

  /// The selected item.
  ///
  /// Null, or a value missing from [items], selects the first enabled item
  /// (index 0 when none is enabled). Changing it from outside moves the wheel
  /// without calling [onChanged], except that a value arriving mid-drag waits
  /// for the drag's settle, and a disabled value is stepped to the nearest
  /// enabled item, which is reported.
  final T? value;

  /// Called with the item the wheel settles on, not on every scroll frame.
  ///
  /// Fires only for an enabled item that differs from [value]. When [items]
  /// shrinks below the selection and [value] is gone, the wheel clamps to the
  /// new last item and reports it here.
  final ValueChanged<T> onChanged;

  /// The text shown for an item and published to screen readers. Defaults to
  /// `item.toString()`.
  final String Function(T item)? labelBuilder;

  /// Whether an item can be selected. Defaults to every item.
  ///
  /// A disabled item renders with [disabledItemClassName] and carries no
  /// semantics value; a wheel that settles on one animates to the nearest
  /// enabled item and reports that (the 31 February case of a date wheel).
  /// The same happens when a new `isEnabled` rejects the item it rests on.
  final bool Function(T item)? isEnabled;

  /// The height of one row in logical pixels.
  final double itemExtent;

  /// How many rows tall the wheel is: its height is [itemExtent] times this.
  final int visibleItemCount;

  /// Whether the wheel wraps from the last item back to the first.
  final bool looping;

  /// Utility classes for the container (background, rounding, padding). The
  /// wheel's own height comes from [itemExtent] and [visibleItemCount], so a
  /// padding here adds to it.
  final String? className;

  /// Utility classes for the text of an enabled row that is not centred.
  ///
  /// Defaults to `'text-lg text-gray-500 dark:text-gray-400'`.
  final String? itemClassName;

  /// Utility classes for the text of the centred row. Replaces
  /// [itemClassName] on that row rather than adding to it.
  ///
  /// Defaults to `'text-lg font-semibold text-gray-900 dark:text-white'`.
  final String? selectedItemClassName;

  /// Utility classes for the text of a row [isEnabled] rejects, centred or
  /// not.
  ///
  /// Defaults to `'text-lg text-gray-300 dark:text-gray-600'`.
  final String? disabledItemClassName;

  /// Utility classes for the band painted behind the centred row. The band
  /// ignores pointers, so drags and taps reach the wheel through it.
  ///
  /// Defaults to `'bg-gray-100 dark:bg-gray-800 rounded-lg'`.
  final String? selectionClassName;

  /// The column's name for screen readers, such as `'Day'`. The column is one
  /// adjustable node whose value is the centred item's label.
  final String? semanticLabel;

  /// Whether a selection click plays each time the centred item changes
  /// under the user's hand. A move caused by a new [value] or [items] is
  /// silent.
  final bool haptics;

  /// Creates a wheel over [items] centred on [value].
  const WWheelPicker({
    super.key,
    required this.items,
    required this.value,
    required this.onChanged,
    this.labelBuilder,
    this.isEnabled,
    this.itemExtent = 44,
    this.visibleItemCount = 5,
    this.looping = false,
    this.className,
    this.itemClassName,
    this.selectedItemClassName,
    this.disabledItemClassName,
    this.selectionClassName,
    this.semanticLabel,
    this.haptics = true,
  });

  @override
  State<WWheelPicker<T>> createState() => _WWheelPickerState<T>();
}

class _WWheelPickerState<T> extends State<WWheelPicker<T>> {
  late final FixedExtentScrollController _controller;

  /// The controller's item under the centre line. Unbounded while [looping],
  /// so it maps to an [WWheelPicker.items] index through [_indexOf].
  late int _centredRaw;

  /// Where the mouse wheel notches sent so far are heading, so a quick second
  /// notch moves one item past the first instead of from the current frame.
  int? _signalTarget;

  /// Scroll deltas not yet turned into a step, so a trackpad or a smooth
  /// scrolling mouse (many small events per gesture) moves one item per
  /// [WWheelPicker.itemExtent] of travel instead of one per event.
  double _signalDelta = 0;

  /// The index a follow of a new [WWheelPicker.value] is heading to. Settling
  /// there is the parent's choice, not a pick, even when the value was null or
  /// unlisted and the wheel fell back to the first enabled item. A user move
  /// clears it.
  int? _followIndex;

  /// Whether the next step off a disabled item answers the parent (a new
  /// `isEnabled`, or a disabled value at mount) and so plays no haptics.
  bool _silentCorrection = false;

  /// Whether the wheel is following a new value or items list, which plays no
  /// haptics.
  bool _syncing = false;

  /// Counts the follow animations started, so only the latest one clears
  /// [_syncing] when it ends; an earlier one ends as the next replaces it.
  int _followGeneration = 0;

  /// Whether a finger or mouse is dragging the wheel, or its fling is still
  /// running. A new value waits for the drag's own settle instead of
  /// cancelling it.
  bool _userScrolling = false;

  bool _settleScheduled = false;

  @override
  void initState() {
    super.initState();
    assert(widget.items.isNotEmpty, 'WWheelPicker needs at least one item.');
    _centredRaw = _targetIndex();
    _controller = FixedExtentScrollController(initialItem: _centredRaw)
      ..addListener(_handleScroll);
    _correctDisabledCentre();
  }

  @override
  void didUpdateWidget(covariant WWheelPicker<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    assert(widget.items.isNotEmpty, 'WWheelPicker needs at least one item.');
    final bool itemsChanged = !listEquals(oldWidget.items, widget.items);

    // Moving the wheel starts a scroll activity, which dispatches
    // notifications an ancestor may answer with setState: never during build.
    if (itemsChanged) {
      final int previous = widget.looping
          ? _centredRaw % oldWidget.items.length
          : math.min(_centredRaw, oldWidget.items.length - 1);
      SchedulerBinding.instance.addPostFrameCallback(
        (_) => _clampToItems(previous),
      );
    } else if (oldWidget.value != widget.value ||
        oldWidget.itemExtent != widget.itemExtent) {
      final bool valueChanged = oldWidget.value != widget.value;
      final bool extentChanged = oldWidget.itemExtent != widget.itemExtent;
      final int raw = _centredRaw;
      SchedulerBinding.instance.addPostFrameCallback((_) {
        // The position keeps its pixels, which now name another item: put the
        // wheel back on its item first, then follow the value from there. The
        // realign's jump cancels a running follow, so that follow restarts.
        if (extentChanged) {
          _realign(raw);
        }
        if (valueChanged || _followIndex != null) {
          _followValue();
        }
      });
    }

    // A new isEnabled can reject the item the wheel rests on. Closures compare
    // unequal on every build, so the centred item is checked, not the callback.
    _correctDisabledCentre();
  }

  /// Schedules a silent step off the centred item when the parent's props put
  /// the wheel on a disabled one.
  void _correctDisabledCentre() {
    if (_isEnabled(widget.items[_indexOf(_centredRaw)])) {
      return;
    }
    _silentCorrection = true;
    _scheduleSettle();
  }

  @override
  void dispose() {
    _controller
      ..removeListener(_handleScroll)
      ..dispose();
    super.dispose();
  }

  bool _isEnabled(T item) => widget.isEnabled?.call(item) ?? true;

  String _labelOf(T item) => widget.labelBuilder?.call(item) ?? item.toString();

  /// Maps a controller item to an [WWheelPicker.items] index. Clamps too,
  /// because the controller keeps its old item for a frame after the list
  /// shrinks.
  int _indexOf(int raw) {
    final int count = widget.items.length;
    return widget.looping ? raw % count : raw.clamp(0, count - 1);
  }

  /// The controller item for [index] nearest the current one, so a looping
  /// wheel takes the short way round.
  int _rawFor(int index) {
    if (!widget.looping) {
      return index;
    }
    final int count = widget.items.length;
    int delta = (index - _centredRaw % count) % count;
    if (delta > count ~/ 2) {
      delta -= count;
    }
    return _centredRaw + delta;
  }

  /// The index of [WWheelPicker.value], or -1 when it is null or not listed.
  int _valueIndex() {
    final T? value = widget.value;
    return value == null ? -1 : widget.items.indexOf(value);
  }

  /// The index the wheel rests on for the current value: the value itself,
  /// else the first enabled item.
  int _targetIndex() {
    final int index = _valueIndex();
    if (index >= 0) {
      return index;
    }
    final int firstEnabled = widget.items.indexWhere(_isEnabled);
    return firstEnabled >= 0 ? firstEnabled : 0;
  }

  /// The [WWheelPicker.items] index at [position], or null past either end of
  /// a wheel that does not loop.
  int? _wrap(int position) {
    final int count = widget.items.length;
    if (!widget.looping && (position < 0 || position >= count)) {
      return null;
    }
    return position % count;
  }

  /// The first enabled index walking from [index] in [step] direction.
  int? _enabledNeighbour(int index, int step) {
    for (int distance = 1; distance < widget.items.length; distance++) {
      final int? candidate = _wrap(index + step * distance);
      if (candidate == null) {
        return null;
      }
      if (_isEnabled(widget.items[candidate])) {
        return candidate;
      }
    }
    return null;
  }

  /// The enabled index closest to [index]; the earlier one wins a tie, so an
  /// invalid day falls back to the month's last valid day.
  int? _nearestEnabled(int index) {
    for (int distance = 1; distance < widget.items.length; distance++) {
      for (final int position in [index - distance, index + distance]) {
        final int? candidate = _wrap(position);
        if (candidate != null && _isEnabled(widget.items[candidate])) {
          return candidate;
        }
      }
    }
    return null;
  }

  void _moveTo(int raw) {
    _controller.animateToItem(
      raw,
      duration: _kMoveDuration,
      curve: _kMoveCurve,
    );
  }

  /// Animates without haptics, for a move the parent caused. Only the latest
  /// such animation clears [_syncing]; an earlier one ends as it is replaced.
  void _moveSilentlyTo(int raw) {
    final int generation = ++_followGeneration;
    _syncing = true;
    _controller
        .animateToItem(raw, duration: _kMoveDuration, curve: _kMoveCurve)
        .whenComplete(() {
          if (generation == _followGeneration) {
            _syncing = false;
          }
        });
  }

  /// Forgets the queued mouse wheel run, which another move has replaced.
  void _resetSignal() {
    _signalTarget = null;
    _signalDelta = 0;
  }

  /// A drag, tap, notch or screen reader action takes the wheel over from
  /// any parent-driven move: its settle is a pick.
  void _takeOver({bool keepSignal = false}) {
    _followIndex = null;
    _silentCorrection = false;
    if (!keepSignal) {
      _resetSignal();
    }
  }

  void _jumpByAction(int index) {
    _takeOver();
    _controller.jumpToItem(_rawFor(index));
  }

  void _handleScroll() {
    final int raw = _controller.selectedItem;
    if (raw == _centredRaw) {
      return;
    }
    setState(() => _centredRaw = raw);
    if (widget.haptics && !_syncing) {
      HapticFeedback.selectionClick();
    }
  }

  bool _handleScrollNotification(ScrollNotification notification) {
    if (notification.depth != 0) {
      return false;
    }
    if (notification is ScrollStartNotification) {
      _userScrolling = notification.dragDetails != null;
      if (_userScrolling) {
        _takeOver();
      }
    } else if (notification is ScrollEndNotification) {
      _userScrolling = false;
      _scheduleSettle();
    }
    return false;
  }

  /// Settles after the frame: the end notification can arrive mid-layout,
  /// where neither a new scroll activity nor the parent's setState may run.
  void _scheduleSettle() {
    if (_settleScheduled) {
      return;
    }
    _settleScheduled = true;
    SchedulerBinding.instance
      ..addPostFrameCallback((_) => _settle())
      ..ensureVisualUpdate();
  }

  void _settle() {
    _settleScheduled = false;
    // 1. Another move began since the end notification; its own end settles.
    if (!mounted ||
        !_controller.hasClients ||
        _controller.position.isScrollingNotifier.value) {
      return;
    }
    _signalTarget = null;
    final int index = _indexOf(_controller.selectedItem);
    final T item = widget.items[index];
    final bool followed = index == _followIndex;
    _followIndex = null;

    // 2. A disabled item is never a resting place: step to the nearest
    //    enabled one, whose own settle reports it. Silent when the parent put
    //    the wheel there.
    if (!_isEnabled(item)) {
      final bool silent = followed || _silentCorrection;
      _silentCorrection = false;
      final int? nearest = _nearestEnabled(index);
      if (nearest == null) {
        return;
      }
      _resetSignal();
      silent ? _moveSilentlyTo(_rawFor(nearest)) : _moveTo(_rawFor(nearest));
      return;
    }
    _silentCorrection = false;

    // 3. Report an enabled item that differs from the value, unless the
    //    parent's own follow put it there (a null or unlisted value's
    //    fallback). A refused pick is reported again on its next settle.
    if (followed || item == widget.value) {
      return;
    }
    widget.onChanged(item);
  }

  /// Moves to the new value without reporting it back. Skipped while the user
  /// drags or flings: that settle compares against the latest value instead.
  void _followValue() {
    if (!mounted || !_controller.hasClients || _userScrolling) {
      return;
    }
    final int index = _targetIndex();
    // The rounded centre can equal the target while an earlier move is still
    // running past it; that move is replaced rather than left to finish. A
    // value that only acknowledges the resting item keeps the scroll run.
    if (index == _indexOf(_centredRaw) &&
        !_controller.position.isScrollingNotifier.value) {
      return;
    }
    _resetSignal();
    _followIndex = index;
    _moveSilentlyTo(_rawFor(index));
  }

  /// Moves back onto the centred item after [WWheelPicker.itemExtent]
  /// changed, silently.
  void _realign(int raw) {
    if (!mounted || !_controller.hasClients) {
      return;
    }
    _syncing = true;
    _controller.jumpToItem(raw);
    _syncing = false;
  }

  /// Puts the wheel back on a real item after [WWheelPicker.items] changed:
  /// the scroll position keeps its old pixels when the extent shrinks, so a
  /// selection past the new end has to be moved explicitly.
  void _clampToItems(int previous) {
    if (!mounted || !_controller.hasClients) {
      return;
    }
    final int valueIndex = _valueIndex();
    final int target = valueIndex >= 0
        ? valueIndex
        : math.min(previous, widget.items.length - 1);
    _followIndex = null;
    _resetSignal();
    _syncing = true;
    _controller.jumpToItem(target);
    _syncing = false;
    _scheduleSettle();
  }

  void _handlePointerSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent || event.scrollDelta.dy == 0) {
      return;
    }
    final double delta = event.scrollDelta.dy;
    final int from = _signalTarget ?? _centredRaw;
    int target = from + (delta > 0 ? 1 : -1);
    if (!widget.looping) {
      target = target.clamp(0, widget.items.length - 1);
    }
    // At either end the event is left to an enclosing scrollable.
    if (target == from) {
      _signalDelta = 0;
      return;
    }
    // Claimed even below one step, ahead of the wheel's Scrollable, which
    // would otherwise move by the raw pixel delta (several items per notch).
    GestureBinding.instance.pointerSignalResolver.register(event, (_) {
      // A reversal starts a fresh count; a whole notch (100 px on the web)
      // passes the threshold in one event and still moves one item.
      if (_signalDelta != 0 && _signalDelta.sign != delta.sign) {
        _signalDelta = 0;
      }
      _signalDelta += delta;
      if (_signalDelta.abs() < widget.itemExtent) {
        return;
      }
      // Small deltas keep their remainder toward the next step; a notch of a
      // whole item or more leaves nothing over.
      _signalDelta = delta.abs() >= widget.itemExtent
          ? 0
          : _signalDelta - widget.itemExtent * delta.sign;
      _takeOver(keepSignal: true);
      _signalTarget = target;
      _moveTo(target);
    });
  }

  Widget _buildItem(BuildContext context, int raw) {
    final int index = _indexOf(raw);
    final T item = widget.items[index];
    final bool centred = widget.looping
        ? raw == _centredRaw
        : index == _indexOf(_centredRaw);

    final String className;
    if (!_isEnabled(item)) {
      className =
          widget.disabledItemClassName ?? _kDefaultDisabledItemClassName;
    } else if (centred) {
      className =
          widget.selectedItemClassName ?? _kDefaultSelectedItemClassName;
    } else {
      className = widget.itemClassName ?? _kDefaultItemClassName;
    }

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      excludeFromSemantics: true,
      onTap: () {
        _takeOver();
        _moveTo(raw);
      },
      child: Center(child: WText(_labelOf(item), className: className)),
    );
  }

  Widget _buildWheel(BuildContext context) {
    return NotificationListener<ScrollNotification>(
      onNotification: _handleScrollNotification,
      child: ListWheelScrollView.useDelegate(
        controller: _controller,
        itemExtent: widget.itemExtent,
        diameterRatio: _kDiameterRatio,
        // Bouncing on every platform, so the ends feel the same everywhere.
        physics: const FixedExtentScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        // The default drag devices leave out the mouse.
        scrollBehavior: ScrollConfiguration.of(context).copyWith(
          dragDevices: PointerDeviceKind.values.toSet(),
          scrollbars: false,
          overscroll: false,
        ),
        dragStartBehavior: DragStartBehavior.down,
        // A fresh closure each build: the centred row's classes depend on
        // state the builder reads, and an equal tear-off would skip rebuilds.
        childDelegate: ListWheelChildBuilderDelegate(
          builder: (BuildContext context, int raw) => _buildItem(context, raw),
          childCount: widget.looping ? null : widget.items.length,
        ),
      ),
    );
  }

  Widget _buildSelectionBand() {
    return IgnorePointer(
      child: Center(
        child: SizedBox(
          height: widget.itemExtent,
          width: double.infinity,
          child: WDiv(
            className: widget.selectionClassName ?? _kDefaultSelectionClassName,
          ),
        ),
      ),
    );
  }

  /// One adjustable node for the column, in the shape of `CupertinoPicker`'s:
  /// the rows publish nothing, the node's value is the centred label and
  /// increase or decrease steps to the neighbouring enabled item.
  Widget _buildSemantics(Widget child) {
    final int index = _indexOf(_centredRaw);
    final T item = widget.items[index];
    final bool enabled = _isEnabled(item);
    final int? next = enabled ? _enabledNeighbour(index, 1) : null;
    final int? previous = enabled ? _enabledNeighbour(index, -1) : null;

    return Semantics(
      container: true,
      label: widget.semanticLabel,
      value: enabled ? _labelOf(item) : null,
      increasedValue: next != null ? _labelOf(widget.items[next]) : null,
      decreasedValue: previous != null
          ? _labelOf(widget.items[previous])
          : null,
      onIncrease: next != null ? () => _jumpByAction(next) : null,
      onDecrease: previous != null ? () => _jumpByAction(previous) : null,
      child: ExcludeSemantics(child: child),
    );
  }

  @override
  Widget build(BuildContext context) {
    WindPerfCounters.recordWidgetBuild('WWheelPicker');

    return WindFlexTakenScope.passOn(
      widget,
      WDiv(
        className: widget.className,
        child: SizedBox(
          height: widget.itemExtent * widget.visibleItemCount,
          child: _buildSemantics(
            Stack(
              children: [
                Positioned.fill(child: _buildSelectionBand()),
                Positioned.fill(child: _buildWheel(context)),
                // Above the wheel and translucent, so it sees a mouse wheel
                // notch before the wheel's Scrollable can claim it.
                Positioned.fill(
                  child: Listener(
                    behavior: HitTestBehavior.translucent,
                    onPointerSignal: _handlePointerSignal,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

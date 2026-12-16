# WWheelPicker

A utility-first wheel picker: one iOS-style rotating column that snaps to an item, styled entirely through className and identical on iOS, Android and the web.

- [Basic Usage](#basic-usage)
- [Constructor](#constructor)
- [Props](#props)
- [Event Handling](#event-handling)
- [Disabled Items](#disabled-items)
- [Changing Items](#changing-items)
- [Multiple Columns](#multiple-columns)
- [Pointer Input](#pointer-input)
- [Accessibility](#accessibility)
- [Styling Examples](#styling-examples)
- [Related Documentation](#related-documentation)

<x-preview path="widgets/w_wheel_picker_basic" size="md" source="example/lib/pages/widgets/w_wheel_picker_basic.dart"></x-preview>

```dart
WWheelPicker<String>(
  items: const ['Apple', 'Banana', 'Cherry', 'Grape', 'Mango'],
  value: _fruit,
  onChanged: (fruit) => setState(() => _fruit = fruit),
  semanticLabel: 'Fruit',
)
```

<a name="basic-usage"></a>
## Basic Usage

`WWheelPicker` lays its items on a 3D cylinder, snaps to whole items and treats the centred row as the selection. It is built on Flutter's `ListWheelScrollView`, not on a platform picker, so it looks and behaves the same on every platform.

```dart
int _hour = 9;

WWheelPicker<int>(
  items: List<int>.generate(24, (i) => i),
  value: _hour,
  labelBuilder: (hour) => hour.toString().padLeft(2, '0'),
  onChanged: (hour) => setState(() => _hour = hour),
)
```

The wheel is `itemExtent * visibleItemCount` tall (220 by default) and takes the width it is given. When no classNames are provided, these defaults apply:

```dart
// itemClassName (rows off the centre)
'text-lg text-gray-500 dark:text-gray-400'
// selectedItemClassName (the centred row)
'text-lg font-semibold text-gray-900 dark:text-white'
// disabledItemClassName
'text-lg text-gray-300 dark:text-gray-600'
// selectionClassName (the band behind the centred row)
'bg-gray-100 dark:bg-gray-800 rounded-lg'
```

Rows off the centre are not faded by opacity: `itemClassName` mutes them, so every colour on the wheel comes from a className and its `dark:` peer.

<a name="constructor"></a>
## Constructor

```dart
const WWheelPicker({
  Key? key,
  required List<T> items,
  required T? value,
  required ValueChanged<T> onChanged,
  String Function(T item)? labelBuilder,
  bool Function(T item)? isEnabled,
  double itemExtent = 44,
  int visibleItemCount = 5,
  bool looping = false,
  String? className,
  String? itemClassName,
  String? selectedItemClassName,
  String? disabledItemClassName,
  String? selectionClassName,
  String? semanticLabel,
  bool haptics = true,
})
```

<a name="props"></a>
## Props

| Prop | Type | Default | Description |
|:-----|:-----|:--------|:------------|
| `items` | `List<T>` | **Required** | Every value, in wheel order; must not be empty |
| `value` | `T?` | **Required** | The selected item; `null` or a value missing from `items` selects the first enabled item (index 0 when no item is enabled) |
| `onChanged` | `ValueChanged<T>` | **Required** | Called once when the wheel settles on an enabled item that differs from `value` |
| `labelBuilder` | `String Function(T)?` | `null` | Text for an item; defaults to `item.toString()` |
| `isEnabled` | `bool Function(T)?` | `null` | Whether an item can be selected; defaults to every item |
| `itemExtent` | `double` | `44` | Height of one row in logical pixels |
| `visibleItemCount` | `int` | `5` | Rows tall; the wheel's height is `itemExtent * visibleItemCount` |
| `looping` | `bool` | `false` | Wraps from the last item back to the first |
| `className` | `String?` | `null` | Container classes (background, rounding, padding); padding adds to the height |
| `itemClassName` | `String?` | `null` | Text classes for an enabled row off the centre |
| `selectedItemClassName` | `String?` | `null` | Text classes for the centred row; replaces `itemClassName` on that row |
| `disabledItemClassName` | `String?` | `null` | Text classes for a row `isEnabled` rejects, centred or not |
| `selectionClassName` | `String?` | `null` | Classes for the band behind the centred row; it ignores pointers |
| `semanticLabel` | `String?` | `null` | The column's name for screen readers, such as `'Day'` |
| `haptics` | `bool` | `true` | Plays a selection click each time the centred item changes under the user's hand |

<a name="event-handling"></a>
## Event Handling

`onChanged` reports the item the wheel comes to rest on, not every item it passes: a fling across ten items calls it once. It fires only for an enabled item that differs from `value`, so feed each report back through `value`. A parent that refuses a pick (keeps the old `value`) hears the same pick again the next time the wheel settles on it:

```dart
WWheelPicker<int>(
  items: _years,
  value: _year,
  onChanged: (year) => setState(() => _year = year),
)
```

Setting `value` from outside (a reset button, a value loaded from storage) animates the wheel to it without calling `onChanged`, also when the new value is `null` or unlisted and the wheel falls back to the first enabled item. Two exceptions: a `value` that arrives during a drag or fling waits for the gesture (see [Pointer Input](#pointer-input)), and a `value` that `isEnabled` rejects is followed and then stepped to the nearest enabled item, which is reported.

<a name="disabled-items"></a>
## Disabled Items

`isEnabled` greys an item with `disabledItemClassName`. The user can scroll past it, but a wheel that settles on a disabled item animates to the nearest enabled one (the earlier one wins a tie) and reports that. This is how a day column handles a short month: keep all 31 days and disable the ones past the end. A new `isEnabled` that rejects the item the wheel rests on, or an initial `value` that is disabled, moves it the same way without haptics, so changing the month is enough.

```dart
int get _daysInMonth => DateTime(_year, _month + 1, 0).day;

WWheelPicker<int>(
  items: List<int>.generate(31, (i) => i + 1),
  value: _day,
  isEnabled: (day) => day <= _daysInMonth,
  onChanged: (day) => setState(() => _day = day),
)
```

<a name="changing-items"></a>
## Changing Items

`items` may change between builds. If `value` is still listed the wheel moves to it, wherever it now sits, without a report; if `value` is gone and the selection falls past the new end (31 days shrinking to 28 with day 31 selected), the wheel jumps to the new last item and reports it through `onChanged`.

<a name="multiple-columns"></a>
## Multiple Columns

The widget is one column. Put several side by side in a row for a composite picker, each in an `Expanded`:

```dart
WDiv(
  className: 'flex flex-row',
  children: [
    Expanded(child: WWheelPicker<int>(items: _days, value: _day, onChanged: _setDay, semanticLabel: 'Day')),
    Expanded(flex: 2, child: WWheelPicker<int>(items: _months, value: _month, onChanged: _setMonth, semanticLabel: 'Month')),
    Expanded(child: WWheelPicker<int>(items: _years, value: _year, onChanged: _setYear, semanticLabel: 'Year')),
  ],
)
```

<a name="pointer-input"></a>
## Pointer Input

- Touch and mouse both drag the wheel; the default scroll behaviour leaves the mouse out, so the widget opts it in.
- A tap on a visible row animates the wheel to it.
- Scroll events step one item each time their accumulated delta reaches `itemExtent`. A mouse wheel notch at least `itemExtent` tall (about 100 px on the web against the default 44) moves exactly one item; a smaller notch, or a trackpad or smooth-scrolling mouse sending many small deltas, adds up across events and keeps the remainder. At either end of a wheel that does not loop the scroll is left to an enclosing scroll view.
- A drag or fling in progress is never cancelled by a new `value`; when it settles, the wheel reports its item if that differs from the latest `value`.

<a name="accessibility"></a>
## Accessibility

Each column is one adjustable semantics node, like the native iOS picker: its label is `semanticLabel`, its value is the centred item's label, and increase or decrease steps to the neighbouring enabled item. The rows publish no semantics of their own, and a disabled centred item publishes no value.

<a name="styling-examples"></a>
## Styling Examples

```dart
WWheelPicker<int>(
  items: _hours,
  value: _hour,
  looping: true,
  itemExtent: 40,
  onChanged: (hour) => setState(() => _hour = hour),
  className: 'bg-sky-50 dark:bg-sky-900 rounded-xl px-2',
  itemClassName: 'text-base text-sky-400 dark:text-sky-500',
  selectedItemClassName: 'text-xl font-bold text-sky-700 dark:text-sky-200',
  selectionClassName: 'bg-sky-100 dark:bg-sky-800 rounded-lg',
)
```

<a name="related-documentation"></a>
## Related Documentation

- [WDatePicker](./w-date-picker.md) - Calendar popover for picking a date
- [WSelect](./w-select.md) - Dropdown selection component
- [WText](./w-text.md) - The text widget each row renders

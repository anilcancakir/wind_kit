# WCodeInput

A one-time code drawn as one box per digit, over a single real text field, styled entirely through className.

- [Basic Usage](#basic-usage)
- [Constructor](#constructor)
- [Props](#props)
- [States](#states)
- [Typing and Pasting](#typing-and-pasting)
- [Autofill and Accessibility](#autofill-and-accessibility)
- [Styling Examples](#styling-examples)
- [Related Documentation](#related-documentation)

<x-preview path="widgets/w_code_input_basic" size="md" source="example/lib/pages/widgets/w_code_input_basic.dart"></x-preview>

```dart
WCodeInput(
  semanticLabel: 'Verification code',
  onCompleted: (code) => verify(code),
)
```

<a name="basic-usage"></a>
## Basic Usage

`WCodeInput` lays one [WInput](./w-input.md) over a row of boxes. The field takes the keyboard, the paste, the platform's one-time-code autofill and the screen reader; the boxes only draw what its controller holds. It takes digits only (`0` to `9`), at most `length` of them.

Drive it with `value` and `onChanged`, or with a `controller`, never both:

```dart
final code = TextEditingController();
final focus = FocusNode();
bool _sending = false;
bool _refused = false;

WCodeInput(
  controller: code,
  focusNode: focus,
  semanticLabel: 'Verification code',
  invalid: _refused,
  disabled: _sending,
  onChanged: (_) => setState(() => _refused = false),
  onCompleted: (value) async {
    setState(() => _sending = true);
    final accepted = await verify(value);
    if (!mounted) return;
    setState(() {
      _sending = false;
      _refused = !accepted;
    });
    if (accepted) return;
    code.clear();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) focus.requestFocus();
    });
  },
)
```

The field is disabled while the code is checked, so a refusal cannot clear a newer code. Disabling drops the focus and closes the keyboard: request it again after a refusal, once the frame has enabled the field.

You own a `controller` or `focusNode` you pass in; the widget never disposes it.

When no classNames are provided, these defaults apply:

```dart
// className (the row)
'flex flex-row w-full gap-2'
// boxClassName
'flex-1 h-[60px] rounded-md border border-gray-300 dark:border-gray-600 '
'focus:border-blue-500 dark:focus:border-blue-400 '
'error:border-red-500 dark:error:border-red-400 disabled:opacity-50'
// digitClassName
'font-mono text-[28px] font-medium text-gray-900 dark:text-white'
// caretClassName
'w-[1px] h-7 bg-gray-900 dark:bg-white'
```

<a name="constructor"></a>
## Constructor

```dart
const WCodeInput({
  Key? key,
  String? value,
  ValueChanged<String>? onChanged,
  ValueChanged<String>? onCompleted,
  TextEditingController? controller,
  FocusNode? focusNode,
  bool autofocus = false,
  int length = 6,
  String? semanticLabel,
  bool invalid = false,
  bool disabled = false,
  String? className,
  String? boxClassName,
  String? digitClassName,
  String? caretClassName,
})
```

<a name="props"></a>
## Props

| Prop | Type | Default | Description |
|:-----|:-----|:--------|:------------|
| `value` | `String?` | `null` | The code, when no `controller` is given |
| `onChanged` | `ValueChanged<String>?` | `null` | Called after each edit the user makes |
| `onCompleted` | `ValueChanged<String>?` | `null` | Called when an edit by the user fills the last box, typed or pasted; see [Typing and Pasting](#typing-and-pasting) |
| `controller` | `TextEditingController?` | `null` | A controller you own; excludes `value` |
| `focusNode` | `FocusNode?` | `null` | A focus node you own |
| `autofocus` | `bool` | `false` | Takes focus on mount |
| `length` | `int` | `6` | The number of boxes and the most digits the field takes |
| `semanticLabel` | `String?` | `null` | The field's name for screen readers |
| `invalid` | `bool` | `false` | Turns `error:` on for every box |
| `disabled` | `bool` | `false` | Turns `disabled:` on and blocks focus and typing |
| `className` | `String?` | see above | Classes for the row of boxes |
| `boxClassName` | `String?` | see above | Classes for each box, with `focus:`, `error:` and `disabled:` |
| `digitClassName` | `String?` | see above | Classes for the digit in a box; a digit too large for its box is scaled down |
| `caretClassName` | `String?` | see above | Classes for the caret in the box that takes the next digit |

<a name="states"></a>
## States

The same three prefixes work on `boxClassName`, `digitClassName` and `caretClassName`:

- `focus:` is on for one box while the field has focus: the one that takes the next digit, or the last one when every box is full. While the whole code is selected it is the first, where the next digit lands.
- `error:` is on for every box while `invalid` is `true`.
- `disabled:` is on for every box while `disabled` is `true`.

The state is the field's, so no box takes focus or becomes a Tab stop. The caret is drawn only in an empty box and does not blink unless a class such as `animate-pulse` asks for it.

Give the boxes a height (`h-[60px]`): an empty box has no content, so without one it collapses.

<a name="typing-and-pasting"></a>
## Typing and Pasting

Anything but `0` to `9` is dropped, so typing or pasting `48 29-1755` leaves `482917`. Non-ASCII digits are dropped too.

The insertion point is always after the last digit: a tap, an arrow key or a long press never puts it between two digits, and Backspace removes the last one. The one selection kept is that of the whole code (`Select all` in the menu, `Ctrl+A`, an Android long press on the digits): the next digit or paste replaces it and Backspace clears it.

A long press opens the field's menu. Inserting at least `length` digits at once, by a paste or the platform's autofill, replaces the code with the first `length` of them. Fewer are added after the digits already there. A full field takes no further single digit, so clear it after a refusal.

Pasting the code already there changes nothing and calls neither `onChanged` nor `onCompleted`. To try the same code again, clear the field first or offer a button.

As in any text field, a double tap on a phone and gaining focus on the web or a desktop select the whole code too.

A code set from outside (`code.clear()`, a new `value`, a shorter `length`) redraws the boxes and calls neither `onChanged` nor `onCompleted`. The boxes draw its digits only, the first `length` of them. The field, and so a screen reader, keeps the value as given, so pass digits only. Deleting from a code longer than `length` completes nothing.

<a name="autofill-and-accessibility"></a>
## Autofill and Accessibility

The field carries `AutofillHints.oneTimeCode` and asks for a digits keyboard, so iOS and Android can offer a code from a message.

A screen reader meets one text field, named by `semanticLabel`, whose value is the code. The boxes publish nothing.

The boxes read left to right in every locale, a right-to-left one included. `className` sizes the row; a `flex-1` on it takes a share of a surrounding row, and `flex-1` on `boxClassName` shares the row between the boxes.

<a name="styling-examples"></a>
## Styling Examples

```dart
WCodeInput(
  length: 4,
  className: 'flex flex-row w-full gap-3',
  boxClassName: '''
    flex-1 h-16 rounded-xl bg-gray-100 dark:bg-gray-800
    focus:ring-2 focus:ring-emerald-500 dark:focus:ring-emerald-400
    error:bg-red-50 dark:error:bg-red-900
  ''',
  digitClassName:
      'text-3xl font-bold text-gray-900 dark:text-white error:text-red-600 dark:error:text-red-300',
  caretClassName: 'w-[2px] h-8 bg-emerald-600 dark:bg-emerald-400 animate-pulse',
)
```

<a name="related-documentation"></a>
## Related Documentation

- [WInput](./w-input.md) - The text field under the boxes
- [WDiv](./w-div.md) - The row and the boxes are `WDiv`s
- [WText](./w-text.md) - The text widget each digit renders

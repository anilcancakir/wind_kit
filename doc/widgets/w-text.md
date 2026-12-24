# WText

A utility-first text component that translates Tailwind-like class strings into optimised Flutter typography.

- [Basic Usage](#basic-usage)
- [Constructor](#constructor)
- [Props](#props)
- [Runtime-Dynamic Colors](#runtime-dynamic-colors)
- [Rich Text](#rich-text)
- [Typography Styling](#typography-styling)
- [State Variants](#state-variants)
- [Accessibility](#accessibility)
- [Styling Examples](#styling-examples)
- [All Supported Classes](#all-supported-classes)
- [Customizing Theme](#customizing-theme)
- [Related Documentation](#related-documentation)

<x-preview path="widgets/w_text" size="md" source="example/lib/pages/widgets/w_text.dart"></x-preview>

```dart
WText(
  'Design is not just what it looks like and feels like.',
  className: 'text-2xl font-bold text-slate-900 text-center leading-tight',
)
```

<a name="basic-usage"></a>
## Basic Usage

The `WText` widget handles all text rendering in Wind. Unlike standard Flutter `Text` widgets, it supports direct styling via the `className` property, including responsive and state-based modifiers.

```dart
WText(
  'Utility-first styling for Flutter',
  className: 'text-lg text-blue-600 font-semibold italic p-4',
)
```

<a name="constructor"></a>
## Constructor

```dart
const WText(
  String data, {
  Key? key,
  String? className,
  WindStyle? style,
  TextStyle? textStyle,
  bool selectable = false,
  Set<String>? states,
  Color? foregroundColor,
  String? semanticsLabel,
})

const WText.rich(
  List<WSpan> spans, {
  // the same named parameters
})

const WSpan(
  String text, {
  String? className,
  VoidCallback? onTap,
  String? semanticsLabel,
})
```

<a name="props"></a>
## Props

| Prop | Type | Default | Description |
|:-----|:-----|:--------|:------------|
| `data` | `String` | **Required** | The text string to display. On a `WText.rich` it reads the texts of all spans joined. |
| `spans` | `List<WSpan>?` | **Required** by `WText.rich` | The parts of the paragraph. `null` on a plain `WText`. See [Rich Text](#rich-text). |
| `className` | `String?` | `null` | Tailwind-like utility classes. |
| `style` | `WindStyle?` | `null` | Explicit WindStyle object as a base. |
| `textStyle` | `TextStyle?` | `null` | Standard Flutter TextStyle to merge (className takes precedence). |
| `selectable` | `bool` | `false` | Whether the text should be selectable (renders `SelectableText`). |
| `states` | `Set<String>?` | `null` | Custom states for dynamic styling (e.g., 'loading'). |
| `foregroundColor` | `Color?` | `null` | Inline text colour for runtime-dynamic values. Overrides any `text-*` / `dark:text-*` from `className`. See [Runtime-Dynamic Colors](#runtime-dynamic-colors). |
| `semanticsLabel` | `String?` | `null` | Spoken by a screen reader in place of the visible text, like Flutter's `Text.semanticsLabel`. Also applies with `selectable: true`. A hidden `WText` publishes nothing. |

<a name="runtime-dynamic-colors"></a>
## Runtime-Dynamic Colors

Utility classes are for **design tokens** (`text-primary-500`, `text-red-500`). When the colour is a **runtime value**, a user-picked brand colour or a hex loaded from an API, use the `foregroundColor` prop instead of interpolating into `text-[#$hex]`.

```dart
// Good: runtime-dynamic color via inline prop
WText(
  'Brand',
  foregroundColor: userBrandColor,
  className: 'text-lg font-bold',
)

// Avoid: string interpolation bloats the parser cache, one entry per unique hex
WText(
  'Brand',
  className: 'text-lg font-bold text-[#${userBrandColor.toARGB32().toRadixString(16)}]',
)
```

Precedence: inline `foregroundColor` wins over any `text-*` / `dark:text-*` resolved from `className`. When `foregroundColor` is `null`, className behaviour, including the `dark:` fallback, is unchanged. The inline colour does not participate in the parser cache key.

<a name="rich-text"></a>
## Rich Text

`WText.rich` draws one paragraph whose parts, each a `WSpan`, carry their own `className`. The parts flow and wrap with the words around them, which a row of separate `WText` widgets does not do.

```dart
WText.rich(
  [
    WSpan('Stir until it thickens, '),
    WSpan(
      '6 minutes',
      className: 'text-orange-600 dark:text-orange-400 whitespace-nowrap',
    ),
    WSpan(' over low heat.'),
  ],
  className: 'text-lg font-semibold text-gray-800 dark:text-gray-100',
)
```

The style of the `WText` is the base, and a span changes only what its own `className` sets. Prefixes, aliases and `states` work on a span as they do on a `WText`, and like a `WText` a span without `onTap` reacts to `hover:` only when an ancestor such as a `WAnchor` publishes the state. A `foregroundColor` is the base colour of the paragraph, so a span's `text-*` wins over it.

| On a span | What it does |
|:----------|:-------------|
| `text-*`, `font-*`, `italic`, `underline`, numeric variants | Styles the span. A numeric variant is added to those of the paragraph. |
| `tracking-*` | An em value is a share of the span's own size, else of the paragraph's. |
| `leading-*` | Sets the line height of the span. A `leading-*` on the paragraph is held as a multiple of the font size, so a span of another size scales it. |
| `uppercase`, `lowercase`, `capitalize`, `normal-case` | Replaces the transform of the paragraph; `normal-case` turns it off. |
| `bg-{color}` | Paints a solid colour behind the words. Gradients, images and rounded corners need a box and are ignored. |
| `whitespace-nowrap`, `text-nowrap` | Keeps the words of the span on one line. |
| `hover:`, `active:` | Follow the anchor around the text, or on a [link](#links) the pointer on its words. |
| `hidden` | Drops the span, from the semantics as well. |
| Padding, margin, size, flex, alignment, borders, `truncate`, `line-clamp-{n}` | Ignored. On the `WText` they cover the whole paragraph. |

Flutter has no wrap switch for a part of a paragraph, so `whitespace-nowrap` draws the span with no-break spaces, and with invisible word joiners where a line could break without a space (a hyphen, a slash, a dash, a pipe, `?`, `!`, an ellipsis, a tab, a thin or a zero-width space). A few things follow from that:

- A span longer than the line still breaks, inside a word.
- Put the space between two spans in the one that may wrap: a space at the edge of a `whitespace-nowrap` span holds on to its neighbour.
- Text without spaces, such as Chinese or Japanese, can still break between its characters, and so can an emoji that touches a word.
- In right-to-left text two numbers with a space between them (`10 20`) keep their order as one number group, so they read left to right. Give each its own span to avoid that.
- `tracking-*` adds one extra step at each word joiner.
- A screen reader gets the original text, while text copied from a selection carries the no-break characters. With `selectable`, the offsets a screen reader gets for a selection count the joiners too.

The paragraph reads as one string in one node; `semanticsLabel` replaces all of it. A span takes a `semanticsLabel` of its own, spoken in place of its words alone.

### Links

`onTap` makes a span a link. It wraps with the sentence, shows the click cursor, and only its own words are tappable.

```dart
WText.rich(
  [
    WSpan('Read the '),
    WSpan(
      'terms',
      className: 'underline text-blue-600 dark:text-blue-400 hover:text-blue-800 dark:hover:text-blue-200',
      onTap: () => openTerms(),
      semanticsLabel: 'Open the terms',
    ),
    WSpan(' first.'),
  ],
  className: 'text-base text-gray-800 dark:text-gray-100',
)
```

`WText` creates and disposes the gesture recognizer, so a closure written in `build` is fine: a rebuild with the same spans during a press keeps the press and calls the new closure. When the list changes during a press, a link is found again by its words and its `semanticsLabel`, so give links that read the same (`Remove`, `Remove`) labels of their own. While the number of spans stays the same, a link whose words change in place keeps the press, so a countdown stays tappable. A span with `onTap` has no look of its own; style it as a link.

**A link in a text cannot take keyboard focus.** Flutter gives focus to widgets, never to a part of a text, so Tab passes the link and `focus:` does not follow it. Where the target has to be reachable by keyboard, offer it as a control as well, such as a [WButton](./w-button.md) or a tappable [WAnchor](./w-anchor.md) beside the text.

- `hover:` and `active:` on the span follow the pointer on its own words, not the anchor around the text. In a `selectable` text they stay off, because a restyle would clear the selection.
- A screen reader stops at the link on its own, with its own tap action, and reads the text before and after it as separate parts. It speaks the span's `semanticsLabel`, or the words as drawn, `uppercase` included.
- A `semanticsLabel` on the `WText`, or an `excludeSemantics` around it, hides the link from a screen reader while a pointer still taps it. Put the label on the span instead.
- Inside a tappable `WAnchor` a tap on the link calls only the link. A screen reader sees the anchor as one button and can activate only the anchor, so keep a link out of a tappable row or offer it elsewhere too.
- A link that `truncate` or `line-clamp-{n}` cuts off entirely can be neither tapped nor read. A `hidden` one is gone as well.
- On macOS a `selectable` text is one node for a screen reader, so its links are not announced there.

<a name="typography-styling"></a>
## Typography Styling

WText supports a wide range of typography utilities that map directly to Flutter's `TextStyle`.

### Alignment and Transform

<x-preview path="widgets/w_text_transform" size="sm" source="example/lib/pages/widgets/w_text_transform.dart"></x-preview>

```dart
WText('CENTERED UPPERCASE', className: 'text-center uppercase')
WText('capitalize me', className: 'capitalize')
```

### Overflow and Clamping

Handle long text gracefully using truncation or line clamping.

```dart
WText(
  'A very long text that will be truncated with an ellipsis after two lines.',
  className: 'line-clamp-2 text-gray-500',
)
```

<a name="state-variants"></a>
## State Variants

Text colours and weights can react to states when provided via the `states` prop or when nested within state-aware widgets like `WButton`. `WText` has no anchor of its own, so `hover:` only fires when an ancestor publishes state (`WAnchor`, `WButton`, `WPopover`).

```dart
WAnchor(
  onTap: () {},
  child: WText(
    'Hover me',
    className: 'text-gray-500 dark:text-gray-400 hover:text-blue-600 dark:hover:text-blue-400',
  ),
)
```

<a name="accessibility"></a>
## Accessibility

`semanticsLabel` is spoken by a screen reader in place of the visible text, for a value that reads badly aloud. It is forwarded to both `Text` and `SelectableText`, so it also works with `selectable: true`, and a `hidden` `WText` publishes nothing.

```dart
WText(
  '99.9%',
  semanticsLabel: 'Uptime: ninety-nine point nine percent',
  className: 'text-sm text-slate-700 dark:text-slate-200',
)
```

The prop is `semanticsLabel` here, as on Flutter's `Text`, while [WDiv](./w-div.md#accessibility) takes `semanticLabel`.

<a name="styling-examples"></a>
## Styling Examples

### Gradient and Opacity
While standard text uses `text-{color}`, you can also apply opacity modifiers.

```dart
WText(
  'Faded Text',
  className: 'text-blue-500/50 font-medium',
)
```

### Composition Pipeline
WText uniquely supports layout utilities (padding, margin, alignment) by automatically wrapping the text in the necessary layout widgets.

```dart
WText(
  'Alert Message',
  className: 'bg-red-100 text-red-700 p-4 rounded-lg border border-red-200',
)
```

<a name="all-supported-classes"></a>
## All Supported Classes

| Category | Classes |
|:---------|:--------|
| **Font Size** | `text-xs`, `text-sm`, `text-base`, `text-lg`, `text-xl` ... `text-6xl` |
| **Font Weight** | `font-thin`, `font-light`, `font-normal`, `font-medium`, `font-bold` ... `font-black` |
| **Colour** | `text-{color}`, `text-{color}/{opacity}` |
| **Align** | `text-left`, `text-center`, `text-right`, `text-justify` |
| **Transform** | `uppercase`, `lowercase`, `capitalize`, `normal-case` |
| **Decoration** | `underline`, `line-through`, `no-underline` |
| **Spacing** | `leading-{size}` (Line Height), `tracking-{size}` (Letter Spacing) |
| **Overflow** | `truncate`, `text-ellipsis`, `line-clamp-{n}` |
| **Width** | `w-full`, `w-1/2`, `w-{size}`, `max-w-{size}` |

A text is as wide as its content. `w-full` or a fraction gives it that share of its parent, so `text-center` and `text-right` have room to align in: `WText('Done', className: 'w-full text-center')`. The share is taken of what the padding and the margin leave, and they come on top: `w-1/2 px-4` in 400 px is 216 wide. The last of a fixed width and a fraction wins: `w-full md:w-32` is 128 px from `md`.

Where the parent sets no width (a Flutter `Row`, a horizontal scroll) the text keeps its content width. A `flex flex-row` sets none either: `w-full` takes the free space there, but `w-1/2` and `md:w-full` do nothing, and in a `justify-between` or `overflow-hidden` row `w-1/2` is half of the equal share the text gets, not half of the row. In a row use `basis-1/2`, `flex-1` or `md:flex-1`.

A height fraction (`h-full`) has no effect on a text.

<a name="customizing-theme"></a>
## Customizing Theme

Override default typography scales in your `WindThemeData`.

```dart
WindThemeData(
  fontSizes: {
    'huge': 120.0,
  },
  fontWeights: {
    'thick': FontWeight.w900,
  },
)
```

<a name="related-documentation"></a>
## Related Documentation

- [WDiv](./w-div.md) - For complex layouts and containers.
- [Typography Settings](../typography/font-size.md) - Deep dive into font sizes and scales.
- [State Management](../core-concepts/state-management.md) - How `hover:` and `focus:` work.

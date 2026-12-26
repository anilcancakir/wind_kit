# Spacing

Utilities for controlling the padding and margin of elements.

- [Basic Usage](#basic-usage)
- [Quick Reference](#quick-reference)
- [Variants](#variants)
- [Responsive Design](#responsive-design)
- [Dark Mode](#dark-mode)
- [Arbitrary Values](#arbitrary-values)
- [Customizing Theme](#customizing-theme)
- [Related Documentation](#related-documentation)

<x-preview path="spacing/padding_margin_basic" size="md" source="example/lib/pages/spacing/padding_margin_basic.dart"></x-preview>

```dart
// Adds 16px padding inside, 16px margin outside
WDiv(className: 'p-4 m-4 bg-white')
```

<a name="basic-usage"></a>
## Basic Usage

Control the spacing of an element using the `p-{size}` (padding) and `m-{size}` (margin) utilities.

### Padding

Padding adds space **inside** the element's boundary.

```dart
// Add padding to all sides
WDiv(className: 'p-6 bg-blue-100', child: WText('Padding'))
```

### Margin

Margin adds space **outside** the element's boundary.

```dart
// Add margin to all sides
WDiv(className: 'm-4 bg-red-100', child: WText('Margin'))
```

<a name="quick-reference"></a>
## Quick Reference

The default spacing scale is based on a **4px** unit (`baseSpacingUnit: 4.0`).

| Class | Value (Default) | Description |
|:------|:----------------|:------------|
| `p-0` / `m-0` | 0px | No spacing |
| `p-1` / `m-1` | 4px | Tiny spacing |
| `p-2` / `m-2` | 8px | Small spacing |
| `p-4` / `m-4` | 16px | Normal spacing |
| `p-8` / `m-8` | 32px | Large spacing |
| `p-16` / `m-16` | 64px | Extra large spacing |
| `px-{n}` / `mx-{n}` | - | Horizontal (Left + Right) |
| `py-{n}` / `my-{n}` | - | Vertical (Top + Bottom) |
| `pt-{n}` / `mt-{n}` | - | Top only |
| `pr-{n}` / `mr-{n}` | - | Right only |
| `pb-{n}` / `mb-{n}` | - | Bottom only |
| `pl-{n}` / `ml-{n}` | - | Left only |

<a name="variants"></a>
## Variants

### Directional Spacing

Target specific sides or axes using direction prefixes.

<x-preview path="spacing/directional" size="md" source="example/lib/pages/spacing/directional.dart"></x-preview>

```dart
// Horizontal padding (Left + Right)
WDiv(className: 'px-4 bg-green-100')

// Vertical margin (Top + Bottom)
WDiv(className: 'my-6 bg-yellow-100')

// Top padding only
WDiv(className: 'pt-8 bg-purple-100')
```

### Horizontal Centering

Use `mx-auto` to centre a container horizontally. This sets the left and right margins to align the element within its parent.

> [!NOTE]
> `mx-auto` only works when the element has a defined width less than its parent. Explicit `mx-{value}` classes (like `mx-0`) will override `mx-auto`.

```dart
WDiv(
  className: 'mx-auto w-32 bg-blue-500',
  child: WText('Centered'),
)
```

### Pushing to the Bottom

Use `mt-auto` on a child of a `flex flex-col` to give it the free height above it, so the child and everything after it sit at the bottom. Several `mt-auto` children share the height equally, and `justify-*` has nothing left to place. It needs a column with free height: one with a height (`h-40`, `h-full`, `min-h-*`, `flex-1`) or a cell of an [`items-stretch` grid](grid.md#equal-height-rows).

```dart
WDiv(
  className: 'flex flex-col h-40',
  children: [
    WText('Title'),
    WText('Price', className: 'mt-auto'),
  ],
)
```

> [!NOTE]
> Only the top margin has `auto` (`mb-auto`, `ml-auto`, `mr-auto` and `my-auto` set nothing), and only in a column: `mt-auto` in a `flex-row` does not move the child. A later `mt-{value}` or `m-{value}` replaces it.

> [!NOTE]
> The column reads `mt-auto` from the `className` or `style` of its direct child (of the `WDiv` or `WText` inside a `WAnchor`). On the root of your app's own widget it is not read: put it on a `WDiv` around the widget.

> [!NOTE]
> In a `relative` column `mt-auto` does nothing, and nor does `justify-between`: the positioning layer gives the column no minimum height, so it shrinks to its content. On a column with a height, add `axis-max` (`relative flex flex-col h-40 axis-max`). A stretched grid cell has no height of its own to fill, so keep `relative` off a cell that uses `mt-auto`.

> [!NOTE]
> A column that scrolls (`overflow-y-auto`, `overflow-y-scroll`) has no free height, so `mt-auto` does nothing in it. Scroll the body alone and keep the footer beside it: a `flex flex-col` with a height, a `flex-1 overflow-y-auto` child and the footer after it.

> [!NOTE]
> Negative margins (`-ml-2`, `-mt-4`) are not supported. To overlap faces or cards in a row or a column, use [`-space-x-*` / `-space-y-*`](flexbox.md#overlapping-children).

<a name="responsive-design"></a>
## Responsive Design

Apply different spacing at different breakpoints using the standard `sm:`, `md:`, `lg:`, `xl:`, and `2xl:` prefixes.

```dart
// p-4 on mobile, p-8 on medium screens, p-12 on large screens
WDiv(className: 'p-4 md:p-8 lg:p-12')
```

<a name="dark-mode"></a>
## Dark Mode

Use the `dark:` prefix to apply different spacing in dark mode.

```dart
WDiv(className: 'p-4 dark:p-6')
```

<a name="arbitrary-values"></a>
## Arbitrary Values

If the built-in scale doesn't meet your needs, use bracket notation to apply exact pixel values.

```dart
// Exact 13px padding
WDiv(className: 'p-[13px]')

// Exact 50px top margin
WDiv(className: 'mt-[50px]')
```

### Percentage Padding

Padding also takes a percentage (`p-[3.55%]`, `px-[5%]`, `pl-[10%]`). As in CSS, every side, top and bottom included, is that share of the containing block's **width**: the width `WDiv` or `WText` is offered by its parent, before its own margin. A percentage side mixes with a token or pixel side, the last class for a side wins, and `p-[0%]` is a plain zero. A bracketed number is written `5`, `3.55` or `.5`; `p-[5.%]` is not read.

```dart
// A television safe area of 3.55% per side, on the page root
WDiv(
  className: 'p-[3.55%] flex flex-col',
  children: [...],
)

// 16px on three sides, 5% of the width on the left
WDiv(className: 'p-4 pl-[5%]')
```

A className that names a percentage padding, under any prefix (`md:p-[5%]`, `dark:pl-[10%]`), builds a `LayoutBuilder` around the element, inside its `flex-*` wrapper; padding without one builds as before. The tree is decided from the className text, not from the prefixes active now, so `p-4 md:p-[5%]` keeps its subtree (a text field's state, a running tween) when the breakpoint flips. Four consequences follow:

- A flex item (`flex-1 p-[10%]`) resolves against its own share of the row, not the flex container's width as CSS does: the `LayoutBuilder` has to sit inside the `Expanded`, which must stay the direct child of its `Flex`.
- Where the width is unbounded (a child of a `flex-row` without `flex-1`, or inside a horizontal scroll), the percentage resolves against the screen width, as `grid` does.
- An `absolute` child resolves against the screen width too, not its `relative` box as in CSS, unless both horizontal edges are set: `absolute top-0 left-0 p-[10%]` on an 800 px wide screen pads by 80 px even in a 100 px box. `inset-x-0` gives it the box's width.
- A `LayoutBuilder` cannot report an intrinsic size, so keep a percentage-padded element out of `IntrinsicHeight` and `IntrinsicWidth`.

`WButton` and `WInput` ignore a percentage padding class: `px-4 px-[5%]` keeps the 16 px of `px-4`, and a `WInput` with `p-[5%]` alone keeps its default padding. Margins take no percentage.

<a name="customizing-theme"></a>
## Customizing Theme

To extend or override the default spacing scale, modify the `WindThemeData` in your app root.

The `baseSpacingUnit` controls the multiplier for all spacing utilities (`p-`, `m-`, `gap-`, `w-`, `h-`).

```dart
WindThemeData(
  baseSpacingUnit: 8.0, // Sets 'p-1' to 8px, 'p-4' to 32px
)
```

<a name="related-documentation"></a>
## Related Documentation

- [Sizing](./sizing.md)
- [Flexbox](./flexbox.md) (Gap utilities)
- [Grid](./grid.md) (Gap utilities)

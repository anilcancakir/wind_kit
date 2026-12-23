# Z-Index

Utilities for controlling the paint order of the children of a `relative` box.

- [Basic Usage](#basic-usage)
- [Paint Order](#paint-order)
- [Quick Reference](#quick-reference)
- [Variants](#variants)
- [Responsive Design](#responsive-design)
- [Dark Mode](#dark-mode)
- [Arbitrary Values](#arbitrary-values)
- [Customizing Theme](#customizing-theme)
- [Related Documentation](#related-documentation)

<x-preview path="layout/z_index_basic" size="md" source="example/lib/pages/layout/z_index_basic.dart"></x-preview>

```dart
// Standard values
WDiv(className: 'z-0')
WDiv(className: 'z-50')

// Arbitrary values
WDiv(className: 'z-[100]')
WDiv(className: 'z-[-1]')
```

<a name="basic-usage"></a>
## Basic Usage

`z-*` orders the children of a `relative` `WDiv`, whatever their order in the list. It works on `absolute` and on in-flow children, and taps and the semantics tree follow the order they are painted in.

```dart
// The green box ends up on top, although it is listed first
WDiv(
  className: 'relative h-40',
  children: [
    WDiv(className: 'absolute top-20 left-20 z-20 bg-green-500 w-20 h-20'),
    WDiv(className: 'absolute top-10 left-10 z-10 bg-red-500 w-20 h-20'),
    WDiv(className: 'absolute top-0 left-0 z-0 bg-blue-500 w-20 h-20'),
  ],
)
```

<a name="paint-order"></a>
## Paint Order

The order is the one CSS uses, from the bottom up:

1. Children with a negative `z-*`.
2. In-flow children with neither `relative` nor a `z-*`.
3. `absolute` children and in-flow `relative` ones with no `z-*` or with `z-0`, in their order in the list.
4. Children with a positive `z-*`, the higher one on top, the later one on top of an equal one.

So copy that has to size the box and still sit over a scrim takes `relative`:

```dart
WDiv(
  className: 'relative',
  children: [
    WDiv(className: 'absolute inset-0 bg-black/50'),
    WText('Copy', className: 'relative p-4 text-white'),
  ],
)
```

- In CSS an in-flow child with an opacity below 1 or a transform joins the positioned ones; here it does not, so mark it `relative`.
- Only the direct children of the box take part: a `relative` or `z-*` child of a plain `WDiv` inside the box is painted with that `WDiv`.
- Every `relative` box orders its own children only, so a `z-50` in an inner box never reaches over a sibling of that box. In CSS an inner box with no `z-index` lets it through.
- An in-flow child is a `WDiv`, a `WText`, a `WButton`, or a widget that builds one of them directly (a `WCard`, your own component). Put any other widget in a `WDiv(className: 'relative')`.
- A child keeps its state when its `z-*` changes, by a state class, a breakpoint or a new value. An in-flow child has to name `relative` or a `z-*` all along for that, so toggle `z-auto` and `z-10`, not no class and `z-10`.
- Inside one merged control (a `WAnchor` around a `relative` title and a plain subtitle) a screen reader reads the lifted text after its plain siblings. Mark both `relative` or give the control a `semanticLabel`.

<a name="quick-reference"></a>
## Quick Reference

| Class | Value | Description |
|:------|:------|:------------|
| `z-0` | 0 | Stack level 0 |
| `z-10` | 10 | Stack level 10 |
| `z-20` | 20 | Stack level 20 |
| `z-30` | 30 | Stack level 30 |
| `z-40` | 40 | Stack level 40 |
| `z-50` | 50 | Stack level 50 |
| `z-auto` | `null` | Resets stack level (default) |

<a name="variants"></a>
## Variants

### Hover & Focus

State prefixes raise an in-flow child while the state is on, here a poster that grows over its neighbours in a `relative flex` row:

```dart
WDiv(className: 'hover:z-10 hover:scale-110 w-20 h-28 bg-white dark:bg-gray-800')
```

The box reads the `z-*` of an `absolute` child together with its offsets, so there it follows the child's `states:`, the breakpoints and the brightness, but not the child's own `hover:` or `focus:`. A `WText` has no hover of its own: put it in a `WDiv` that carries the `hover:z-10`.

<a name="responsive-design"></a>
## Responsive Design

Apply different z-indices at specific breakpoints using the `sm:`, `md:`, `lg:`, `xl:`, and `2xl:` prefixes.

```dart
// z-0 on mobile, z-50 on medium screens and up
WDiv(className: 'z-0 md:z-50')
```

<a name="dark-mode"></a>
## Dark Mode

Use the `dark:` prefix to apply specific z-indices when the application is in dark mode.

```dart
WDiv(className: 'z-10 dark:z-20')
```

<a name="arbitrary-values"></a>
## Arbitrary Values

Use square brackets `[]` to apply custom z-index values that aren't part of the theme. This supports both positive and negative integers.

```dart
// Custom positive value
WDiv(className: 'z-[100]')

// Custom negative value
WDiv(className: 'z-[-5]')
```

<a name="customizing-theme"></a>
## Customizing Theme

To extend or override the default z-index scale, modify the `zIndices` property in `WindThemeData`.

```dart
WindThemeData(
  zIndices: {
    // Override defaults
    '0': 0,
    '50': 50,
    
    // Add custom values
    '100': 100,
    'modal': 9999,
    'popover': 5000,
  },
)
```

Usage with custom theme:

```dart
WDiv(className: 'z-modal')   // Parses to zIndex 9999
WDiv(className: 'z-popover') // Parses to zIndex 5000
```

<a name="related-documentation"></a>
## Related Documentation

- [Position](positioning.md)
- [Display](display.md)
- [WindTheme](../core-concepts/theming.md)

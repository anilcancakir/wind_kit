# Ring Width, Color, and Offset

Utilities for drawing an outline ring around an element. These are useful for focus states or highlighting elements without affecting layout.

- [Basic Usage](#basic-usage)
- [Quick Reference](#quick-reference)
- [Variants](#variants)
- [Responsive Design](#responsive-design)
- [Dark Mode](#dark-mode)
- [Arbitrary Values](#arbitrary-values)
- [Customizing Theme](#customizing-theme)
- [Related Documentation](#related-documentation)

<x-preview path="effects/ring_basic" size="md" source="example/lib/pages/effects/ring_basic.dart"></x-preview>

```dart
// Default ring (3px blue-500)
WDiv(className: 'ring')

// Custom width and color
WDiv(className: 'ring-4 ring-red-500')

// With offset
WDiv(className: 'ring-2 ring-offset-2')
```

<a name="basic-usage"></a>
## Basic Usage

Use `ring-{width}` utilities to draw a solid outline around an element. By default, this adds a 3px blue ring.

A ring is drawn only while a width class (`ring` or `ring-{width}`) is active, as in Tailwind. A colour, `ring-offset-*` or `ring-inset` on its own draws nothing, and under a prefix it needs a width that is active with it: `error:ring-2 error:ring-red-500`, not `error:ring-red-500`.

> [!NOTE]
> Tailwind draws a ring as a box-shadow, which a browser clips to the outside of the element. Wind paints the same thing as an outline stroke over the element's box, on its corner radius, so an element with no background stays empty inside its ring. A ring does not take up space in the layout, unlike a border. On an `overflow-hidden` element the clip cuts the content, never the element's own ring, so `rounded-lg overflow-hidden focus:ring-2` on an image card still shows the ring. A scrolling element (`overflow-auto`, `overflow-y-auto`, `overflow-scroll`) is the exception: its ring sits inside the scroll view, which clips it, so ring the element around it or use `ring-inset`.

> [!TIP]
> On a TV, `WindThemeData(focusScale: 1.05)` also lifts a focused `WDiv` whose className has a `focus:` class, ring and all. Only the outermost of nested `focus:` divs lifts, an inset-ring div does not, and `WButton` and `WInput` do not lift. See [Theme Configuration](../core-concepts/theming.md#tv-remote).

```dart
WDiv(
  className: 'ring-4 ring-blue-500 rounded-lg p-4',
  child: WText('Ring Example'),
)
```

<a name="quick-reference"></a>
## Quick Reference

| Class | Value | Description |
|:------|:------|:------------|
| `ring-0` | 0px | No ring |
| `ring-1` | 1px | 1px ring width |
| `ring-2` | 2px | 2px ring width |
| `ring` | 3px | Default ring width (3px) |
| `ring-4` | 4px | 4px ring width |
| `ring-8` | 8px | 8px ring width |
| `ring-inset` | - | Forces ring to be on the inside |
| `ring-offset-{width}` | - | Moves the ring out, leaving an unpainted gap |

<a name="variants"></a>
## Variants

### Ring Color

Use `ring-{color}` to set the colour of the ring. You can also use opacity modifiers like `/50`.

<x-preview path="effects/ring_colors" size="md" source="example/lib/pages/effects/ring_colors.dart"></x-preview>

```dart
WDiv(className: 'ring-2 ring-blue-500')
WDiv(className: 'ring-2 ring-red-500/50') // 50% opacity
```

### Ring Offset

Use `ring-offset-{width}` to leave space between the element and the ring. The gap is not painted, so whatever is behind the element shows through it; Wind has no `ring-offset-{color}`.

```dart
// Creates a 2px gap between the element and the ring
WDiv(className: 'ring-2 ring-offset-2')
```

| Class | Value | Description |
|:------|:------|:------------|
| `ring-offset-0` | 0px | No offset |
| `ring-offset-1` | 1px | 1px offset |
| `ring-offset-2` | 2px | 2px offset |
| `ring-offset-4` | 4px | 4px offset |
| `ring-offset-8` | 8px | 8px offset |

### Ring Inset

Use `ring-inset` to force the ring to render on the inside of the element instead of the outside. This is useful for elements that shouldn't overflow their container, and such an element also takes no `focusScale` lift.

```dart
WDiv(className: 'ring-2 ring-inset ring-pink-500')
```

<a name="responsive-design"></a>
## Responsive Design

Apply different ring utilities at different breakpoints using the standard `sm:`, `md:`, `lg:`, `xl:`, and `2xl:` prefixes.

```dart
WDiv(className: 'ring-2 md:ring-4 lg:ring-8')
```

<a name="dark-mode"></a>
## Dark Mode

Use the `dark:` prefix to apply different ring styles when the application is in dark mode.

```dart
WDiv(className: 'ring-2 ring-slate-900/5 dark:ring-white/10')
```

<a name="arbitrary-values"></a>
## Arbitrary Values

If the built-in scale doesn't meet your needs, use bracket notation to apply custom values directly.

```dart
// Custom color
WDiv(className: 'ring-2 ring-[#50d71e]')

// Custom color with opacity
WDiv(className: 'ring-2 ring-[#50d71e]/50')
```

> [!NOTE]
> Currently, arbitrary values are supported for **colours only** (`ring-[#hex]`). Arbitrary widths (`ring-[10px]`) are not yet supported in the parser.

<a name="customizing-theme"></a>
## Customizing Theme

To extend or override the default scale for rings, modify the `WindThemeData` in your app root.

```dart
WindTheme(
  data: WindThemeData(
    // Default color when no ring color class is present
    ringColor: Colors.blue, 
    
    // Custom ring widths
    ringWidths: {
      'DEFAULT': 3,
      '6': 6,
      '10': 10,
    },
    
    // Custom offset widths
    ringOffsets: {
      '3': 3,
      '6': 6,
    },
  ),
  child: MyApp(),
)
```

<a name="related-documentation"></a>
## Related Documentation

- [Borders](./borders.md)
- [Box Shadow](../styling/shadow.md)

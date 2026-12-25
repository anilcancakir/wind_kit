# Backdrop Filters

Utilities for blurring and saturating what is painted behind an element.

- [Basic Usage](#basic-usage)
- [Quick Reference](#quick-reference)
- [What It Covers](#what-it-covers)
- [Variants](#variants)
- [High Contrast](#high-contrast)
- [Limits](#limits)
- [Customizing Theme](#customizing-theme)
- [Related Documentation](#related-documentation)

<x-preview path="effects/backdrop" size="lg" source="example/lib/pages/effects/backdrop.dart"></x-preview>

```dart
WDiv(className: 'rounded-full bg-white/60 dark:bg-slate-900/60 backdrop-blur-md', child: bar)
WDiv(className: 'backdrop-blur-xl backdrop-saturate-[1.9]', child: menu)
```

<a name="basic-usage"></a>
## Basic Usage

Give the box a translucent background and name the filter beside it. The filter sits behind the background colour, so an opaque background hides it.

```dart
WDiv(
  className: 'px-4 py-2 rounded-2xl bg-white/60 dark:bg-slate-900/60 '
      'backdrop-blur-lg backdrop-saturate-150',
  child: WText('Glass', className: 'text-slate-900 dark:text-white'),
)
```

The blur and the saturation are one filter, applied blur first, as CSS applies them.

<a name="quick-reference"></a>
## Quick Reference

| Class | Value | Description |
|:--- |:--- |:--- |
| `backdrop-blur-none` | 0 | No blur |
| `backdrop-blur-xs` | 4px | |
| `backdrop-blur-sm` | 8px | |
| `backdrop-blur` | 8px | The `DEFAULT` step |
| `backdrop-blur-md` | 12px | |
| `backdrop-blur-lg` | 16px | |
| `backdrop-blur-xl` | 24px | |
| `backdrop-blur-2xl` | 40px | |
| `backdrop-blur-3xl` | 64px | |
| `backdrop-blur-[14px]` | 14px | Any radius, the `px` optional |
| `backdrop-saturate-150` | 1.5 | Any percentage |
| `backdrop-saturate-[1.9]` | 1.9 | Any factor |

A blur value is the Gaussian standard deviation in logical pixels, as the CSS `blur()` argument is. The last class of each family wins.

<a name="what-it-covers"></a>
## What It Covers

The box of the element, after its padding and without its margin, clipped to its own `rounded-*` corners. The background, border, shadow, ring and children are painted over the filtered backdrop, and the clip does not cut the shadow or the ring. As with a CSS `box-shadow`, the `shadow-*` of such a box is painted outside it only, so a translucent `bg-*` shows none of it through. A box without a backdrop class paints its shadow as Flutter does, over the whole box and under the background.

It works on `WDiv`, every widget that hands its `className` to a `WDiv` (`WCard`, `WBadge`, the `WPopover` panel and the like), `WButton`, `WInput`, `WText`, `WImage` and the `menuClassName` of `WSelect`. `WText` paints its box inside its padding, so there the filter leaves the padding out, as the background does.

<a name="variants"></a>
## Variants

Every prefix works: states, breakpoints, `dark:` and platforms. A prefix that switches the filter on or off keeps the state of the children, as long as the class stays in the `className`.

```dart
WDiv(
  className: 'bg-white dark:bg-slate-900 md:bg-white/60 md:dark:bg-slate-900/60 '
      'md:backdrop-blur-md',
  child: bar,
)
WDiv(className: 'hover:backdrop-saturate-200', child: tile)
```

<a name="high-contrast"></a>
## High Contrast

While `MediaQuery.highContrast` is on, no filter is built. The translucent background stays as written, so supply the solid colour yourself. No `className` prefix follows high contrast; read it in Dart and pass a state:

```dart
WDiv(
  className: 'bg-white/60 dark:bg-slate-900/60 solid:bg-white '
      'dark:solid:bg-slate-900 backdrop-blur-md',
  states: {if (MediaQuery.highContrastOf(context)) 'solid'},
  child: bar,
)
```

<a name="limits"></a>
## Limits

Flutter filters what is in the same layer. Inside an element with `opacity-*` below 100 or a `grayscale`, or during a fade, the filter sees only that layer's content, not the page behind it. A backdrop filter also costs a buffer on every frame that draws it, so keep it to bars, menus and a few buttons rather than every row of a list.

The amount does not animate under `duration-*`: it changes at once.

<a name="customizing-theme"></a>
## Customizing Theme

Blur steps come from `WindThemeData.blurs`, in logical pixels. Entries you add are merged over the defaults, and `DEFAULT` is the bare `backdrop-blur`.

```dart
WindThemeData(blurs: {'glass': 20})
// backdrop-blur-glass
```

<a name="related-documentation"></a>
## Related Documentation

- [Opacity](opacity.md) - Translucent colours and `opacity-*`
- [Shadow](shadow.md) - Shadows around the box
- [Theming](../core-concepts/theming.md) - The theme's scales

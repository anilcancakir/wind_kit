# Background Gradient

Utilities for creating linear and radial gradients with customisable directions, colour stops and stop positions.

- [Basic Usage](#basic-usage)
- [Quick Reference](#quick-reference)
- [Variants](#variants)
- [Responsive Design](#responsive-design)
- [Dark Mode](#dark-mode)
- [Arbitrary Values](#arbitrary-values)
- [Customizing Theme](#customizing-theme)
- [Related Documentation](#related-documentation)

<x-preview path="styling/background_gradient_basic" size="md" source="example/lib/pages/styling/background_gradient_basic.dart"></x-preview>

```dart
// Basic gradient from cyan to blue
WDiv(className: 'bg-gradient-to-r from-cyan-500 to-blue-500')

// Three-color gradient
WDiv(className: 'bg-gradient-to-r from-indigo-500 via-purple-500 to-pink-500')
```

<a name="basic-usage"></a>
## Basic Usage

To create a gradient, you need to specify a direction (e.g., `bg-gradient-to-r`) and at least a starting colour (`from-*`). Wind will create a linear gradient based on these parameters.

```dart
WDiv(
  className: 'h-24 bg-gradient-to-r from-cyan-500 to-blue-500',
  child: WText('Gradient Background'),
)
```

If you only provide a `from` colour, the gradient will fade to transparent by default. If you provide `to` but no `from`, it will also handle it gracefully, but standard usage typically defines both or relies on the fade-to-transparent behaviour.

<a name="quick-reference"></a>
## Quick Reference

| Class | Description |
|:------|:------------|
| `bg-gradient-to-t` | Gradient to top |
| `bg-gradient-to-tr` | Gradient to top right |
| `bg-gradient-to-r` | Gradient to right |
| `bg-gradient-to-br` | Gradient to bottom right |
| `bg-gradient-to-b` | Gradient to bottom |
| `bg-gradient-to-bl` | Gradient to bottom left |
| `bg-gradient-to-l` | Gradient to left |
| `bg-gradient-to-tl` | Gradient to top left |
| `bg-linear-[{n}deg]` | Gradient at any angle: 0 points up, clockwise |
| `bg-radial` | Radial gradient from the centre |
| `bg-radial-[at_{x}%_{y}%]` | Radial gradient from a point of the box |
| `from-{color}` | Starting colour |
| `via-{color}` | Middle colour |
| `to-{color}` | Ending colour |
| `from-{n}%` / `via-{n}%` / `to-{n}%` | Position of that stop |
| `from-[{n}%]` / `via-[{n}%]` / `to-[{n}%]` | Position with a decimal or below zero |

<a name="variants"></a>
## Variants

### Gradient Stops

Use `from-*`, `via-*`, and `to-*` utilities to define the colour stops of your gradient.

<x-preview path="styling/background_gradient_stops" size="md" source="example/lib/pages/styling/background_gradient_stops.dart"></x-preview>

```dart
// Start color only (fades to transparent)
WDiv(className: 'bg-gradient-to-r from-green-400')

// Start and end colors
WDiv(className: 'bg-gradient-to-r from-green-400 to-blue-500')

// Start, middle, and end colors
WDiv(className: 'bg-gradient-to-r from-green-400 via-blue-500 to-purple-600')
```

### Stop Positions

A percentage places a stop along the gradient. It is a class of its own beside the colour, so either can change without the other. This scrim stays solid for the first tenth of the height and is clear at the top:

```dart
WDiv(className: 'absolute inset-0 bg-gradient-to-t from-black from-10% via-black/60 via-40% to-transparent')
```

The rules are those of Tailwind v4:

- A position left out is 0% for `from`, 50% for `via` and 100% for `to`.
- A `from` or `to` position without its colour places the default colour of that stop, which is transparent. A `via` position without a `via` colour does nothing.
- A position below the one before it is raised to it, so `from-60% to-20%` is a hard edge at 60%.
- A stop below 0% or above 100% lies outside the box, and the box shows the part of the gradient that falls inside it.

### Free Angle

`bg-linear-[{n}deg]` takes any angle, negative ones too. The angle is the one CSS draws, so it stays 105 degrees on a wide box, where the corner directions (`bg-gradient-to-br`) run from corner to corner instead. On a box with a border the gradient starts at the outer edge of the border, where CSS starts inside it.

```dart
WDiv(className: 'bg-linear-[105deg] from-indigo-500 to-pink-500')
```

### Radial Gradient

`bg-radial` starts at the centre, and `bg-radial-[at_{x}%_{y}%]` at a point of the box. The gradient is an ellipse in the proportions of the box and reaches its last colour at the farthest corner, as in CSS.

```dart
WDiv(className: 'bg-radial-[at_50%_30%] from-sky-200 to-indigo-900 to-90%')
```

With a [`duration-*`](../interactivity/transition.md) class, a change of gradient blends the colours of the two. An angle and a radial centre switch halfway through instead of moving.

### Color Opacity

You can control the opacity of gradient colours using the `/opacity` modifier.

```dart
WDiv(className: 'bg-gradient-to-r from-red-500/50 to-red-500/0')
```

<a name="responsive-design"></a>
## Responsive Design

Apply different gradient directions or colours at different breakpoints using standard responsive prefixes.

```dart
WDiv(className: 'bg-gradient-to-r md:bg-gradient-to-b from-blue-500 to-green-500')
```

<a name="dark-mode"></a>
## Dark Mode

Use `dark:` to specify different gradient colours for dark mode.

```dart
WDiv(className: 'bg-gradient-to-r from-slate-100 to-slate-200 dark:from-slate-800 dark:to-slate-900')
```

A position takes the same prefixes: `from-10% dark:from-30%`.

<a name="arbitrary-values"></a>
## Arbitrary Values

If you need specific hex colours that aren't in your theme, use square bracket notation.

```dart
WDiv(className: 'bg-gradient-to-r from-[#1da1f2] to-[#1a91da]')
```

Three, four, six and eight hex digits are accepted, matching [`hexToColor`](../utilities/color-helpers.md#hex-colors). The four- and eight-digit forms carry alpha and it leads, because Flutter packs `AARRGGBB` where CSS writes `RRGGBBAA`. A scrim fading out is the usual reason to reach for one:

```dart
WDiv(className: 'bg-gradient-to-t from-[#cc000000] to-transparent')
```

<a name="customizing-theme"></a>
## Customizing Theme

Gradient colours use your theme's colour palette. To add new colours, update the `colors` key in `WindThemeData`.

```dart
WindThemeData(
  colors: {
    'brand': MaterialColor(0xFF1DA1F2, {500: Color(0xFF1DA1F2), 600: Color(0xFF1A91DA)}),
  },
)
```

The map merges with the default palette, so the built-in colours stay available.

Then use them in your gradients:

```dart
WDiv(className: 'bg-gradient-to-r from-brand-500 to-brand-600')
```

<a name="related-documentation"></a>
## Related Documentation

- [Background Colour](./background-color.md)
- [Background Image](./background-image.md)

# Grayscale

Utilities for drawing an element without its colour.

- [Basic Usage](#basic-usage)
- [Quick Reference](#quick-reference)
- [What It Covers](#what-it-covers)
- [Variants](#variants)
- [Transitions](#transitions)
- [Cost](#cost)
- [Arbitrary Values](#arbitrary-values)
- [Related Documentation](#related-documentation)

<x-preview path="effects/grayscale" size="md" source="example/lib/pages/effects/grayscale.dart"></x-preview>

```dart
WDiv(className: 'grayscale', child: poster)
WDiv(className: 'grayscale-[0.5]', child: poster)
WDiv(className: 'grayscale-0', child: poster)
```

<a name="basic-usage"></a>
## Basic Usage

`grayscale` turns every colour of an element into the grey of the same brightness, with the factors of the CSS filter (Rec. 709). It says "past" or "not available" where a fade would only make the element hard to read.

```dart
WImage(
  src: poster,
  className: 'w-24 aspect-[2/3] rounded-lg grayscale opacity-60',
)
```

It works on `WDiv`, `WButton`, `WImage` and `WSvg`, and on every widget that hands its `className` to a `WDiv`, such as `WCard` and `WBadge`. `WText`, `WIcon` and `WInput` ignore it: put them inside a `WDiv`. Set the class once: a `WDiv` with it around an element that has it filters twice.

<a name="quick-reference"></a>
## Quick Reference

| Class | Amount | Description |
|:--- |:--- |:--- |
| `grayscale` | 1 | Grey |
| `grayscale-0` | 0 | Its own colours |
| `grayscale-[0.5]` | 0.5 | Any amount from 0 to 1 |

The last class wins, so `grayscale grayscale-0` keeps the colours.

<a name="what-it-covers"></a>
## What It Covers

The whole element, as a CSS filter does: the background, border, ring, shadow and children, in one filter. `opacity-*` and `scale-*` apply to the result. A `WImage` greys its placeholder and its error builder too, and a `WSvg` is tinted by `fill-*` first. Taps, focus and semantics do not change.

A native view the platform composites itself (every `UiKitView`, and an Android view in hybrid composition) keeps its colours inside the element, because Flutter cannot filter one. A view or video drawn into a Flutter texture, as an `AndroidView` is by default, is filtered.

<a name="variants"></a>
## Variants

Every prefix works: states, breakpoints, `dark:` and platforms.

```dart
WDiv(className: 'grayscale hover:grayscale-0', child: poster)
WDiv(className: 'past:grayscale', states: {if (isPast) 'past'}, child: poster)
```

A prefix that switches the class on or off, `dark:` and a breakpoint included, keeps the state of the children. That holds as long as the class stays in the `className`: write it behind a state rather than adding and removing it with a Dart condition.

<a name="transitions"></a>
## Transitions

With a `duration-*` the amount animates, following `ease-*`; without one it changes at once. It moves nothing, so it still fades under a reduced-motion setting, as `opacity-*` does.

```dart
WDiv(className: 'grayscale hover:grayscale-0 duration-300', child: poster)
```

<a name="cost"></a>
## Cost

A filtered element is painted into a buffer of its own and then recoloured, on every frame that draws it. A handful on a screen is fine. In a long list or a large grid, put one `grayscale` on the group instead of one on each item, or use grey colours (`text-gray-400`, `fill-gray-400`) where the element is a flat colour anyway. An amount of 0 adds no buffer.

<a name="arbitrary-values"></a>
## Arbitrary Values

Use square brackets for an amount between `0` and `1`.

```dart
WDiv(className: 'grayscale-[0.35]', child: poster)
```

> [!WARNING]
> A value outside 0 to 1, a percentage (`grayscale-[50%]`) or a named step (`grayscale-50`) is dropped, not clamped.

<a name="related-documentation"></a>
## Related Documentation

- [Opacity](opacity.md) - Fading an element
- [Transition](../interactivity/transition.md) - `duration-*` and `ease-*`
- [WImage](../widgets/w-image.md) - The image widget

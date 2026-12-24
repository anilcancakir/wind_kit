# Animation

Utilities for animating elements with CSS-like animation classes. Whether you're building a loading state or adding some life to your UI, Wind's animation utilities make it easy to drop in common motion patterns.

- [Basic Usage](#basic-usage)
- [Quick Reference](#quick-reference)
- [Variants](#variants)
  - [Spin](#spin)
  - [Ping](#ping)
  - [Pulse](#pulse)
  - [Bounce](#bounce)
- [Scale](#scale)
- [Reduced Motion](#reduced-motion)
- [Responsive Design](#responsive-design)
- [Dark Mode](#dark-mode)
- [Arbitrary Values](#arbitrary-values)
- [Customizing Theme](#customizing-theme)
- [Related Documentation](#related-documentation)

<x-preview path="interactivity/animation_basic" size="md" source="example/lib/pages/interactivity/animation_basic.dart"></x-preview>

```dart
// Spinning loader
WIcon(Icons.refresh, className: 'animate-spin text-blue-500')

// Pulsing skeleton
WDiv(className: 'animate-pulse w-full h-4 bg-gray-200 rounded')
```

<a name="basic-usage"></a>
## Basic Usage

Use the `animate-{type}` classes to add pre-defined animations to any widget. These are great for loading indicators, notification badges, or grabbing a user's attention.

```dart
WIcon(
  Icons.refresh,
  className: 'animate-spin text-blue-600',
)
```

<a name="quick-reference"></a>
## Quick Reference

| Class | Value | Description |
|:------|:------|:------------|
| `animate-none` | none | Removes any active animation |
| `animate-spin` | spin | Continuous 360-degree rotation |
| `animate-ping` | ping | Scaling outward like a radar ping |
| `animate-pulse` | pulse | Gentle opacity fade in/out |
| `animate-bounce` | bounce | Vertical bouncing motion |

<a name="variants"></a>
## Variants

### Spin

Use `animate-spin` for things like loading indicators. It provides a smooth, linear rotation. Let's look at a basic spinner:

```dart
WIcon(Icons.refresh, className: 'animate-spin text-blue-500')
```

### Ping

The `animate-ping` utility makes an element scale and fade out, resembling a radar ping or notification alert. This is perfect for status indicators.

```dart
WDiv(className: 'relative flex h-3 w-3', children: [
  WDiv(className: 'animate-ping absolute h-full w-full rounded-full bg-sky-400 opacity-75'),
  WDiv(className: 'relative rounded-full h-3 w-3 bg-sky-500'),
])
```

### Pulse

Use `animate-pulse` to create a skeleton loading effect. It gently fades the opacity of the element, making it ideal for content that is still loading.

```dart
WDiv(className: 'animate-pulse flex space-x-4', children: [
  WDiv(className: 'rounded-full bg-slate-200 h-10 w-10'),
  WDiv(className: 'flex-1 space-y-6 py-1', children: [
    WDiv(className: 'h-2 bg-slate-200 rounded'),
    WDiv(className: 'grid grid-cols-3 gap-4', children: [
      WDiv(className: 'h-2 bg-slate-200 rounded'),
      WDiv(className: 'h-2 bg-slate-200 rounded'),
    ]),
  ]),
])
```

### Bounce

The `animate-bounce` utility is perfect for scroll indicators or call-to-action buttons that need a bit of personality.

```dart
WIcon(Icons.keyboard_arrow_down, className: 'animate-bounce text-slate-400')
```

<a name="scale"></a>
## Scale

`scale-{n}` paints a `WDiv` or a `WButton` larger or smaller around its centre. It is paint only, as a CSS transform is: the layout size, the neighbours and a button's own tap area do not change. Controls inside a scaled `WDiv` are tapped where they are painted, as in CSS.

```dart
WDiv(className: 'p-4 rounded-lg hover:scale-105 duration-200 ease-out')
```

| Class | Factor |
|:------|:-------|
| `scale-0` | 0 |
| `scale-50`, `scale-75` | 0.5, 0.75 |
| `scale-90`, `scale-95` | 0.9, 0.95 |
| `scale-100` | 1 |
| `scale-105`, `scale-110` | 1.05, 1.1 |
| `scale-125`, `scale-150` | 1.25, 1.5 |
| `scale-[0.97]` | Any factor from 0 up (not a percentage) |

It works behind every prefix. With a `duration-*` it animates, following `ease-*`; without one it snaps. The children keep their state and focus when a state turns the scale on and off. A scale that only a breakpoint or `dark:` sets (`md:scale-50`) remounts them when it switches; write the base beside it (`scale-100 md:scale-50`) to keep them. Under a theme `focusScale`, a focused `WDiv` is drawn at the product of the two.

Behind `active:` it is press feedback:

```dart
WButton(
  onTap: _save,
  className: 'w-40 h-12 bg-blue-600 active:scale-[0.97] duration-100',
  child: const Text('Save'),
)
```

The presets are the `scales` map of `WindThemeData`. The per-axis `scale-x-*` and `scale-y-*` do not exist, and other widgets ignore `scale-*`.

<a name="reduced-motion"></a>
## Reduced Motion

Wind follows Android's animator setting (`MediaQueryData.disableAnimations`, a subtree override included) and iOS Reduce Motion, and no class is needed:

| Classes | With either setting on |
|:--------|:-----------------------|
| `duration-*` on size, padding, colour and border | Applied at once |
| `duration-*` on `scale-*` and the focus lift | Applied at once |
| `duration-*` on a `WImage`, the fade-in of a loaded image | The image shows at once |
| `duration-*` on `opacity-*` and `grayscale` | Still fades: at its own length under iOS Reduce Motion, at a twentieth of it under Android's setting, which shortens every Flutter animation |
| `animate-spin`, `animate-pulse` | Still run: they report progress |
| `animate-ping`, `animate-bounce` | Shown still, at full size and opacity |

A change of the setting applies while the app runs, from the next change of a class on: a transition already under way ends at its old length. It reaches the widgets under a `WindTheme`; a `WindAnimationWrapper` used without one reads the setting when it enters the tree and when its type or duration changes. The iOS setting is read from the platform, so a `MediaQuery` that overrides `reduceMotion` for a subtree has no effect.

<a name="responsive-design"></a>
## Responsive Design

You can enable or disable animations at specific breakpoints. For example, you might want to only animate an element on larger screens to keep the mobile experience "quiet".

```dart
WDiv(className: 'animate-none md:animate-spin')
```

<a name="dark-mode"></a>
## Dark Mode

Animations work seamlessly with dark mode. You'll typically just change the colours of the animated element when switching to dark mode.

```dart
WDiv(className: 'animate-pulse bg-gray-200 dark:bg-gray-700')
```

<a name="arbitrary-values"></a>
## Arbitrary Values

Animations have no arbitrary form: `animate-[...]` is not parsed. Use one of the built-in types, or register your own name in the theme (see below).

<a name="customizing-theme"></a>
## Customizing Theme

Want to add your own animations to the system? You can extend the `animations` map in your `WindThemeData`, and the `scales` map for a named `scale-*`.

```dart
WindThemeData(
  animations: {
    'animate-wiggle': WindAnimationType.bounce, // keys include the animate- prefix; only the five built-in types exist
  },
  scales: {
    'press': 0.98, // scale-press
  },
)
```

<a name="related-documentation"></a>
## Related Documentation

- [Transitions](./transition.md) - Smooth property changes
- [Hover States](../core-concepts/state-management.md) - Interactive triggers

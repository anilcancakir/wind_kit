# Responsive Design

Building interfaces that adapt to any screen size is a core requirement for modern applications. Wind makes this process declarative using a mobile-first, utility-based approach.

- [Mobile-First Approach](#mobile-first-approach)
- [Breakpoint Reference](#breakpoint-reference)
- [Platform Prefixes](#platform-prefixes)
- [Television Prefix](#television-prefix)
- [Text Size Prefix](#text-size-prefix)
- [Combining Modifiers](#combining-modifiers)
- [Customizing Breakpoints](#customizing-breakpoints)
- [Related Documentation](#related-documentation)

<x-preview path="core-concepts/responsive_basic" size="md" source="example/lib/pages/core-concepts/responsive_basic.dart"></x-preview>

```dart
// Stacked on mobile (default), horizontal on medium screens and up
WDiv(
  className: 'flex flex-col md:flex-row gap-4 p-4 bg-gray-100 md:bg-blue-50',
  children: [
    WDiv(className: 'w-full md:w-1/2 h-24 bg-blue-500'),
    WDiv(className: 'w-full md:w-1/2 h-24 bg-red-500'),
  ],
)
```

<a name="mobile-first-approach"></a>
## Mobile-First Approach

Wind follows a mobile-first philosophy. This means that utility classes without a prefix apply to all screen sizes by default. Responsive modifiers like `md:` or `lg:` only apply when the screen width meets or exceeds the specified breakpoint.

Consider this example:

```dart
// Mobile: blue background, Desktop: green background
WDiv(className: 'bg-blue-500 lg:bg-green-500')
```

In this case, the `bg-blue-500` class is the base style. The `lg:bg-green-500` class only activates when the screen width is at least 1024px, overriding the base background colour.

<a name="breakpoint-reference"></a>
## Breakpoint Reference

Wind includes five default breakpoints inspired by the standard Tailwind CSS scale.

| Prefix | Value | Description |
|:-------|:------|:------------|
| `sm` | 640px | Large phones / Small tablets |
| `md` | 768px | Tablets (Portrait) |
| `lg` | 1024px | Laptops / Tablets (Landscape) |
| `xl` | 1280px | Desktops |
| `2xl` | 1536px | Large Desktops |

> [!NOTE]
> These values represent the **minimum width** required for the modifier to take effect.

<a name="platform-prefixes"></a>
## Platform Prefixes

In addition to screen sizes, Wind supports platform-specific modifiers. These allow you to apply styles based on the operating system or environment.

| Prefix | Applies To |
|:-------|:-----------|
| `ios:` | iOS devices |
| `android:` | Android devices |
| `macos:` | macOS |
| `web:` | Web browsers |
| `mobile:` | Both iOS and Android |
| `windows:` | Windows |
| `linux:` | Linux |

Example usage:

```dart
WDiv(
  className: 'p-4 ios:p-6 android:p-2 web:p-8',
  child: WText('Platform-specific padding'),
)
```

<a name="television-prefix"></a>
## Television Prefix

A television is a form factor, not a platform: Android TV reports `android` and Apple TV reports `ios`, and Wind detects neither. The app says it runs on one, and `tv:` becomes active:

```dart
WindTheme(
  data: WindThemeData(television: isTelevision),
  child: WDiv(
    className: 'p-4 tv:p-10 ring-0 tv:focus:ring-4',
    child: WText('Drawn for the couch'),
  ),
)
```

`tv:` stacks with every other prefix (`tv:dark:`, `tv:focus:`, `tv:lg:`) and is inactive when `television` is `false` unless a widget passes a `tv` state, so the same className serves the phone and the television. A theme whose `screens` names a `tv` breakpoint changes that: with `television` off, `tv:` is read as that breakpoint and applies from its width up, even where a widget passes a `tv` state; with `television` on, the television wins and `tv:` classes apply at every width, ignoring the breakpoint. `television` is the form factor; `remoteNavigation` is about input, and an app that runs on a television usually sets both (see [Theme Configuration](./theming.md#tv-remote)).

<a name="text-size-prefix"></a>
## Text Size Prefix

Text follows the text size the user sets in the system, and from some size up a layout has to change rather than only grow. `large-text:` applies its class from that size on:

```dart
// Four columns, two once the text is large
WDiv(
  className: 'grid grid-cols-4 large-text:grid-cols-2 gap-2',
  children: tiles,
)

// Drops the word beside an icon when it would no longer fit
WText('Calories', className: 'text-base large-text:hidden')
```

The prefix is active when 14 px text is drawn at least 1.3 times larger. Set another boundary with `largeTextScale`:

```dart
WindTheme(
  data: WindThemeData(largeTextScale: 1.6),
  child: MyApp(),
)
```

The growth is read at the size of body text because Android 14 and newer enlarge small text more than large text, so one factor does not describe every size. The nearest `MediaQuery` decides, so `MediaQuery.withClampedTextScaling` around a subtree counts there.

`large-text:` stacks with every other prefix in any order (`md:large-text:hover:`). A widget whose `className` does not name it, an alias included, does not rebuild when the text size changes. Passing `states: {'large-text'}` turns the prefix on at any text size. A theme whose `screens` names a `large-text` breakpoint keeps it: there the prefix follows the width, not the text size or the state.

Crossing the boundary keeps the state of the children when the class only changes the box: padding, margin, size, colours, border, opacity. A class that changes the layout itself (`flex-row large-text:flex-col`, a grid, `wrap`, `relative`, an aspect ratio, `overflow-*`, `animate-*`, or `large-text:flex-1` on a box that is not a direct child of a `flex` `WDiv` or has a `GlobalKey`) mounts the children again, so a `WInput` without a controller loses its text. Create the `TextEditingController` outside that layout and pass it to the field.

Do not mix the prefix with a boundary of your own. The system turns the `large-text` state on by itself, so a widget that passes the state from another boundary cannot keep it off: set that boundary as `largeTextScale`, and give a state with another meaning another name. A Dart check beside the className should read the same answer, `WindContext.build(context).isLargeText`, not `scale(1) >= 1.3`, which is just under 1.3 on Android 14 at its 1.3 setting.

<a name="combining-modifiers"></a>
## Combining Modifiers

You can chain multiple modifiers to create highly specific styling rules. For example, you might want a hover effect that only applies in dark mode on large screens.

```dart
WButton(
  className: 'bg-blue-500 lg:dark:hover:bg-indigo-600',
  child: WText('Submit'),
)
```

<a name="customizing-breakpoints"></a>
## Customizing Breakpoints

If the default breakpoints do not match your project requirements, you can define custom screens in `WindThemeData`.

```dart
WindTheme(
  data: WindThemeData(
    screens: {
      'tablet': 600,
      'laptop': 900,
      'desktop': 1200,
    },
  ),
  child: MyApp(),
)
```

Once defined, these custom keys can be used as prefixes: `tablet:p-4`, `laptop:flex-row`, etc.

<a name="related-documentation"></a>
## Related Documentation

- [Utility-First Fundamentals](./utility-first.md)
- [Theming](./theming.md)
- [Dark Mode](./dark-mode.md)
- [State Management](./state-management.md)

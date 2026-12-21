# Font Family

Utilities for controlling the typeface of text.

- [Basic Usage](#basic-usage)
- [Quick Reference](#quick-reference)
- [Numeric Variants](#numeric-variants)
- [Variants](#variants)
- [Responsive Design](#responsive-design)
- [Dark Mode](#dark-mode)
- [Arbitrary Values](#arbitrary-values)
- [Customizing Theme](#customizing-theme)
- [Related Documentation](#related-documentation)

<x-preview path="typography/font_family" size="lg" source="example/lib/pages/typography/font_family.dart"></x-preview>

```dart
WText('Sans-serif text', className: 'font-sans')
WText('Serif text', className: 'font-serif')
WText('Monospace text', className: 'font-mono')
```

<a name="basic-usage"></a>
## Basic Usage

Use `font-{family}` utilities to apply a font stack to an element.

### Sans-serif

Use `font-sans` to apply a web-safe sans-serif family string. This is the default font family for Wind.

```dart
WText(
  'The quick brown fox jumps over the lazy dog.',
  className: 'font-sans text-lg',
)
```

### Serif

Use `font-serif` to apply a serif family string, ideal for long-form text or editorial designs.

```dart
WText(
  'The quick brown fox jumps over the lazy dog.',
  className: 'font-serif text-lg',
)
```

### Monospace

Use `font-mono` to apply a monospace family string, perfect for code snippets or technical data.

```dart
WText(
  'const pi = 3.14159;',
  className: 'font-mono text-sm bg-gray-100 p-2 rounded',
)
```

<a name="quick-reference"></a>
## Quick Reference

| Class | Font Family | Description |
|:------|:------------|:------------|
| `font-sans` | `system-ui, -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif` | Default sans-serif family string. |
| `font-serif` | `Georgia, Cambria, "Times New Roman", Times, serif` | Default serif family string. |
| `font-mono` | `ui-monospace, SFMono-Regular, "SF Mono", Menlo, Consolas, monospace` | Default monospace family string. |

Each string goes whole to `TextStyle.fontFamily`; Wind does not split it into `fontFamilyFallback`, so Flutter does not try the listed families one by one. Register a single installed family under a custom key in `WindThemeData.fontFamilies` when the exact face matters.

<a name="numeric-variants"></a>
## Numeric Variants

The `font-variant-numeric` tokens turn on OpenType features of the typeface, the way the CSS property does. `tabular-nums` gives every digit the same width, so a clock or a counter does not jitter as its digits change.

```dart
WText('12:05', className: 'tabular-nums')
WText('0 O', className: 'tabular-nums slashed-zero')
```

| Class | OpenType feature | Description |
|:------|:-----------------|:------------|
| `tabular-nums` | `tnum` | Equal-width figures. |
| `proportional-nums` | `pnum` | Figures spaced to their shapes. |
| `lining-nums` | `lnum` | Figures that stand on the baseline at cap height. |
| `oldstyle-nums` | `onum` | Figures that rise and descend like lowercase letters. |
| `slashed-zero` | `zero` | A zero with a slash through it. |
| `diagonal-fractions` | `frac` | `1/2` drawn as a diagonal fraction. |
| `stacked-fractions` | `afrc` | `1/2` drawn as a stacked fraction. |
| `ordinal` | `ordn` | Ordinal markers such as the `st` in `1st`. |
| `normal-nums` | none | Clears every numeric feature below it in the tree and the numeric tokens before it in the className. |

Tokens of different rows combine. `tabular-nums` and `proportional-nums` exclude each other, as do `lining-nums` with `oldstyle-nums` and `diagonal-fractions` with `stacked-fractions`: the last one in the className wins.

The features a text draws with are composed by tag, never replaced as a list, which is where Flutter's `TextStyle.merge` differs from CSS:

1. The features inherited from the enclosing `WDiv`, `WButton` or `DefaultTextStyle`, and those on the `WindStyle` you pass as `style:`, are the start. A `slashed-zero` inside a `tabular-nums` element draws both.
2. The numeric groups the className sets replace the inherited features of the same group (`proportional-nums` replaces an inherited `tabular-nums`); `normal-nums` replaces all of the numeric ones. An unrelated feature such as `ss01` is kept either way.
3. The features of an explicit `WText(textStyle:)` are applied last, tag by tag, with or without a numeric class: its `ss02` is added, and its `FontFeature.disable('tnum')` wins over the className's `tabular-nums`.

A `WInput` placeholder composes the same way against the field: `placeholderClassName: 'slashed-zero'` on a `tabular-nums` field draws both.

> [!NOTE]
> The typeface has to carry the feature. A face without `tnum` draws the same figures with or without `tabular-nums`, as it does in a browser.

<a name="variants"></a>
## Variants

Hover and focus states can also change the font family, though this is less common.

```dart
WText(
  'Hover me to switch fonts',
  className: 'font-sans hover:font-serif transition-all',
)
```

<a name="responsive-design"></a>
## Responsive Design

Apply different font families at different breakpoints using standard responsive prefixes.

```dart
WText(
  'Responsive Typography',
  className: 'font-sans md:font-serif lg:font-mono',
)
```

<a name="dark-mode"></a>
## Dark Mode

You can enforce specific font families in dark mode using the `dark:` prefix.

```dart
WText(
  'Code Snippet',
  className: 'font-sans dark:font-mono',
)
```

<a name="arbitrary-values"></a>
## Arbitrary Values

If you need a specific font family that isn't in your theme, use bracket notation. This is useful for one-off fonts.

```dart
WText(
  'Custom Branding',
  className: 'font-[Roboto]',
)
```

<a name="customizing-theme"></a>
## Customizing Theme

To add your own font families (like `font-display` or `font-body`), update `WindThemeData` in your app root.

```dart
WindTheme(
  data: WindThemeData(
    fontFamilies: {
      'sans': 'Inter',      // Overrides default font-sans
      'display': 'Oswald',  // Adds new font-display class
      'body': 'Open Sans',  // Adds new font-body class
    },
  ),
  child: MaterialApp(home: MyApp()),
)
```

Now you can use these classes in your widgets:

```dart
WText('Headlines', className: 'font-display text-4xl')
WText('Body text', className: 'font-body')
```

> [!NOTE]
> When using custom fonts, declare the font assets under `flutter: fonts:` in your app's `pubspec.yaml`, then reference the declared family name through `WindThemeData.fontFamilies`.

<a name="related-documentation"></a>
## Related Documentation

- [Font Size](./font-size.md)
- [Font Weight](./font-weight.md)
- [Letter Spacing](./letter-spacing.md)

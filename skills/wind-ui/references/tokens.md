# Token catalogue

Exhaustive per-parser token catalogue. Reach for this file when verifying a className token exists, picking the right family, looking up an arbitrary-value pattern, or auditing className for unsupported syntax.

The parsers run first-match-wins. Order within className matters: last class within the same property wins (including duplicate tokens; `top-8 top-4 top-8` resolves to `top-8`). A token no parser claims is dropped and a one-time `kDebugMode` hint names it (release builds stay silent), except the deliberate no-ops listed under "Recognised as deliberate no-ops" below (`transition`, `antialiased` and the like), which drop with no hint; a token whose family is claimed but whose value is unsupported (`text-7xl`) drops silently, with no hint.

## Contents

1. [Cache key + resolution rules](#1-cache-key--resolution-rules)
2. [Layout (flexbox + grid + display)](#2-layout-flexbox--grid--display)
3. [Spacing (padding + margin + gap)](#3-spacing-padding--margin--gap)
4. [Sizing (width + height + min/max)](#4-sizing-width--height--minmax)
5. [Positioning (relative + absolute + inset)](#5-positioning-relative--absolute--inset)
6. [Background (colours + gradients + images)](#6-background-colours--gradients--images)
7. [Border + ring + radius](#7-border--ring--radius)
8. [Shadow + opacity](#8-shadow--opacity)
9. [Overflow + aspect-ratio + z-index + order](#9-overflow--aspect-ratio--z-index--order)
10. [Typography](#10-typography)
11. [Transitions + animations](#11-transitions--animations)
12. [SVG](#12-svg)
13. [Debug token](#13-debug-token)
14. [Prefixes](#14-prefixes)
15. [Arbitrary values](#15-arbitrary-values)
16. [Cursor (web / desktop)](#16-cursor-web--desktop)
17. [Tokens that look real but are not wired](#17-tokens-that-look-real-but-are-not-wired)

---

## 1. Cache key + resolution rules

`WindParser.parse(className, context)` produces an immutable `WindStyle`. Cache key:

```
className + activeBreakpoint + theme + platform + sorted(activeStates).join(',')
```

A className with a screen-reading class (the `-screen` sizes, `min-w-full`, `min-h-full`) also keys on the screen size and keeps only the latest size's entry, and a large system text size is the active state `large-text`, read only for a className that names the prefix. The key stands for every value of the theme, so a runtime theme change needs no call. Cache hit-rate is near-100% in production; the cache survives hot reload. Cleared via `WindParser.clearCache()` (required in a test's `setUp()`).

Resolution:
- Each token is matched against parsers in registration order; the first parser whose `canParse()` returns `true` claims it.
- A token no parser claims (checked on the bare token after its last `:`) is dropped and a one-time `kDebugMode` hint names it (release builds stay silent, no exception is thrown), unless it is one of the deliberate no-ops near the end of this file (`transition`, `antialiased` and the like), which drop with no hint. A claimed family with an unsupported value drops silently, and a class with an unknown or inactive prefix is removed earlier with no hint.
- Within a parser, last-class-wins via reverse iteration: `p-4 p-8` resolves to `p-8`.
- Across parsers, conflicts coexist by targeting different `WindStyle` fields: `text-red-500` (colour) and `text-center` (alignment) both apply.
- Prefix resolution: every `:` segment must be active for the class to apply. `md:hover:dark:bg-blue-500` requires breakpoint ≥ md, the hover state and dark brightness. Prefix order is arbitrary.

Inline colour escape hatches that bypass the cache key:
- `WDiv(backgroundColor: Color)` overrides any `bg-*` / `dark:bg-*`.
- `WText(foregroundColor: Color)` overrides any `text-*` / `dark:text-*`.
- `WIcon(foregroundColor: Color)` overrides any `text-*` / `dark:text-*`.

`WindThemeData.aliases` shorthand expansion: if the active theme has `aliases` set, `WindParser.parse` expands matching bare tokens to their full className strings before the parser pipeline runs. Aliases are not tokens themselves and do not appear in the catalogue below; they are transparent to every parser. `<alias>/N` (for example `bg-brand/50`) appends `/N` to the colour classes of the expansion, `dark:` peers, decoration colours and gradient stops included, and leaves non-colour classes untouched. See `references/theme.md` and `references/tailwind-divergence.md` for details.

---

## 2. Layout (flexbox + grid + display)

| Token | Effect |
|:---|:---|
| `flex` | Sets `displayType = flex` (renders `Row` or `Column` based on `flex-row` / `flex-col`) |
| `grid` | Sets `displayType = grid` (renders `Wrap`, not virtualised; for that use `GridView.builder`) |
| `wrap` | Sets `displayType = wrap` (renders `Wrap`) |
| `block` | Default block layout |
| `hidden` | Renders `SizedBox.shrink()` |
| `flex-row` / `flex-col` | Flex direction |
| `flex-row-reverse` / `flex-col-reverse` | Reverse main-axis order |
| `flex-stack-tight` / `flex-stack-tight-start` | Two-child `flex-row`: the first fills what the second leaves; the second moves under it only when the first would get less than its longest word, to the far end (`-start`: to the start). `flex flex-row flex-stack-tight gap-x-4 gap-y-1`. Children need intrinsic sizes (no `grid`, no `p-[10%]` inside) |
| `flex-1` | `Expanded(flex: 1)` participation |
| `flex-N` | Numeric flex (any integer) |
| `flex-loose-N` | `Flexible(fit: loose, flex: N)`: up to N shares of the free space, smaller when the content is. No grow claim. Not Tailwind; used instead of `shrink-[N]`, whose number means the reverse |
| `flex-auto` | `Flexible(fit: loose, flex: 1)` |
| `flex-initial` | `Flexible(fit: loose)` like `flex-auto`, but it never claims a grow share in a row (CSS `flex: 0 1 auto`) |
| `flex-none` | CSS `flex: 0 0 auto`: no grow and no shrink. Keeps intrinsic size (no `Flexible` wrap), like `shrink-0` |
| `flex-grow` / `grow` | `flex: 1` (Expanded). Both Tailwind v3 + v4 names supported |
| `grow-0` | No grow (intrinsic main size) |
| `flex-shrink` / `shrink` | Both supported |
| `shrink-0` | No shrink |
| `basis-1/2` / `-1/3` / `-1/4` / `-full` | Fractional flex-basis: initial main-axis size (width in a row, height in a column). Approximates CSS `flex-basis`, ignores grow/shrink interplay |
| `basis-[Npx]` | Fixed flex-basis: a fixed main-axis size in logical pixels |
| `justify-start` / `-end` / `-center` / `-between` / `-around` / `-evenly` | `MainAxisAlignment` |
| `items-start` / `-end` / `-center` / `-baseline` / `-stretch` | `CrossAxisAlignment` |
| `align-content-start` / `-end` / `-center` / `-between` / `-around` / `-evenly` / `-stretch` | Wrap-only, `WrapAlignment` for runs (`-stretch` maps to start) |
| `align-self-start` / `-end` / `-center` / `-stretch` / `-auto` (or the `self-*` shorthand) | Per-child cross-axis override on a `WDiv`, `WText` or `WButton`, or a widget whose root `WDiv` carries it (`WCard`, `WBadge`, `WAnchor > WDiv`; a box in between, such as another `WDiv` or a `SizedBox`, takes it out of the flex): vertical in a row, wrap run and grid cell, horizontal in a column. The main axis is never touched (a `justify-between` or `overflow-hidden` row, a wrap run, a `flex-1` share keep the child where it was). `-stretch` fills a bounded cross axis, `-auto` defers to `items-*`. Needs a bounded cross axis, like `items-stretch`. Outside a flex parent or grid a lone `self-*` also sets the horizontal axis (`self-end` is the bottom-end corner) |
| `justify-self-start` / `-center` / `-end` / `-stretch` / `-auto` | Horizontal placement in a grid cell and outside a flex parent (a flex parent ignores it, as CSS does). Outside, vertically centred unless `self-*` sets that axis: `justify-self-start` is `Align(alignment: AlignmentDirectional.centerStart)`. `justify-self-auto` resets the axis even after `place-self-*` |
| `place-self-start` / `-center` / `-end` / `-stretch` / `-auto` | Both axes at once: `place-self-end` is the bottom-end corner. A later `self-*` or `justify-self-*` overrides its own axis |
| `place-items-start` / `-center` / `-end` | Where the content of a `WDiv` sits inside it: `Stack.alignment` on a `relative` box (in-flow children move; `absolute` offsets still resolve against the whole box, and an `absolute` child follows the alignment on an axis with no offset), `Container.alignment` otherwise. On a `grid` it places each item in its own cell, and a single child of a grid with no `grid-cols-*` takes the whole width, so `grid place-items-center` centres it. On `WButton`, the label alignment. `place-items-stretch` / `-baseline` and `place-content-*` are not wired |
| `axis-min` / `axis-max` | Wind-only: `MainAxisSize.min` / `.max` on the parent flex |
| `grid-cols-N` | N columns (any integer); renders as `Wrap` with computed column widths. Add `items-stretch` for equal-height rows: each row is a real-layout equal-height row (measures each cell, re-lays to at least the tallest via a MIN height, never a tight squeeze), not `IntrinsicHeight`, so cells containing a `flex flex-col`, `h-full`, or `basis-*` stretch without asserting or overflowing (#139, #141); none of those three carries a `LayoutBuilder` any more. A child takes `col-span-N` (or `col-span-full`, `md:col-span-2`): N columns plus the N-1 gaps, capped at the column count, sparse packing, read from the direct child only (a `WDiv`, `WText` or `WButton` with a `className`, or a `style` with `gridColSpan`; a `WAnchor` or plain widget keeps one column; a `hover:` or `focus:` span on the child's own anchor is unsupported, while the enclosing anchor's state applies), ignored under `overflow-x-auto\|scroll`; no `row-span-*` |
| `order-0` through `order-12` | Child order index |
| `order-first` / `order-last` / `order-none` | Sentinel order (first=-9999, last=9999, none=0) |
| `order-[N]` | Arbitrary signed integer (e.g. `order-[-5]`) |

Gap tokens (inside `flex` / `wrap` / `grid`):

| Token | Effect |
|:---|:---|
| `gap-N` | Both-axis gap |
| `gap-x-N` / `gap-y-N` | Axis-specific |
| `space-x-N` / `space-y-N` | Same as `gap-x-N` / `gap-y-N` (they parse to the same gap) |
| `-space-x-N` / `-space-y-N` | Overlap: each child over the one before it, later on top; flex and block only, ignored in `wrap` / `grid`; `-space-x-[6px]` too |

Arbitrary: `gap-[10px]`, `gap-x-[3.5]`, `space-y-[12px]`. The `px` suffix is optional.

---

## 3. Spacing (padding + margin + gap)

Base unit: `4 px` per step (`WindThemeData.baseSpacingUnit`). `p-4` = 16 px.

| Token | Effect |
|:---|:---|
| `p-N` / `px-N` / `py-N` / `pt-N` / `pr-N` / `pb-N` / `pl-N` | Padding (all four / horizontal / vertical / one side) |
| `m-N` / `mx-N` / `my-N` / `mt-N` / `mr-N` / `mb-N` / `ml-N` | Margin |
| `mx-auto` | Horizontal centring |
| `mt-auto` | In a `flex-col`, takes the free height above the child (pushes it and the children after it to the bottom), not when the column itself scrolls (`overflow-y-auto`); no `mb-auto` / `my-auto` / `ml-auto` |

`N` is any number (`p-0.5`, `p-13` is 52 px) or a container key (`p-md` is 448 px); fractions drop silently; never `p-full` (infinite padding).

Arbitrary: `p-[18px]`, `m-[3.5]`, `pt-[5]`. Suffix `px` optional. Padding takes `%` on `WDiv` and `WText` (`p-[3.55%]`, `pl-[5%]`): every side is that share of the containing block's WIDTH (a `flex-1` item's own share, unlike CSS), an unbounded width uses the screen's (an `absolute` child too, unless `inset-x-*` or `left-*` plus `right-*` bounds it: `absolute top-0 left-0 p-[10%]` pads by a tenth of the SCREEN), and only a `%` builds a `LayoutBuilder` (keep it out of `IntrinsicHeight`). `WButton` and `WInput` ignore a `%` padding class and keep the earlier or default pixels. **No `%` for margin.**

Not supported (silently no-op):
- `ps-*` / `pe-*` / `ms-*` / `me-*` (logical inline-start/end)
- Negative margins (`-m-N`, `-mt-N`, etc.)
- Percentage margin

---

## 4. Sizing (width + height + min/max)

| Token | Effect |
|:---|:---|
| `w-N` / `h-N` | Theme scale (4 px per unit) |
| `size-N` / `size-full` / `size-1/2` / `size-screen` / `size-[20px]` / `size-[50%]` | Sets both width and height in one token (Tailwind v3.4+). Works on a childless `WDiv` (e.g. a `size-2 rounded-full` status dot). A later `w-*` / `h-*` overrides the matching axis (`size-2 w-8` -> width 32, height 8). The last class of an axis wins across fixed sizes and fractions (`w-full md:w-32` -> 128 from `md`). |
| `w-1/2` / `w-1/3` / `w-2/3` / `w-1/4` / `w-3/4` | Fractional (any numerator/denominator) |
| `w-full` / `h-full` | `widthFactor: 1.0` / `heightFactor: 1.0` |
| `w-screen` / `h-screen` | Viewport dimensions |
| `w-[300px]` / `h-[50%]` | Arbitrary (px or `%`; among sizing tokens `%` works on `w-`, `h-` and `size-`, and on `min-*` / `max-*` of a `WDiv` or `WText`) |
| `min-w-0` / `min-w-full` / `min-w-screen` | Min width |
| `max-w-xs` / `max-w-sm` / `max-w-md` / `max-w-lg` / `max-w-xl` / `max-w-2xl` ... `max-w-7xl` | Named max-widths from a fixed table in the parser (320 / 384 / 448 / 512 / 576 / 672 / ... 1280 px). `max-w-3xs` / `max-w-2xs` parse to nothing; the theme's `containers` is not read here |
| `max-w-prose` | 512 px |
| `max-w-full` / `max-w-screen` | No max, or viewport-wide |
| `w-96 max-w-10`, `min-w-96 max-w-10` | Resolved as CSS does: the maximum cuts the size (40 px), a minimum above the maximum wins (384 px) |
| `min-h-0` / `min-h-full` / `min-h-screen` | Min height |
| `max-h-full` / `max-h-screen` | Max height |
| `min-w-[100px]` / `max-h-[200px]` | Arbitrary min/max |
| `max-w-[50%]` / `min-h-[25%]` | Share of the containing block's size, on `WDiv` and `WText` (`WButton`, `WInput`, `WPopover`, `WImage` and `WSelect` `menuClassName` ignore it and keep the earlier pixel limit; the triggers of `WSelect` and `WDatePicker` are a `WDiv` and apply it). Last class wins against a pixel value. In a row pair it with `flex-initial`: `flex-1` ignores every maximum. `h` limits are ignored where the height is unbounded (scroll view, `flex-col` child); an unbounded width uses the screen's. Builds a `LayoutBuilder`, so keep it out of `IntrinsicHeight` / `IntrinsicWidth`. |

Not supported:
- `w-auto` / `h-auto` (silently skip; omit the token, Flutter defaults to intrinsic sizing)
- `max-w-none` (use `max-w-full` instead)

---

## 5. Positioning (relative + absolute + inset)

Wind translates `relative` + child `absolute` into a Flutter `Stack` + `Positioned` tree.

| Token | Effect |
|:---|:---|
| `relative` | Marks parent as Stack-host. On an in-flow child of another `relative` box it also lifts the child's paint: over the `absolute` siblings before it, while it still sizes the box (copy over a scrim) |
| `absolute` | Removes child from flow; participates as `Positioned`. Requires a `relative` parent. Painted over every in-flow sibling with neither `relative` nor `z-*`, wherever it stands in the list |
| `top-N` / `right-N` / `bottom-N` / `left-N` | Directional offsets, theme scale |
| `inset-N` | All four sides |
| `inset-x-N` / `inset-y-N` | Axis pair |
| `-top-N` / `-right-N` / `-bottom-N` / `-left-N` / `-inset-N` / `-inset-x-N` / `-inset-y-N` | Negative offsets (overhang) |
| `top-[24px]` / `left-[12px]` / `-inset-[10px]` | Arbitrary px |
| `left-[50%]` / `top-[25%]` / `-inset-x-[10%]` | Percent of the `relative` box: `top`/`bottom` of its height, `left`/`right` of its width |
| `-translate-x-1/2` / `-translate-y-full` / `translate-x-[25%]` | `absolute` only: moves the box by a share of its own size (`0`, `full`, `a/b`, `[N%]`). `left-[15%] -translate-x-1/2` centres it on the point; taps and semantics follow |
| `keep-inside` | `absolute` only, Wind-only: holds the box within the `relative` parent and wraps it at the parent's width |

A run-time percentage goes in `WDiv(leftFraction:, topFraction:)`, not in the className: every new string stays in the parser cache.

Not supported:
- `fixed` / `sticky` (parser recognises but no visual effect; reserved for future versions)

---

## 6. Background (colours + gradients + images)

Colour tokens always need a `dark:` peer.

| Token | Effect |
|:---|:---|
| `bg-{family}-{shade}` | Theme colour (`bg-red-500`, `bg-blue-300`) |
| `bg-{family}` | Defaults to shade 500 (`bg-red` = `bg-red-500`) |
| `bg-[#hex]` | Arbitrary hex (3, 4, 6, or 8 chars; `#`-prefixed inside brackets). Alpha leads in the 4- and 8-char forms: Flutter packs `AARRGGBB` where CSS writes `RRGGBBAA`, so 50%-alpha red is `bg-[#80ff0000]`, never `bg-[#ff000080]`. Nothing between those lengths: a 5- or 7-char value is a typo and drops silently. |
| `bg-{family}-{shade}/{N}` | Opacity modifier (`bg-red-500/50` = 50% opacity) |
| `bg-transparent` / `bg-white` / `bg-black` | Specials |
| `bg-current` / `bg-inherit` | Recognised, no effect |
| `bg-cover` / `bg-contain` | Image fit modes |
| `bg-center` / `-top` / `-bottom` / `-left` / `-right` / `-top-left` / `-top-right` / `-bottom-left` / `-bottom-right` | Image alignment |
| `bg-no-repeat` / `bg-repeat` / `bg-repeat-x` / `bg-repeat-y` | Image repeat |
| `bg-[url(...)]` | Background image: asset paths and absolute file paths only (the `:` of `https://` is read as a prefix, so `bg-[url(https://...)]` is dropped silently) |
| `bg-gradient-to-{t|tr|r|br|b|bl|l|tl}` | Gradient direction (8 cardinal + diagonal) |
| `bg-linear-[{n}deg]` | Gradient at any angle, measured as in CSS (0 points up, clockwise) |
| `bg-radial` / `bg-radial-[at_{x}%_{y}%]` | Radial gradient (CSS default: ellipse to the farthest corner) from the centre or a point |
| `from-{family}-{shade}` / `from-[#hex]` / `from-{family}-{shade}/{N}` | Gradient start colour |
| `via-{family}-{shade}` etc. | Gradient mid colour |
| `to-{family}-{shade}` etc. | Gradient end colour |
| `from-{n}%` / `via-{n}%` / `to-{n}%`, `from-[12.5%]` | Stop position, a class beside the colour (defaults 0, 50, 100). A scrim: `bg-gradient-to-t from-black from-10% via-black/60 via-40% to-transparent`. Out of order makes a hard edge; outside 0 to 100 is cut off by the box |

Default colour families: `primary`, `slate`, `gray`, `zinc`, `neutral`, `stone`, `red`, `orange`, `amber`, `yellow`, `lime`, `green`, `emerald`, `teal`, `cyan`, `sky`, `blue`, `indigo`, `violet`, `purple`, `fuchsia`, `pink`, `rose`. Plus `white`, `black`, `transparent`.

Default shade scale: `50`, `100`, `200`, `300`, `400`, `500`, `600`, `700`, `800`, `900`, `950`.

`primary` is seeded (aliased 1:1 to the `blue` swatch), so `bg-primary`, `text-primary`, and `border-primary` resolve with no registration. It is also the token the interactive widgets (`WSelect`, `WCheckbox`, `WRadio`, `WDatePicker`) route their selection colours through, so overriding it in `WindThemeData.colors: {'primary': <brand swatch>}` rebrands them in one place.

Custom families via `WindThemeData.colors`: `{'brand': MaterialColor(...)}` makes `bg-brand-500` available.

---

## 7. Border + ring + radius

| Token | Effect |
|:---|:---|
| `border` | Default uniform width (theme `DEFAULT` = 1 px) |
| `border-N` | Numeric width: any integer works (`border-2`, `border-4`, `border-8`; the theme names 0, 2, 4 and 8) |
| `border-[3px]` | Arbitrary width |
| `border-t` / `border-r` / `border-b` / `border-l` | Directional default-width |
| `border-t-N` / `border-r-N` / `border-b-N` / `border-l-N` | Directional with width |
| `border-{family}-{shade}` / `border-[#hex]` / `border-{family}-{shade}/{N}` | Colour (with `dark:` peer required) |
| `border-solid` / `border-dashed` / `border-dotted` / `border-none` | Border style; dashed and dotted keep the width, colour and `rounded-*` classes (dash 3 widths with an equal gap, dots 1 width apart); `border-solid` switches a variant back (`border-dashed hover:border-solid`) |

Border radius:

| Token | Effect |
|:---|:---|
| `rounded` | Default radius (4 px) |
| `rounded-{none\|sm\|md\|lg\|xl\|2xl\|3xl\|full}` | Preset (none=0, sm=2, md=6, lg=8, xl=12, 2xl=16, 3xl=24, full=9999) |
| `rounded-{t\|r\|b\|l}` | Directional pair (`rounded-t-lg` rounds top corners) |
| `rounded-{tl\|tr\|bl\|br}` | Single corner |
| `rounded-{t\|r\|b\|l\|tl\|tr\|bl\|br}-{size}` | Directional/corner + size combos |
| `rounded-[6px]` / `rounded-[4.5]` | Arbitrary pixel radius, `px` optional; `%`, `rem` and negatives drop silently |
| `rounded-{t\|r\|b\|l\|tl\|tr\|bl\|br}-[6px]` | Arbitrary radius on a side or corner |

Ring (Tailwind-style focus ring, implemented as `BoxShadow` with spread only):

A ring is drawn only while `ring` or `ring-N` is active. A colour, offset or inset on its own paints nothing, so write a width that is active whenever it is: `error:ring-2 error:ring-red-500`, or `focus:ring-2 dark:focus:ring-white`, where the `focus:` width covers dark mode.

| Token | Effect |
|:---|:---|
| `ring` | Default width (3 px) |
| `ring-N` | Custom width from the theme's `ringWidths` (`ring-[3px]` is not supported) |
| `ring-{family}-{shade}` / `ring-[#hex]` / `ring-{family}-{shade}/{N}` | Ring colour (defaults to blue-500) |
| `ring-offset-{0,1,2,4,8}` | Offset between element and ring. Only these keys (the theme's `ringOffsets`); `ring-offset-[2px]` and `ring-offset-3` have no effect |
| `ring-inset` | Inset ring (negative spread) |

---

## 8. Shadow + opacity

Shadow:

| Token | Effect |
|:---|:---|
| `shadow` | Default preset |
| `shadow-{none|sm|md|lg|xl|2xl}` | Preset elevations |
| `shadow-inner` | Not supported: the parser drops it silently |
| `shadow-{family}-{shade}` / `shadow-[#hex]` | Coloured shadow (remaps the preset's BoxShadow colour; keeps blur + spread + offset). The shade and a size preset are required: `shadow-red`, `shadow-primary` and a colour without a preset paint nothing. An opaque colour keeps the preset's alpha; a translucent one (`/N` below 100, `#AARRGGBB`, `#ARGB`) carries its own alpha to every layer |

Opacity:

| Token | Effect |
|:---|:---|
| `opacity-{0\|5\|10\|20\|25\|30\|40\|50\|60\|70\|75\|80\|90\|95\|100}` | Preset percentages (`opacity-50` = 50%); 15, 35, 45 and 55 are not steps and drop silently |
| `opacity-[0.5]` / `opacity-[0.75]` | Arbitrary decimal (clamped to 0-1) |

Grayscale (`WDiv` and every widget that hands it its className, such as `WCard` and `WBadge`; `WButton`, `WImage`, `WSvg`; not `WText`, `WIcon` or `WInput`; set it once, a `WDiv` with it around such a widget filters twice):

| Token | Effect |
|:---|:---|
| `grayscale` / `grayscale-0` | Grey / its own colours |
| `grayscale-[0.5]` | Arbitrary amount from 0 to 1; anything else (`grayscale-[50%]`, `grayscale-[2]`) drops, never clamps |

One filter around the box, border, ring, shadow and children; `opacity-*` and `scale-*` apply to the result; `WSvg` tints first. A native view the platform composites itself (every `UiKitView`, Android hybrid composition) keeps its colours; one drawn into a Flutter texture (`AndroidView` by default, most video players) is filtered. Works behind any prefix, and a prefix that switches it (`dark:` and breakpoints included) keeps the child's `State`. Animates with `duration-*`. Each filtered element costs an offscreen buffer per frame: in a long list put one on the group, not one per item, or use grey colours.

Backdrop filters (`WDiv` and every widget that hands it its className; `WButton`, `WInput`, `WText`, `WImage`, a `WSelect` `menuClassName`):

| Token | Effect |
|:---|:---|
| `backdrop-blur-{none\|xs\|sm\|md\|lg\|xl\|2xl\|3xl}` / `backdrop-blur` | 0, 4, 8, 12, 16, 24, 40, 64 / 8 px (`WindThemeData.blurs`) |
| `backdrop-blur-[14px]` | Arbitrary radius, `px` optional |
| `backdrop-saturate-150` / `backdrop-saturate-[1.9]` | Any percentage / factor |

One `BackdropFilter`, blur then saturate, behind the background colour (give a translucent one), clipped to the box's `rounded-*`; shadow and ring stay unclipped, and the shadow of such a box paints outside it only (CSS `box-shadow`). Works behind any prefix and keeps the child's `State`. Not built under `MediaQuery.highContrast` (supply the solid colour through `states:`). Does not animate with `duration-*`. Inside `opacity-*` below 100 or `grayscale` it sees only that layer. Costs a buffer per frame: bars and menus, not every list row.

Scale (`WDiv` and `WButton` only; paint only, the layout size and a button's tap area stay):

| Token | Effect |
|:---|:---|
| `scale-{0\|50\|75\|90\|95\|100\|105\|110\|125\|150}` | Theme preset (`WindThemeData.scales`), uniform around the centre |
| `scale-[0.97]` | Arbitrary factor from 0 up, not a percentage |

Works behind any prefix; animates with `duration-*`, snaps without. `active:scale-[0.97]` is press feedback. A scale that only a breakpoint or `dark:` sets (`md:scale-50`) adds its wrapper when it switches on and remounts the child; write the base beside it (`scale-100 md:scale-50`) to keep the child's `State`.

The slash-syntax `/N` modifier applies only to colours, not as a standalone token.

---

## 9. Overflow + aspect-ratio + z-index + order

Overflow:

| Token | Effect |
|:---|:---|
| `overflow-hidden` / `overflow-visible` / `overflow-scroll` / `overflow-auto` | Uniform |
| `overflow-x-hidden` / `-visible` / `-scroll` / `-auto` | Horizontal |
| `overflow-y-hidden` / `-visible` / `-scroll` / `-auto` | Vertical |

`overflow-hidden` on a box with a border clips at the padding box with the inner radius (each corner's outer radius minus the widths of the two borders that meet there), as CSS does: children never paint over the border, and the box's own `shadow-*` is not clipped.

When `overflow-y-auto` (or any scroll variant) appears, also pass the constructor prop `scrollPrimary: true` on the `WDiv` to enable iOS tap-to-top. No className covers this.

Aspect ratio:

| Token | Effect |
|:---|:---|
| `aspect-auto` | No constraint |
| `aspect-square` | 1:1 |
| `aspect-video` | 16:9 |
| `aspect-[4/3]` / `aspect-[21/9]` | Arbitrary ratio |

Z-index: orders the paint and the hit testing of the direct children of a `relative` `WDiv(children:)`, `absolute` and in-flow alike. No effect anywhere else (a plain flex, a Flutter `Stack`).

| Token | Effect |
|:---|:---|
| `z-0` / `z-10` / `z-20` / `z-30` / `z-40` / `z-50` | Preset levels |
| `z-[N]` | Arbitrary signed integer; a negative one goes under the in-flow siblings |
| `z-auto` | Clears z-index |

- Bottom up: negative `z-*`, plain in-flow children, `absolute` and `relative` children in list order, positive `z-*`.
- The semantics tree follows the same order. Opacity below 1 or a transform does not lift an in-flow child, unlike CSS.
- Each `relative` box orders its own children only; an inner `z-50` never reaches over a sibling of the inner box.
- An in-flow child is a `WDiv`, `WText`, `WButton` or a component that builds one directly; wrap anything else in `WDiv(className: 'relative')`.
- `hover:z-*` / `focus:z-*` work on an in-flow child, not on an `absolute` one (read with its offsets: `states:`, breakpoints and `dark:` only). A bare `WText` tracks no hover: put it in a `WDiv(className: 'hover:z-10')`.
- A changed `z-*` keeps the child's state as long as the className names `relative` or a `z-*` all along: toggle `z-auto` and `z-10`, not no class and `z-10`.

Order: covered in §2.

---

## 10. Typography

`text-*` is overloaded across five property families. Order of resolution: colour → align → size → weight → style. Multiple `text-*` tokens coexist if they target different properties.

**Size** (stops at 6xl; `7xl` / `8xl` / `9xl` silently no-op):

| Token | Size |
|:---|:---|
| `text-xs` | 12 px |
| `text-sm` | 14 px |
| `text-base` | 16 px |
| `text-lg` | 18 px |
| `text-xl` | 20 px |
| `text-2xl` | 24 px |
| `text-3xl` | 30 px |
| `text-4xl` | 36 px |
| `text-5xl` | 48 px |
| `text-6xl` | 60 px |
| `text-[18px]` | Arbitrary |
| `text-[18px]/[24px]` | Arbitrary size and line-height (slash-separated, both bracketed) |
| `text-xl/8` | Preset size + numeric line-height |

**Colour**: `text-{family}-{shade}`, `text-[#hex]` (3, 4, 6 or 8 chars, alpha leading as above), `text-{family}-{shade}/{N}`, `text-transparent`, `text-current` (inherits), `text-inherit`. Needs a `dark:` peer. `text-{family}` without a shade resolves to 500.

**Alignment**: `text-left` `text-center` `text-right` `text-justify` `text-start` `text-end` (last two are RTL-aware via `Directionality`).

**Weight**: `font-thin` (100) `font-extralight` (200) `font-light` (300) `font-normal` (400) `font-medium` (500) `font-semibold` (600) `font-bold` (700) `font-extrabold` (800) `font-black` (900). Arbitrary: `font-[100]` through `font-[900]`. A second weight class is never read as a font family; the last weight wins.

**Style**: `italic` / `not-italic`.

**Decoration**: `underline` / `overline` / `line-through` / `no-underline`. Colour: `decoration-{family}-{shade}` / `decoration-[#hex]`, each with an optional opacity suffix (`decoration-red-500/50`). Style: `decoration-solid` / `-double` / `-dotted` / `-dashed` / `-wavy`. Thickness: `decoration-N` / `decoration-[3px]`.

**Transform**: `uppercase` / `lowercase` / `capitalize` / `normal-case`. `capitalize` raises the first letter of every word and leaves the rest as typed (`the HTTP client` -> `The HTTP Client`), matching CSS `text-transform: capitalize`. A word runs through letters, digits, underscores and apostrophes, plus any combining mark or invisible format character attached to them (so decomposed NFD text does not capitalise mid-word, while `U+200B` still breaks the word), and anything else opens a new one: `"quoted words"` -> `"Quoted Words"`, `well-known` -> `Well-Known`, `read/write` -> `Read/Write`, while `3rd party` -> `3rd Party` and `l'orange` -> `L'orange` keep theirs. Casing follows the ambient locale (`Localizations.maybeLocaleOf`), so Turkish and Azerbaijani get the dotted/dotless `i` right: under `Locale('tr')`, `uppercase` on `izleyiciler` is `İZLEYİCİLER` and on `kullanılan` is `KULLANILAN`. With no `Localizations` ancestor (a bare widget test, or a subtree outside a `MaterialApp`) it falls back to Dart's locale-independent casing.

**Numeric variants (font-variant-numeric)**: each token sets an OpenType feature on the text style: `tabular-nums` (`tnum`) / `proportional-nums` (`pnum`), `lining-nums` (`lnum`) / `oldstyle-nums` (`onum`), `diagonal-fractions` (`frac`) / `stacked-fractions` (`afrc`), `ordinal` (`ordn`), `slashed-zero` (`zero`). Tokens of different groups combine; within a group (the pairs above) the last one in the className wins. `normal-nums` clears every numeric group. Features compose by tag, never as a replaced list: the start is the inherited features (the enclosing `WDiv` / `WButton` / `DefaultTextStyle`, and a `WText(style:)` base), the numeric groups the className sets replace the inherited ones of the same group (`normal-nums` all numeric ones, an unrelated `ss01` stays), and the features of an explicit `WText(textStyle:)` apply last per tag (its `ss02` is added, its `FontFeature.disable('tnum')` beats `tabular-nums`). So `slashed-zero` inside a `tabular-nums` `WDiv` draws both. Custom widgets building text from a parsed style pass `inheritedFontFeatures: wInheritedFontFeatures(context)` to `toTextStyle` when `style.needsInheritedFontFeatures`, or call `style.resolveFontFeatures(inherited:, explicit:)` when they also merge an explicit `TextStyle` (never for one with `inherit: false`). The typeface has to carry the feature. Variant prefixes (`dark:`, `md:`) follow the same rules as any text token.

**Tracking (letter-spacing)**: em, as in Tailwind: `tracking-tighter` (-0.05em) / `-tight` (-0.025em) / `-normal` (0) / `-wide` (0.025em) / `-wider` (0.05em) / `-widest` (0.1em). The em multiplies the font size the text renders at (`text-*` in the same className, else the inherited `DefaultTextStyle` size, else 14, `kDefaultFontSize`), so `text-sm tracking-tight` is -0.35 px. Arbitrary `tracking-[-0.02em]` is em; `tracking-[1px]` and a bare `tracking-[1]` are logical pixels; both take a sign. A custom widget building text from a parsed `WindStyle` calls `style.toTextStyle(inheritedFontSize: wInheritedFontSize(context))` so the em resolves the same way.

**Leading (line-height)**: `leading-tight` (1.25) / `-snug` (1.375) / `-normal` (1.5) / `-relaxed` (1.625) / `-loose` (2.0). Arbitrary `leading-[24px]`, numeric `leading-6` (6 × 4 px). `leading-none` matches the family but has no theme value, so it drops silently. `rem` inside an arbitrary `leading-[...]` or `text-[...]` is read as px (`text-[1.5rem]` is 1.5 px). After a slash only a number works (`text-xl/8`): a named leading (`text-xl/loose`) reads the theme multiplier (2.0) as pixels and collapses the line height.

**Overflow**: `truncate` (sets `TextOverflow.ellipsis` + `maxLines: 1` + `softWrap: false`) / `text-ellipsis` (ellipsis only) / `text-clip` (no ellipsis). `line-clamp-N` for multi-line ellipsis. `line-clamp-none` to reset.

**Whitespace / wrap**: `whitespace-normal` / `whitespace-nowrap` / `text-wrap` / `text-nowrap` / `text-balance`.

**Family**: `font-sans` / `font-serif` / `font-mono`. Custom via `WindThemeData.fontFamilies`: `font-{customKey}`. Arbitrary: `font-[CustomName]`.

---

## 11. Transitions + animations

Transition:

| Token | Effect |
|:---|:---|
| `duration-{75|100|150|200|300|500|700|1000}` | Theme preset (ms) |
| `duration-[500ms]` | Arbitrary |
| `duration-*` on a `WImage` | Fades the loaded image in, over its `placeholder` when it has one |
| `ease-linear` / `ease-in` / `ease-out` / `ease-in-out` | Curve |

**Note**: bare `transition` / `transition-all` / `transition-colors` / `transition-opacity` / `transition-transform` tokens are documented but not wired in the parser regex. Pair `duration-N` + `ease-*` to enable transitions on `opacity`, `color`, and `decoration` changes. Wind widgets internally consume `transitionDuration` for `AnimatedOpacity` and similar.

**Reduced motion** is automatic (Android's animator setting, iOS Reduce Motion): `duration-*` applies size, padding, colour and `scale-*` at once and keeps only the `opacity-*` and `grayscale` fades (Flutter cuts it to a twentieth under Android's setting); the fade-in of a `WImage` is not kept, the image shows at once; `animate-ping` and `animate-bounce` stand still, `animate-spin` and `animate-pulse` keep running.

Animation (all infinite loops):

| Token | Effect |
|:---|:---|
| `animate-spin` | 360° rotation |
| `animate-pulse` | Opacity fade in/out |
| `animate-bounce` | Vertical bounce |
| `animate-ping` | Scale + fade ripple |
| `animate-none` | Reset |

For one-shot or state-driven animations, reach for Flutter's `AnimatedContainer` / `AnimatedOpacity` / `AnimatedSwitcher` directly.

---

## 12. SVG

For `WSvg(src:)` / `WSvg.string(...)`:

| Token | Effect |
|:---|:---|
| `fill-{family}-{shade}` / `fill-[#hex]` / `fill-{family}-{shade}/{N}` | Apply `ColorFilter(mode: srcIn)` to recolour |
| `fill-none` | Transparent fill |
| `fill-current` | Inherit from `DefaultTextStyle.color` |
| `stroke-{family}-{shade}` / `stroke-[#hex]` / `stroke-{family}-{shade}/{N}` | Stroke colour |
| `stroke-none` / `stroke-current` | As above |
| `preserve-colors` | Disable all colour filtering; render embedded colours unchanged. Use for QR codes, multi-colour logos, illustrations. |

`stroke-N` width tokens are reserved but not yet implemented.

For sizing: `w-N` / `h-N` work on `WSvg` and apply via the underlying `SvgPicture`.

---

## 13. Debug token

| Token | Effect |
|:---|:---|
| `debug` | Sets `WindStyle.debug = true`. Triggers `WindLogger` to log the resolved composition tree + final styles + build time (µs) via `debugPrint`. Visual debug borders are not drawn. |

Remove before production. The debug bridge for external tooling (tapir) uses `Wind.installDebugResolver()` instead; see `debug.md`.

---

## 14. Prefixes

All prefixes stack freely with `:`. Prefix order is arbitrary; all stacked prefixes must match for the class to apply.

**Responsive (mobile-first, min-width):**

| Prefix | Default width |
|:---|:---|
| `sm:` | ≥ 640 px |
| `md:` | ≥ 768 px |
| `lg:` | ≥ 1024 px |
| `xl:` | ≥ 1280 px |
| `2xl:` | ≥ 1536 px |

Custom breakpoints via `WindThemeData.screens`: `{'tablet': 900}` enables `tablet:` prefix.

**Dark mode:** `dark:` activates when `WindThemeData.brightness == Brightness.dark`.

**Platform:** `ios:` `android:` `macos:` `windows:` `linux:` `web:` (specific platform). `mobile:` (true on iOS or Android). **Form factor:** `tv:` (true when `WindThemeData.television` is set by the app, or when a widget passes a `tv` state). A theme `screens` entry named `tv` is a breakpoint: with `television` off `tv:` reads as that breakpoint, with it on `tv:` applies at every width and the breakpoint is ignored. The breakpoint also outranks a `tv` state: with `television` off, `states: {'tv'}` does not turn `tv:` on below that width. **Text size:** `large-text:` (true when the system text size grows 14 px text by `WindThemeData.largeTextScale`, default 1.3, or more, or when a widget passes a `large-text` state). A theme `screens` entry named `large-text` stays a breakpoint and outranks both.

**State (built-in):** `hover:` `focus:` `disabled:`, resolved from the anchor and the widget's own `disabled` prop. **State (widget-supplied):** `loading:` (`WButton`), `checked:` (`WCheckbox`, `WSwitch`) and `error:` (`WForm*`) arrive through the widget's `states`, not the context.

**State (custom):** `selected:` `highlighted:` `new:` `pressed:` `expanded:`, or any string. Pass via `states: Set<String>?`. No registration required.

Not supported as prefixes:
- `group-hover:` / `peer-focus:` / `first:` / `last:` / `odd:` / `even:` / `before:` / `after:` / `focus-within:` / `focus-visible:`
- `@container` / `@sm:` (container queries), viewport-only

---

## 15. Arbitrary values

Bracket syntax `[VALUE]` for one-off pixel-exact values where the theme scale does not fit.

| Family | Bracket syntax | Examples |
|:---|:---|:---|
| Padding | `p-[N]` `pt-[N]` `px-[N]` | `p-[18px]`, `pt-[5]`, `px-[3.5]`, `p-[3.55%]` (of the width). `p-[13]` is 13 px, while `p-13` is 52 px. |
| Margin | `m-[N]` `mt-[N]` `mx-[N]` | Same shape. No `%`. No negatives. |
| Gap | `gap-[N]` `gap-x-[N]` `space-y-[N]` | Same shape. |
| Sizing | `w-[N]` `h-[N]` `size-[N]` `min-w-[N]` `max-h-[N]` | `w-[300px]`, `h-[50%]`. `%` works on `w-`, `h-`, `size-` and, on `WDiv` and `WText`, `min-*` / `max-*`. |
| Position offsets | `top-[N]` `left-[N]` `-inset-[N]` | `top-[24px]`, `left-[50%]` (of the `relative` box). Negative prefix `-` works. |
| Aspect ratio | `aspect-[N/M]` | `aspect-[4/3]`, `aspect-[21/9]` |
| Colours | `bg-[#hex]` `text-[#hex]` `border-[#hex]` `shadow-[#hex]` `ring-[#hex]` `fill-[#hex]` `stroke-[#hex]` | 3, 4, 6, or 8 hex digits with `#` |
| Colour opacity | `{token}/{N}` | `bg-red-500/50`, `text-blue-300/75`. N is 0-100. |
| Border width | `border-[N]` | `border-[3px]` |
| Border radius | `rounded-[N]` `rounded-t-[N]` `rounded-tl-[N]` | `rounded-[6px]`, `rounded-[4.5]`. Pixels only. |
| Ring width | not supported | `ring-[3px]` drops silently |
| Ring offset | not supported | `ring-offset-[2px]` has no effect; use `ring-offset-{0,1,2,4,8}` |
| Font size | `text-[N]` / `text-[N]/[M]` | `text-[18px]`, `text-[18px]/[24px]` |
| Font weight | `font-[N]` | `font-[450]` |
| Tracking | `tracking-[Nem]` / `tracking-[Npx]` / `tracking-[N]` (px) | `tracking-[-0.02em]`, `tracking-[1px]` |
| Leading | `leading-[N]` | `leading-[24px]`, `leading-6` |
| Decoration thickness | `decoration-[N]` | `decoration-[3px]` |
| Duration | `duration-[Nms]` | `duration-[450ms]` |
| Z-index | `z-[N]` | `z-[100]`, `z-[-1]` |
| Order | `order-[N]` | `order-[-5]` |
| Opacity | `opacity-[N]` | `opacity-[0.5]` (0-1 decimal) |

Arbitrary values bypass theme lookup (matched before theme resolution). They are pixel-exact; theme keys are nominal.

---

## 16. Cursor (web / desktop)

`cursor-*` sets the mouse cursor over an element via a `MouseRegion` that `WDiv` adds when a cursor token is present. Pointer-only: inert on touch platforms. Last token wins; an unknown `cursor-*` name is a silent no-op.

| Token | Flutter `SystemMouseCursors` |
|:-------|:------------------------------|
| `cursor-auto` / `cursor-default` | `basic` (no "auto" cursor in Flutter) |
| `cursor-pointer` | `click` |
| `cursor-wait` / `cursor-progress` | `wait` / `progress` |
| `cursor-text` / `cursor-vertical-text` | `text` / `verticalText` |
| `cursor-move` / `cursor-all-scroll` | `move` / `allScroll` |
| `cursor-help` / `cursor-context-menu` | `help` / `contextMenu` |
| `cursor-not-allowed` / `cursor-no-drop` | `forbidden` / `noDrop` |
| `cursor-none` | `none` |
| `cursor-cell` / `cursor-crosshair` | `cell` / `precise` |
| `cursor-alias` / `cursor-copy` | `alias` / `copy` |
| `cursor-grab` / `cursor-grabbing` | `grab` / `grabbing` |
| `cursor-zoom-in` / `cursor-zoom-out` | `zoomIn` / `zoomOut` |
| `cursor-col-resize` / `cursor-row-resize` | `resizeColumn` / `resizeRow` |
| `cursor-ew-resize` / `cursor-ns-resize` | `resizeLeftRight` / `resizeUpDown` |
| `cursor-nesw-resize` / `cursor-nwse-resize` | `resizeUpRightDownLeft` / `resizeUpLeftDownRight` |
| `cursor-{n,e,s,w}-resize` | `resize{Up,Right,Down,Left}` |
| `cursor-{ne,nw,se,sw}-resize` | `resize{UpRight,UpLeft,DownRight,DownLeft}` |

On a `WDiv` that also carries `hover:` / `focus:` / `active:` (so it auto-wraps in `WAnchor`, whose `MouseRegion` uses `click` only when the anchor has gesture callbacks, otherwise `basic`), the `cursor-*` `MouseRegion` is deeper in the tree and wins regardless of the anchor's default.

## 17. Tokens that look real but are not wired

If a token from Tailwind v3 / v4 muscle memory does not seem to do anything, it is probably in this list. Wind drops them silently.

**Layout / flex:**
- `flex-nowrap` (default; omit `wrap`)
- `flex-wrap-reverse`
- `place-content-*`, `place-items-stretch`, `place-items-baseline` (unclaimed, so the debug build reports them as unknown; `place-self-*` and `place-items-start|center|end` are wired)
- `flex-shrink-0` / `flex-grow-0` and numeric `shrink-N` / `shrink-[N]` / `grow-N` with N above 0 (only `shrink`, `shrink-0`, `flex-shrink`, `grow`, `grow-0` and `flex-grow` are wired; a weighted loose share is `flex-loose-N`)

(`flex-wrap` is not in this list: it is aliased to `wrap` and resolves, printing a one-time `kDebugMode` hint that points at the canonical `wrap`.)

**Spacing:**
- `ps-N` / `pe-N` / `ms-N` / `me-N` (logical inline-start/end)
- `-m-N` / `-mt-N` etc. (negative margins)
- `m-[10%]` or any `%` for margin or gap (padding takes `%` on `WDiv` and `WText`)

**Sizing:**
- `w-auto` / `h-auto`
- `max-w-none`
- `w-min` / `w-max` / `w-fit`

**Position:**
- `fixed` / `sticky` (parser recognises but no visual effect)

**Border:**
- `border-x` / `border-y` (axis shortcuts not wired; only `border-t` / `border-r` / `border-b` / `border-l` directional, plus bare `border` uniform). Set the two physical sides explicitly.
- `divide-x-N` / `divide-y-N` (use explicit spacing instead)

**Effects:**
- `filter` / `blur-*` / `brightness-*` / `contrast-*` / `hue-rotate-*` / `invert-*` / `saturate-*` / `sepia-*` / `drop-shadow-*` / `backdrop-*` other than `backdrop-blur-*` and `backdrop-saturate-*` / `grayscale-N` steps (`grayscale-[0.5]` exists)
- `mix-blend-*` / `bg-blend-*`

**Interactivity:**
- `pointer-events-none`
- `select-none` / `select-text`
- `scroll-smooth`
- `snap-*` (scroll snap)
- `touch-*`
- `appearance-none`
- `will-change-*`
- `caret-*`
- `accent-*`

**Typography (Wind size cap is 6xl):**
- `text-7xl` / `text-8xl` / `text-9xl`
- `whitespace-pre` / `-pre-line` / `-pre-wrap` / `-break-spaces` (only `whitespace-normal` and `whitespace-nowrap` wired)
- `hyphens-*`
- `indent-*`
- `list-disc` / `list-decimal` / `list-none`
- `align-baseline` / `-top` / `-middle` / `-bottom` (use Flutter `crossAxisAlignment` instead)

**Transitions / animations:**
- Bare `transition` / `transition-all` / `transition-colors` / `transition-opacity` / `transition-transform` (only `duration-*` + `ease-*` wire)
- `delay-N` (unknown family: prints the debug hint)
- `motion-safe:` / `motion-reduce:`

**Transforms:**
- `scale-x-*` / `scale-y-*` (the uniform `scale-N` exists)
- `rotate-N` / `rotate-x-*` / `rotate-y-*`
- `translate-x-N` / `translate-y-[Npx]` lengths, and any `translate-*` on a box that is not `absolute` (the fraction forms on an `absolute` child are wired, section 5)
- `skew-x-*` / `skew-y-*`
- `origin-*`
- `transform-gpu` / `transform-none`
- `perspective-*`

**State variants:**
- `group-*` / `peer-*`
- `first:` / `last:` / `odd:` / `even:` / `first-of-type:` / `empty:` / `open:`
- `before:` / `after:` (no pseudo-elements)
- `selection:` / `placeholder:` / `marker:` / `file:`
- `motion-safe:` / `motion-reduce:` / `print:`
- `focus-within:` / `focus-visible:`

**Container queries:** `@container`, `@sm:`, `@md:`, `@lg:`, `@max-md:`, named containers like `@sm/sidebar:`.

**Important modifier:** `!flex` (v3 prefix), `flex!` (v4 suffix); neither parsed.

**Tailwind CSS-only:**
- `@apply` / `@layer` / `@variant` / `@theme` directives
- `bg-opacity-N` / `text-opacity-N` / `border-opacity-N` (v3 legacy; use `/N` slash modifier)

When a token from this list appears in a className, no error fires; it is dropped, the build continues, and missing styling is the only signal. Audit by hand.

### Recognised as deliberate no-ops (no debug hint)

Everything above is dropped and, when no parser claims its family, named by the one-time `kDebugMode` hint. The tokens below are dropped too, but the parser knows them and stays silent: they exist in Tailwind muscle memory or in Wind's own widget docstrings, so warning about them would train the agent to ignore the hint.

- `transition` / `transition-all` / `transition-colors` / `transition-transform` / `transition-opacity` / `transition-shadow` / `transition-none`
- `antialiased` / `subpixel-antialiased` (font smoothing has no Flutter equivalent)
- `sr-only` / `not-sr-only` (use `Semantics` / `ExcludeSemantics` instead)
- `inline` / `inline-flex` / `inline-block` (inline display has no layout meaning in Flutter; `WBadge` emits `inline-flex` in its default className)

One family is silent for the opposite reason: `object-cover`, `object-contain`, `object-fill`, `object-none`, and `object-scale-down` (fit), plus `object-center`, `object-top`, `object-bottom`, `object-left`, `object-right`, `object-left-top`, `object-left-bottom`, `object-right-top`, and `object-right-bottom` (position), never reach `WindStyle`, but `WImage` reads them straight off the className, so they do change rendering (`object-cover` and `object-center` are the defaults). Write them on `WImage` and nowhere else, unprefixed: a `md:object-top` is not applied.

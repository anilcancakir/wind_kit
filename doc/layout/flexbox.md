# Flexbox & Layout

Utilities for controlling flex containers, direction, alignment, wrapping, and spacing.

- [Basic Usage](#basic-usage)
- [Quick Reference](#quick-reference)
- [Flex Direction](#flex-direction)
- [Reversing Direction](#reversing-direction)
- [Child Order](#child-order)
- [Wrapping](#wrapping)
- [Justify Content](#justify-content)
- [Align Items](#align-items)
- [Align Content](#align-content)
- [Align Self](#align-self)
- [Placing a Single Child](#placing-a-single-child)
- [Placing the Content of a Box](#placing-the-content-of-a-box)
- [Flex, Grow & Shrink](#flex-grow--shrink)
- [Gap & Spacing](#gap--spacing)
- [Overlapping Children](#overlapping-children)
- [Tight Rows](#tight-rows)
- [Responsive Design](#responsive-design)
- [Arbitrary Values](#arbitrary-values)
- [Customizing Theme](#customizing-theme)
- [Flex Children Inside a Scrollable Axis](#flex-and-overflow)
- [Related Documentation](#related-documentation)

<x-preview path="layout/flex_intro" size="md" source="example/lib/pages/layout/flex_intro.dart"></x-preview>

```dart
// Basic flex row
WDiv(className: 'flex gap-4 items-center')

// Vertical column
WDiv(className: 'flex flex-col gap-2')
```

<a name="basic-usage"></a>
## Basic Usage

Flexbox in Wind mirrors CSS Flexbox behaviour but maps to Flutter's `Row` and `Column` widgets. Use `flex` to initialise a flex container, then apply utilities to control direction, alignment, and spacing.

```dart
WDiv(
  className: 'flex flex-col md:flex-row justify-between items-center gap-4 p-6 bg-white',
  children: [
    WText('Logo'),
    WDiv(
      className: 'flex gap-2',
      children: [
        WText('Home'),
        WText('About'),
      ],
    ),
  ],
)
```

<a name="quick-reference"></a>
## Quick Reference

| Class | CSS Equivalent | Flutter Equivalent |
|:------|:---------------|:-------------------|
| `flex` | `display: flex` | `Row` / `Column` |
| `wrap` | `flex-wrap: wrap` | `Wrap` |
| `flex-row` | `flex-direction: row` | `Row()` |
| `flex-col` | `flex-direction: column` | `Column()` |
| `flex-row-reverse` | `flex-direction: row-reverse` | `Row` with the text direction opposite to the ambient one |
| `flex-col-reverse` | `flex-direction: column-reverse` | `Column(verticalDirection: up)` |
| `order-{n}` | `order: {n}` | Stable-sort children before layout |
| `justify-{alignment}` | `justify-content: ...` | `MainAxisAlignment` |
| `items-{alignment}` | `align-items: ...` | `CrossAxisAlignment` |
| `gap-{n}` | `gap: {n}` | `Flex.spacing` (render layer, no widget); a `SizedBox` spacer under `justify-around` / `justify-evenly` only |
| `flex-1` | `flex: 1` | `Expanded()` |
| `flex-stack-tight` | a wrapping row whose first item has `flex: 1; min-width: min-content` | A two-child row that stacks only when tight |
| `shrink-0` | `flex-shrink: 0` | No wrapper: preserves intrinsic size |

<a name="flex-direction"></a>
## Flex Direction

Control the axis of your layout.

<x-preview path="layout/flex_basic" size="md" source="example/lib/pages/layout/flex_basic.dart"></x-preview>

```dart
// Row (Horizontal) - Default for 'flex'
WDiv(className: 'flex flex-row')

// Column (Vertical)
WDiv(className: 'flex flex-col')
```

<a name="reversing-direction"></a>
## Reversing Direction

Use `flex-row-reverse` or `flex-col-reverse` to reverse the main-axis direction. Rather than reversing the children list, Wind flips the axis itself (via `Row.textDirection` / `Column.verticalDirection`), so alignment tokens mirror correctly: `justify-start` anchors to what is now the visual end, matching CSS's `flex-direction: *-reverse`. Cross-axis alignment is unaffected.

```dart
WDiv(
  className: 'flex flex-row-reverse gap-2',
  children: [
    WText('First in code'),
    WText('Last in code'),
  ],
)
// Renders as: [Last in code] [First in code]
```

Responsive prefixes work as expected:

```dart
// Column on mobile, row-reverse on md+
WDiv(className: 'flex flex-col md:flex-row-reverse gap-4')
```

<a name="child-order"></a>
## Child Order

Use `order-*` on individual flex children to override their paint order without changing the source order. The parent flex container stable-sorts children by their resolved `order` value before laying them out; children without `order-*` default to `0`.

| Class | Behaviour |
|:------|:---------|
| `order-0` .. `order-12` | Explicit index (integers only) |
| `order-first` | Placed before everything else (sentinel `-9999`) |
| `order-last` | Placed after everything else (sentinel `9999`) |
| `order-none` | Resets to `0` |
| `order-[n]` | Arbitrary integer (supports negative, e.g. `order-[-3]`) |

```dart
WDiv(
  className: 'flex',
  children: [
    WDiv(className: 'order-3', child: WText('A')),
    WDiv(className: 'order-1', child: WText('B')),
    WDiv(className: 'order-2', child: WText('C')),
  ],
)
// Visual order: B, C, A
```

Responsive reordering is a common use case: swap the layout per breakpoint without duplicating children:

```dart
WDiv(
  className: 'flex flex-col md:flex-row gap-4',
  children: [
    WDiv(className: 'order-2 md:order-1', child: WText('Sidebar')),
    WDiv(className: 'order-1 md:order-2', child: WText('Main content')),
  ],
)
```

When combined with `flex-*-reverse`, children are sorted by `order-*` first; the container then flips the main-axis direction so `justify-*` still applies against the (now reversed) axis.

<a name="wrapping"></a>
## Wrapping

Use `wrap` to create a wrapping layout (Flutter's `Wrap` widget).

> [!WARNING]
> Flutter's `Row` and `Column` do **not** wrap. You must use the `wrap` class instead of `flex` if you want wrapping behaviour.

```dart
// Items wrap to the next line when they run out of space
WDiv(
  className: 'wrap gap-2',
  children: [
    WDiv(className: 'px-2 py-1 bg-gray-200 rounded', child: WText('Tag 1')),
    WDiv(className: 'px-2 py-1 bg-gray-200 rounded', child: WText('Tag 2')),
    // ...
  ],
)
```

<a name="justify-content"></a>
## Justify Content

Controls how children are distributed along the **main axis** (Horizontal for `row`, Vertical for `col`).

| Class | Flutter `MainAxisAlignment` |
|:------|:----------------------------|
| `justify-start` | `start` |
| `justify-end` | `end` |
| `justify-center` | `center` |
| `justify-between` | `spaceBetween` |
| `justify-around` | `spaceAround` |
| `justify-evenly` | `spaceEvenly` |

```dart
WDiv(
  className: 'flex justify-between',
  children: [
    WDiv(className: 'w-10 h-10 bg-red-500'),
    WDiv(className: 'w-10 h-10 bg-blue-500'),
  ],
)
```

> **A child that grows turns the automatic `Flexible` wrap off.** Space distribution wraps each row child in a `Flexible` so it can shrink, mirroring the CSS `flex: 0 1 auto` default. Flutter shares free space equally between flex children, though, so that wrap also hands a share to a sibling that never asked for one: a `justify-between` row holding a `flex-1` title and a 24 px icon split 400 px down the middle, and the title rendered at 200 px with 176 px sitting blank beside the icon. So when any child claims a grow share (`flex-1`, `flex-{n}`, `grow`, `flex-grow`, `flex-auto`, a bare `w-full`, or a raw `Expanded` / `Flexible`), the wrap is skipped and the growing child takes the whole remainder while its siblings keep their content width, which is what CSS `justify-content: space-between` does. There is nothing left to distribute once a child grows, so the wrap was only ever about shrinking. Three exceptions: `overflow-hidden` keeps the wrap unconditionally because that token asks for shrinking on purpose, the shrink-only tokens (`shrink`, `flex-shrink`, `flex-initial`) are not a grow claim, and a PREFIXED grow token (`hover:flex-1`, `md:grow`) is not one either. A child with a prefixed one takes an equal share beside its siblings while the prefix is on, and shrinks like them while it is off; only a `WDiv` whose flex classes are all behind `hover:`, `focus:` or `active:` keeps its content width. An unprefixed token that another class turns off (`flex-1 md:hidden` or `flex-1 md:flex-none` from `md` on) claims nothing either, so its siblings share the row and shrink, a `WIcon`, `WSvg` or `WSpacer` keeping only its own width. The exception is a row that also holds a widget Wind cannot ask for its flex class (one of your own, a `Builder`, a `Spacer`, a `Text`, a `WBreakpoint`), where it still counts. Use an unprefixed `flex-1` when you want the child to own the remainder.

<a name="align-items"></a>
## Align Items

Controls how children are distributed along the **cross axis** (Vertical for `row`, Horizontal for `col`).

| Class | Flutter `CrossAxisAlignment` |
|:------|:-----------------------------|
| `items-start` | `start` |
| `items-end` | `end` |
| `items-center` | `center` |
| `items-baseline` | `baseline` |
| `items-stretch` | `stretch` |

```dart
// Vertically center items in a row
WDiv(className: 'flex items-center h-20')
```

> **Column cross-axis stretch (default and explicit `items-stretch`).** A `flex flex-col` with no explicit `items-*` token, or with an explicit `items-stretch`, stretches each `WDiv`, `WAnchor` (any child), and `WButton` child that does not control its own width to the column width, matching CSS `align-items: stretch`. Explicit `items-stretch` therefore equalises child widths (every eligible child fills the column), closing the asymmetry with `grid ... items-stretch`. For `WAnchor`: when the anchor wraps a `WDiv`, the inner `WDiv`'s className decides (so `WAnchor > WDiv(w-32)` keeps 128 px), and a flex class there excludes it only while the class is on and the column does not scroll; when it wraps a `WText` or raw widget, it stretches under the same condition, so its tap surface fills the column. Left untouched: children with an explicit width (`w-*` / `size-*` / `min-w-*` / `max-w-*` / `w-full`, in any state/breakpoint variant), children with a flex class that is on (`grow`, `flex-grow`, `flex-auto`, `flex-initial`, `shrink`, `flex-shrink`, `flex-N`; one that is off, like `md:flex-1` below `md`, changes nothing), `basis-*` children, absolute children, `WText` leaves aligned to the start, and raw Flutter widgets. A `WText` with `text-center`, `text-right`, `text-end` or `text-justify`, its own, the column's or inherited from above, does stretch (in a right-to-left layout `text-left` does and `text-right` does not), so a one-line sentence aligns in the column's width. `shrink-0` / `flex-none` children still stretch on the cross axis (`flex-shrink` is main-axis only, matching CSS). Add `items-start` / `items-center` / `items-end` to turn stretch off and let children size to content. Rows are never auto-stretched on the cross axis. When the column itself sits in an unbounded-width context (a bare `Row` slot, `UnconstrainedBox`, horizontal scroll), the stretch safely falls back to content-sized children instead of forcing an infinite width.

> **Layout stability: wind's flex is intrinsic-safe.** Flutter's `IntrinsicHeight` and `IntrinsicWidth` perform an intrinsic-dimension pass that reads child sizes mid-layout, and a `LayoutBuilder` on that path asserts `LayoutBuilder does not support returning intrinsic dimensions`. Wind's flex uses no `LayoutBuilder`, and neither does `h-full` since it became the `WindFullHeightBox` render object: column cross-axis stretch is a real render object (`WindCrossStretch`), and `basis-*` resolves against the flex's own extent via a `WindMainExtentProvider` (see `lib/src/widgets/w_div.dart` and `wind_equal_height_row.dart`). So a `flex flex-col` (with or without `basis-*`) renders correctly inside an `items-stretch` grid cell, under an `IntrinsicHeight`/`IntrinsicWidth`, or in a `Table` cell without asserting. For a connector, rail, or divider that must fill the cross axis to match the tallest sibling, prefer a `Stack` with a `Positioned(top: 0, bottom: 0)` line, or use wind's own `items-stretch` column (also intrinsic-free and animation-safe).
>
> ```dart
> // Safe connector pattern: Stack + Positioned, no IntrinsicHeight
> Stack(
>   children: [
>     Row(children: [leftContent, rightContent]),
>     Positioned(
>       top: 0,
>       bottom: 0,
>       left: connectorX,
>       width: 2,
>       child: ColoredBox(color: railColor),
>     ),
>   ],
> )
>
> // Or let wind do the stretch safely:
> WDiv(className: 'flex flex-col items-stretch gap-4')
> ```

<a name="align-content"></a>
## Align Content

Only applicable when using `wrap`. Controls how lines of wrapped content are aligned.

| Class | Flutter `WrapAlignment` |
|:------|:------------------------|
| `align-content-start` | `start` |
| `align-content-end` | `end` |
| `align-content-center` | `center` |
| `align-content-between` | `spaceBetween` |
| `align-content-around` | `spaceAround` |
| `align-content-evenly` | `spaceEvenly` |
| `align-content-stretch` | `start` (Flutter limitation) |

<a name="align-self"></a>
## Align Self

Place an individual flex item on the container's cross axis, overriding its `items-*` setting: vertically in a row, horizontally in a column. The main axis is never touched, as in CSS: the child keeps its place in a `justify-between` or `overflow-hidden` row, in a wrap run and in its `flex-1` share.

| Class | In a row | In a column |
|:------|:---------|:------------|
| `self-start` | top | start |
| `self-center` | middle | middle |
| `self-end` | bottom | end |
| `self-stretch` | fills the height | fills the width |
| `self-auto` | the `items-*` position | the `items-*` position |

The long form `align-self-*` is an alias for each. A `WDiv` flex, wrap or grid tells its children which axis is its main one (`WindSelfPlacementScope`), and a child that carries a `self-*` class places itself on the other axis through `WindSelfAlign`, which passes the main-axis constraints through. In a flex parent `justify-self-*` is ignored, as in CSS, and `place-self-*` acts as its `self-*` half. In a `grid` cell `self-*` places vertically and `justify-self-*` horizontally.

```dart
WDiv(
  className: 'flex flex-col gap-2',
  children: [
    WText('Title'),
    // Keeps its own width at the end of the column instead of stretching
    WButton(
      onTap: save,
      className: 'self-end px-4 py-2 rounded-lg bg-blue-600',
      child: WText('Save', className: 'text-white'),
    ),
  ],
)
```

The cross axis has to be bounded: a row inside a vertical scroll or a column has no height for `self-center`, `self-end` or `self-stretch` to work in, the same limit `items-stretch` has. Give the row a height (`h-*`, `h-full`) or use `items-*` on it.

`self-*`, `justify-self-*` and `place-self-*`, stretch included, also place a `WText` and a `WButton`, and a widget that hands the class to a `WDiv` of its own with no box around it: `WCard`, `WBadge`, `WCheckbox`, a tab of `WTabs`, or a `WDiv` inside a `WAnchor` or an `Expanded`. A box in between takes the child out of the flex: a `self-*` child inside another `WDiv`, a `WButton`, a `SizedBox`, a `Padding`, an `AspectRatio` or a Flutter `Row` or `Column` is placed in that box, as below.

<a name="placing-a-single-child"></a>
## Placing a Single Child

Outside a flex parent or a grid, `justify-self-*` places a `WDiv` horizontally in the slot its parent gives it and `self-*` vertically, so the pair reaches every edge and corner. `place-self-*` sets both at once.

| Class | Horizontal | Vertical |
|:------|:-----------|:---------|
| `justify-self-start` / `-center` / `-end` | start / middle / end | middle |
| `self-start` / `-center` / `-end` | start / middle / end | start / middle / end |
| `self-* justify-self-*` | from `justify-self-*` | from `self-*` |
| `place-self-start` / `-center` / `-end` | start / middle / end | start / middle / end |
| `*-stretch` | fills a bounded width | fills a bounded height |
| `*-auto` | resets the axis, even after `place-self-*` | resets the axis |

```dart
// Flutter: Align(alignment: AlignmentDirectional.centerStart, child: ...)
WDiv(className: 'justify-self-start', child: WText('Left'))

// A badge in the bottom-end corner of its slot
WDiv(className: 'place-self-end', child: badge)

// Vertically centred, pushed to the end
WDiv(className: 'self-center justify-self-end', child: chevron)
```

Start and end follow the text direction. The box keeps its own size and moves, so a decorated box stays as large as its content.

Wind departs from Tailwind in two places: `justify-self-*` works on any box outside a flex parent, where CSS reads it only in a grid, and a lone `self-*` there sets the horizontal axis too, so `self-end` alone lands in the bottom-end corner (it also keeps a lone `self-*` working under a plain Flutter `Row` or `Column`). Add `justify-self-*` to set the horizontal axis on its own, or `justify-self-auto` to leave it alone.

<a name="placing-the-content-of-a-box"></a>
## Placing the Content of a Box

`place-items-*` sets where the content of a `WDiv` sits inside it, as Flutter's `Container.alignment` does. On a `relative` box it is the `Stack.alignment`: the in-flow children move, while `absolute` children still resolve against the whole box.

| Class | Flutter |
|:------|:--------|
| `place-items-start` | `AlignmentDirectional.topStart` |
| `place-items-center` | `AlignmentDirectional.center` |
| `place-items-end` | `AlignmentDirectional.bottomEnd` |

```dart
// Centre the icon in a fixed tile
WDiv(className: 'w-12 h-12 rounded-lg bg-gray-100 dark:bg-gray-800 place-items-center', child: icon)

// Centre the label; the badge still pins to the corner of the whole box
WDiv(
  className: 'relative w-full h-40 place-items-center',
  children: [
    WText('Now playing'),
    WDiv(className: 'absolute top-2 right-2', child: badge),
  ],
)
```

The box needs room to place its content in: a fixed size, `w-full`, or a parent that sizes it. On a flex box use `justify-*` and `items-*`.

On a `grid` each item is placed in its own cell: across its column, and down the height of its row. A grid with no `grid-cols-*` keeps Wind's two columns, except that a single child takes the whole width, so `grid place-items-center` centres it in the box as it does in Tailwind. An `items-stretch` grid and an `overflow-x-scroll` one do not place items per cell. Do not put `place-items-*` behind a state prefix such as `selected:` on a grid whose items hold focus or `State`: the toggle remounts them.

In CSS, `place-items` applies only to a grid; `place-items-stretch`, `place-items-baseline` and `place-content-*` are not implemented, and Wind reports them as unknown classes.

<a name="flex-grow--shrink"></a>
## Flex, Grow & Shrink

Control how individual children resize to fill available space.

| Class | Description |
|:------|:------------|
| `flex-1` | Allow child to grow and fill available space (`Expanded`). |
| `flex-grow` / `grow` | Alias for `flex-1` (Tailwind v3 and v4 names). |
| `grow-0` | Do not grow: child keeps its intrinsic main-axis size. |
| `flex-{n}` | Specific flex factor (e.g., `flex-2`). |
| `flex-loose-{n}` | A loose share of weight `n`: the child may take up to that share of the free space and stays smaller when its content is (`Flexible(flex: n)`). |
| `flex-auto` / `flex-initial` | Both wrap the child in a loose `Flexible`; only `flex-auto` counts as a grow claim. |
| `shrink` | Allow child to shrink if needed (`FlexFit.loose`). |
| `shrink-0` | Preserve intrinsic size: no Flexible wrapper, child keeps its natural dimensions. |
| `flex-none` | CSS `flex: 0 0 auto`: do not grow AND do not shrink. Keeps intrinsic size (same no-shrink path as `shrink-0`). |
| `flex-shrink-0` / `flex-grow-0` | Not wired: dropped silently. Write `shrink-0` or `grow-0`. |
| `shrink-{n}` / `shrink-[{n}]` / `grow-{n}` with `n` above 0 | Not wired: dropped, with a debug message. `shrink-1` and `grow-1` are written `shrink` and `grow`; write another grow factor as `flex-{n}`. Flutter has no shrink factor, see [below](#weighted-loose-shares). |
| `basis-1/2` / `basis-1/3` / `basis-1/4` / `basis-full` | Fractional flex-basis: initial main-axis size (width in a row, height in a column). Approximates CSS `flex-basis`; ignores grow/shrink interplay. |
| `basis-[Npx]` | Fixed flex-basis: a fixed main-axis size in logical pixels (e.g., `basis-[120px]`). |

> **`w-full` on a Row child is treated as `flex-1`.** A `flex flex-row` hands non-flex children an unbounded main-axis width, so a bare `w-full` child would otherwise assert `RenderBox was not laid out`. Wind now wraps such a child in `Expanded`, so `w-full` fills the row exactly like `flex-1`, whether it is listed under `children:` or given as the single `child:`. A `max-w-*` beside it cuts a single `child:` and leaves the rest of the row to `justify-*`. Prefer `flex-1` for clarity; reach for `w-full` only when sharing a className across row and non-row contexts. A prefixed `md:w-full` is not auto-expanded (use `md:flex-1`).

> A later fixed width wins over the fill: `w-full md:w-32` takes the free space on a phone and is 128px from `md`.

<x-preview path="layout/flex_grow" size="md" source="example/lib/pages/layout/flex_grow.dart"></x-preview>

```dart
WDiv(
  className: 'flex',
  children: [
    // Sidebar: Fixed width, won't shrink
    WDiv(className: 'w-16 shrink-0 bg-gray-200'),
    
    // Content: Fills remaining space
    WDiv(
      className: 'flex-1 bg-white p-4',
      child: WText('Main Content'),
    ),
  ],
)
```

### Weighted Loose Shares

`flex-{n}` children always fill their share. Use `flex-loose-{n}` when a child may stay narrower than its share. These two columns split the row 5 to 4 at most:

```dart
WDiv(
  className: 'flex justify-between',
  children: [
    WDiv(className: 'flex-loose-5', child: WText('A long title that wraps in its five ninths')),
    WDiv(className: 'flex-loose-4', child: WText('Short')),
  ],
)
```

- `shrink` and `flex-auto` have a weight of 1, and a later one resets an earlier `flex-loose-{n}`.
- What a child leaves of its share stays empty, or goes to `justify-*`. A sibling does not take it, not even a `flex-1`: Flutter divides the free space by weight once.
- Of `flex-{n}` and `flex-loose-{n}` on one child, the last wins: `flex-1 md:flex-loose-2` is tight below `md` and loose from there.
- Like `shrink`, it is no grow claim, so `justify-*` still wraps its plain siblings, each with a weight of 1.

Tailwind's `shrink-[{n}]` is another thing: its number says how fast an item gives up width, so `shrink-[5]` ends up narrower than `shrink-[4]`. Flutter has no such factor, so Wind drops the class and names `flex-loose-{n}` in the debug message, where a larger number is a larger share.

### Flex Classes Beside State Prefixes

One `WDiv` can take a flex class and a state class (`flex-1 hover:bg-blue-50`): the `Expanded` goes around the anchor the div wraps itself in. The same holds for a `WDiv` or a `WText` with a flex class inside a `WAnchor`, and for `WCheckbox`, `WRadio` and `WSwitch`.

The flex class itself cannot depend on the pointer or the keyboard there. `hover:flex-1`, `focus:flex-1` and `active:flex-1` are ignored on these widgets, because the share would come and go with the state. A breakpoint (`md:flex-1`), `disabled:` and the widget's own `states` (`selected:flex-1`) do apply.

On a direct child of a `flex` `WDiv`, adding or removing the share keeps the content: a text field inside a `flex-1 md:flex-none` box keeps what was typed into it, and so does one beside it. The single `child:` of a `flex` row counts as such a child. A box under a native `Row` or `Column`, inside a widget of your app, as the single `child:` of a `flex-col`, or in a block `WDiv` wraps itself, so there its content is mounted again. So does a direct child with a `GlobalKey`, which keeps its own wrapper to take with it when it moves.

The display class itself is another matter: a box is a `Row` or a `Column` under `flex` and its child alone without it, so a pane that goes from `flex-1` to `hidden md:flex flex-1` mounts its content again. Name the same display on both sides, `flex-1` with `hidden md:block flex-1` or `flex flex-1` with `hidden md:flex flex-1`, and the content stays. `hidden` itself takes the content away below `md`.

<a name="gap--spacing"></a>
## Gap & Spacing

Wind's `gap` utilities add space between flex or grid items without using margin on the children themselves.

| Class | Value (Default) | Description |
|:------|:----------------|:------------|
| `gap-0` | 0px | No gap |
| `gap-1` | 4px | Small gap |
| `gap-2` | 8px | Medium gap |
| `gap-4` | 16px | Large gap |
| `gap-x-{n}` | - | Horizontal gap only |
| `gap-y-{n}` | - | Vertical gap only |

> [!NOTE]
> `space-x-{n}` and `space-y-{n}` are supported as aliases for `gap`, but `gap` is preferred for consistency with Grid.

```dart
// 16px gap horizontally and vertically
WDiv(className: 'flex gap-4')

// 8px horizontal, 16px vertical
WDiv(className: 'flex flex-col gap-x-2 gap-y-4')
```

<a name="overlapping-children"></a>
## Overlapping Children

`-space-x-{n}` in a row and `-space-y-{n}` in a column draw each child after the first over the one before it, later children on top. They take the spacing scale and the arbitrary form (`-space-x-[6px]`), and any prefix (`md:-space-x-2`). This is the way to overlap faces: negative margins are not supported.

<x-preview path="layout/overlap" size="md" source="example/lib/pages/layout/overlap.dart"></x-preview>

```dart
WDiv(
  className: 'flex -space-x-2',
  children: [
    for (final String url in faces)
      WImage(
        src: url,
        className: 'w-10 h-10 rounded-full ring-2 ring-white dark:ring-gray-900',
      ),
  ],
)
```

- The flex is as long as its children less the overlaps, so `justify-*`, a parent that shrinks to it and a sibling after it are right. A tap in an overlap goes to the child on top.
- A right to left row mirrors. `flex-row-reverse` and `order-*` overlap in the order drawn, the later child in that order on top.
- A `hidden` `WDiv`, `WText`, `WCard`, `WBadge`, `WImage`, `WIcon`, `WSvg` or `WSpacer` takes no overlap, under a `WAnchor` too. Any other child that hides what it draws, a widget of your own included, still takes one.
- Keep the class in the string and switch it with a prefix (`md:-space-x-2`, `selected:-space-x-2`). Adding it to the string or taking it out at runtime changes the widget that lays the children out, and they lose their `State`.
- A block `WDiv` overlaps under `-space-y-*` as a `flex-col` does.
- `wrap` and `grid` take no negative spacing: the class is ignored there, with a hint in debug builds.
- There is no `-gap-*`, as in Tailwind.

<a name="tight-rows"></a>
## Tight Rows

`flex-stack-tight` on a two-child `flex-row` lets the first child fill what the second leaves. Once that would be less than the first child's narrowest width (its longest word), the second moves under it and each has the full width.

```dart
WDiv(
  className: 'flex flex-row flex-stack-tight items-center gap-x-4 gap-y-1',
  children: [
    WText('Double cream', className: 'text-gray-900 dark:text-white'),
    WText('1.5 cups, 300 g', className: 'text-gray-500 dark:text-gray-400'),
  ],
)
```

- The second child keeps its widest width, and the first wraps beside it for as long as its longest word fits.
- `gap-x-*` is the room on one line, `gap-y-*` the room once stacked. A negative space class counts as no gap.
- The stacked second child stands at the far end. `flex-stack-tight-start` puts it at the start instead, and `md:flex-stack-tight` puts it back.
- `items-*` places the two on one line. `items-stretch` takes a bounded height, as a row does, and else the height of the taller child.
- `justify-*`, `axis-min` and a child's `flex-*` or `basis-*` class change nothing: the first child always fills.
- While the two share a line, a child's `self-*` class works as in a `flex-row`: `self-start`, `self-center` and `self-end` take a bounded row to its maximum height.
- Stacked, the two are laid out as in a `flex-col`: a list or a scroll view that needs a bound brings its own height (`h-40`).
- It works right to left, with `flex-row-reverse`, in a scroll view and under `IntrinsicHeight`. Where the width is unbounded the two stay on one line.
- Both children keep their `State` when the row changes between one line and two.
- Both children are asked for their intrinsic widths, so neither can hold a `grid`, a percentage padding or a percentage `min-*` / `max-*`, which are built with a `LayoutBuilder`.
- With any other number of children it says so in debug builds and lays out as a plain row. A `flex-col` ignores it.

<a name="responsive-design"></a>
## Responsive Design

Change layout direction or spacing based on screen size. This is extremely powerful for mobile-first designs.

```dart
// Column on mobile, Row on tablet+
WDiv(className: 'flex flex-col md:flex-row gap-4 md:gap-8')
```

<a name="arbitrary-values"></a>
## Arbitrary Values

Need a specific gap or flex value not in the theme? Use bracket notation.

```dart
// Specific 23px gap
WDiv(className: 'flex gap-[23px]')

// Specific pixel gap (rem is not supported, so write px)
WDiv(className: 'flex gap-[24px]')
```

<a name="customizing-theme"></a>
## Customizing Theme

To change the default spacing scale used by `gap`, modify `baseSpacingUnit` or the `containers` map in `WindThemeData`.

```dart
WindThemeData(
  baseSpacingUnit: 8.0, // Now gap-1 = 8px, gap-2 = 16px
)
```

<a name="flex-and-overflow"></a>
## Flex Children Inside a Scrollable Axis

When a flex container's own main axis is scrollable (`flex-row` with `overflow-x-auto|scroll`, or `flex-col` with `overflow-y-auto|scroll`), Flutter's `Expanded`/`Flexible` cannot resolve: the incoming constraint is unbounded. Wind detects this at resolution time and skips the `Expanded`/`Flexible` wrap for direct flex children in that pass, so `flex-N` becomes a no-op while the axis is scrollable.

This enables the common responsive pattern of "scroll on narrow, distribute on wide":

```dart
WDiv(
  className: 'flex flex-row gap-1 overflow-x-auto sm:overflow-visible',
  children: [
    for (final tab in tabs)
      WDiv(className: 'flex-1', child: _tabBtn(tab)),
  ],
)
```

At `base` the row scrolls horizontally and children keep their intrinsic width. At `sm+` the overflow is removed and `flex-1` distributes width equally. Nested non-scrolling flex subtrees under a scrolling ancestor behave normally.

<a name="related-documentation"></a>
## Related Documentation

- [Grid Layout](./grid.md)
- [Display Modes](./display.md)
- [Sizing](../layout/sizing.md)

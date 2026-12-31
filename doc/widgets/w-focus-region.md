# WFocusRegion

A focus group for keyboard and remote navigation that remembers which control was focused last, gives focus back to it when the user returns, and keeps the focused control scrolled into view with room for its focus lift and ring.

- [Basic Usage](#basic-usage)
- [Constructor](#constructor)
- [Props](#props)
- [Focus Memory](#focus-memory)
- [Keeping Memory Across Rebuilds](#keeping-memory-across-rebuilds)
- [A Stop That Comes and Goes](#uncounted)
- [Reveal](#reveal)
- [Reveal Without Memory](#reveal-without-memory)
- [Related Documentation](#related-documentation)

<x-preview path="widgets/w_focus_region_basic" size="lg" source="example/lib/pages/widgets/w_focus_region_basic.dart"></x-preview>

```dart
WFocusRegion(
  restoreId: 'home/continue-row',
  child: SizedBox(
    height: 180,
    child: ListView(
      scrollDirection: Axis.horizontal,
      children: [
        for (final movie in movies)
          WAnchor(
            onTap: () => open(movie),
            child: WDiv(
              className: 'w-32 rounded-lg focus:ring-2 focus:ring-blue-500',
              child: WText(movie.title),
            ),
          ),
      ],
    ),
  ),
)
```

<a name="basic-usage"></a>
## Basic Usage

Wrap each area of a remote-driven screen in its own `WFocusRegion`: the side menu, every horizontal row of cards, the page body. Nothing inside needs a `FocusNode` of its own; any focusable descendant (`WAnchor`, `WButton`, `WInput`) takes part.

```dart
WDiv(
  className: 'flex flex-row',
  children: [
    WFocusRegion(child: SideMenu()),
    Expanded(
      child: WFocusRegion(
        child: WDiv(
          className: 'flex flex-col gap-6',
          children: [
            WFocusRegion(restoreId: 'home/continue', child: continueRow),
            WFocusRegion(restoreId: 'home/trending', child: trendingRow),
          ],
        ),
      ),
    ),
  ],
)
```

Press Right along the first row to its fourth card, Down to the second row, then Up again: focus returns to the fourth card, not to whichever card sits closest to the one you left.

<a name="constructor"></a>
## Constructor

```dart
const WFocusRegion({
  Key? key,
  required Widget child,
  String? restoreId,
  bool reveal = true,
  bool remember = true,
})
```

<a name="props"></a>
## Props

| Prop | Type | Default | Description |
|:-----|:-----|:--------|:------------|
| `child` | `Widget` | **Required** | The subtree whose focusable descendants belong to the region. |
| `restoreId` | `String?` | `null` | Keeps the remembered position in the nearest `PageStorage` under this id, so a new `State` for the region (a tab switch, a rebuilt list) still knows where focus was. Unique within the route. |
| `reveal` | `bool` | `true` | Scrolls a descendant that gains focus fully into view in every enclosing scroll view. The region nearest the descendant decides. |
| `remember` | `bool` | `true` | Remembers the last focused descendant and returns keyboard and remote entry to it. `false` stores nothing, `restoreId` included, and leaves entry to traversal; grouping and `reveal` are unchanged. See [Reveal Without Memory](#reveal-without-memory). |

<a name="focus-memory"></a>
## Focus Memory

Tab finishes the controls of a region before it moves on, in the order the surrounding traversal already uses.

The region remembers the descendant that held focus last. When an arrow key (the D-pad included) or Tab brings focus in from outside the region, and the remembered control can still take focus, focus moves to it instead of to the control traversal picked.

Three kinds of entry are never redirected:

- **A tap or a click.** A tap or a click that focuses a control inside the region leaves focus on that control. A click on a part of the region that takes no focus changes nothing, and the next key press restores as usual.
- **Focus requested from code.** A `requestFocus()` call on a control inside the region (focus the active tab, focus the channel now playing) lands on that control, also when an Enter press or a closing dialog runs it. The one exception is a call your code makes while it handles an arrow or Tab press itself: it reads as that key's move and is redirected.
- **Nothing to restore.** The first visit to a region, or a region whose remembered control is gone with no usable position, lets traversal's choice stand.

When no descendant can take focus the region does nothing.

### Nested regions

Regions nest, and the page in Basic Usage does: the body region holds both rows. When one key press enters several regions at once, the outermost one restores and the regions inside it stand aside. Coming back from the menu, traversal may land in the first row, but the body remembers the card you left in the second row, so focus goes there.

Moving between regions inside one that already has focus restores the inner region: Down from the first row to the second lands on the card the second row remembers, and Up again lands on the first row's card.

<a name="keeping-memory-across-rebuilds"></a>
## Keeping Memory Across Rebuilds

A remembered control that is disposed is never kept alive. Alongside it the region keeps its position: where the control stood among the region's focusable controls, in the order the widget tree lists them. When the control itself is gone (a lazy list disposed it, or the whole region was rebuilt), focus goes to the control at that index, if one exists.

Without a `restoreId` that index lives as long as the region's `State`. With one it is written to the nearest `PageStorage` (each route has one), so a region rebuilt from scratch under the same id still returns to the same place:

```dart
// Each tab builds its row anew, and each row keeps its own place.
WFocusRegion(
  restoreId: 'library/$tab/row',
  child: rowFor(tab),
)
```

Each route owns its storage, so a page popped and pushed again starts empty. To keep the place across that, wrap the region in a `PageStorage` whose bucket your app holds on to. A `restoreId` that changes on a mounted region empties its memory until focus moves again.

A region around a nested `Navigator` (a shell's content area) counts only the top route's controls and never restores to a page a push has covered: the remembered control on a covered page gives way to the index, counted among the visible page's controls. A covered route is told apart by its own scope: one that sits directly under the navigator's focus node and belongs to a route of that navigator that is not current. Any other `FocusScope(skipTraversal: true)` inside the region, a popover's in the navigator's overlay included, skips only itself, as in Flutter's traversal, so its controls are counted and restored as usual.

The index counts the descendants built at that moment. A lazy list that has disposed the items before the remembered one shifts the count, so a long row is best restored with the item it still holds built.

<a name="uncounted"></a>
## A Stop That Comes and Goes

A control that is there on one visit and gone on the next (a promoted card between two others, a notice in a rail) shifts the index of every control after it, so the user comes back one card further on. Wrap it in `WFocusUncounted`:

```dart
WFocusRegion(
  restoreId: 'home/continue-row',
  child: Row(
    children: [
      MovieCard(first),
      if (offer != null) WFocusUncounted(child: OfferCard(offer)),
      for (final movie in rest) MovieCard(movie),
    ],
  ),
)
```

Arrows and Tab reach the control as before, and the region returns to it while it is still mounted. Only the index leaves it out: once the control is gone, or the region was built anew, focus goes to the counted control the user was on last. `child` is its only prop, and outside a region the widget changes nothing.

A flex `WDiv` reads the layout classes of its direct children (`flex-1`, `w-full`, the stretch of a button in a column), and a marker between the two hides them, as any wrapper does. Give the marker a `WDiv` of its own there:

```dart
WDiv(
  className: 'flex flex-col',
  children: [
    HomeButton(),
    WDiv(child: WFocusUncounted(child: OfferButton())),
  ],
)
```

<a name="reveal"></a>
## Reveal

When a descendant gains focus, the region scrolls its box into view in every enclosing scroll view, a horizontal row inside a vertical page included, by the least distance that shows it whole. The box is inflated first by the room a focused control paints outside it:

- **The lift:** `(focusScale - 1) * extent / 2` on each side, per axis, from `WindThemeData.focusScale`.
- **The ring:** the bare `ring` width plus the `ring-offset-2` offset from the theme (3 and 2 by default).

The scroll takes 200 milliseconds on `Curves.easeOutCubic`. After an arrow or Tab, Flutter's traversal policy has already jumped the control to the edge of the view, so the region animates only the room around it. The region scales nothing itself: a `WDiv` with a `focus:` class lifts on its own. Pass `reveal: false` to leave scrolling to the traversal policy; a region around this one does not override it.

Only a control is revealed. While none holds the focus it rests on a `FocusScopeNode`, as when a route opens inside the region, and the page stays where it is. A scope your code focuses is not revealed either, so make a card the user stops on a plain `Focus`. One case still scrolls: a `Navigator` with `requestFocus: false` that mounts while nothing else holds the focus takes it on a node of its own, which is no scope.

<a name="reveal-without-memory"></a>
## Reveal Without Memory

Pass `remember: false` for the reveal alone, as on a desktop page body where Tab should enter where it always does. The region then remembers nothing and stores nothing under `restoreId`, so an arrow or Tab that brings focus in lands on the control traversal picks; the reveal and the traversal group behave as they do with memory on.

```dart
WFocusRegion(
  remember: false,
  child: SingleChildScrollView(child: settingsForm),
)
```

A region inside one that does not remember restores as usual: the outer region stands aside rather than winning as the outermost entered region. Turning `remember` off on a mounted region drops what it remembered, the stored index included.

<a name="related-documentation"></a>
## Related Documentation

- [WAnchor](./w-anchor.md): the focusable building block; its Keyboard and Remote Control section covers activation and traversal stops.
- [WButton](./w-button.md): a pressable surface built on `WAnchor`.
- [WDiv](./w-div.md): draws the focus lift and ring the reveal leaves room for.

# Widget reference

Full constructor surface, every named parameter, every default. Reach for this file when picking a widget, wiring callbacks, or recovering from a "what does this prop do?" stall.

All widgets import from the single barrel:

```dart
import 'package:wind_kit/wind_kit.dart';
```

No sub-barrels.

## Contents

1. [Conventions shared across W-widgets](#1-conventions-shared-across-w-widgets)
2. [Layout: WDiv, WSpacer, WBreakpoint](#2-layout-wdiv-wspacer-wbreakpoint)
3. [Display: WText, WIcon, WImage, WSvg](#3-display-wtext-wicon-wimage-wsvg)
4. [Interactive: WAnchor, WButton, WFocusRegion](#4-interactive-wanchor-wbutton-wfocusregion)
5. [Form (raw): WInput, WCheckbox, WSelect, WDatePicker, WWheelPicker, WCodeInput](#5-form-raw-winput-wcheckbox-wselect-wdatepicker-wwheelpicker-wcodeinput)
6. [Form (FormField): WFormInput, WFormSelect, WFormMultiSelect, WFormCheckbox, WFormDatePicker](#6-form-formfield-wforminput-wformselect-wformmultiselect-wformcheckbox-wformdatepicker)
7. [Keyboard: WKeyboardActions](#7-keyboard-wkeyboardactions)
8. [Animation: WindAnimationWrapper](#8-animation-windanimationwrapper)
9. [Overlay: WPopover, WTooltip](#9-overlay-wpopover-wtooltip)
10. [Structural: WDynamic](#10-structural-wdynamic)
11. [Composed: WBadge, WCard, WSwitch, WRadio, WTabs](#11-composed-wbadge-wcard-wswitch-wradio-wtabs)
12. [Supporting types: SelectOption, DateRange, InputType, WDatePickerMode, PopoverAlignment, WindAnimationType](#12-supporting-types)

---

## 1. Conventions shared across W-widgets

- **`className: String?`**: the styling surface. Every W-widget that renders anything visual accepts it. Triple-quoted multi-line when 3+ concerns.
- **`states: Set<String>?`**: consumer-passed state strings (e.g. `{'selected'}`). Merges with the widget's automatic states (`hover`, `focus`, `loading`, `disabled`, `checked`, `error`).
- **`child` XOR `children`**: for widgets that accept both, the assertion fires at construction. Pass exactly one.
- **Outlined icon convention**: when using `Icons.*`, prefer the `_outlined` variant. `Icons.settings_outlined`, not `Icons.settings`.
- **`semanticLabel` for icon-only controls**: `WButton` / `WAnchor` accept `semanticLabel: String?`. An icon-only button (no text child) is nameless to screen readers and Playwright `getByRole('button', { name })` without it; always set it when the child carries no readable text. When set, the child subtree is excluded from semantics, so the label overrides any child text rather than concatenating with it. Prefer it for icon-only controls; omit it when the child already exposes readable text. The label must not contain the word "button"; the role appends it (`'Close button'` becomes "Close button button").
- **A null `onChanged` means non-interactive**: `WCheckbox`, `WRadio` and `WSwitch` read a null callback exactly like `disabled: true`. No gesture is attached, no tap action reaches assistive technology, semantics report the control as not enabled, and the `disabled:` prefix activates, so a display-only control styled `disabled:opacity-50` renders dimmed. The `checked` / `selected` state is still reported, which is what keeps a read-only control readable. Use it for a summary row. For a tile or row whose own tappable `WAnchor` drives a checkbox, build the box with `WCheckbox.indicator`, which is not disabled (see `WCheckbox` below).
- **Inline colour escape hatches**:
  - `WDiv(backgroundColor: Color)` overrides any `bg-*` / `dark:bg-*`.
  - `WText(foregroundColor: Color)` and `WIcon(foregroundColor: Color)` override any `text-*` / `dark:text-*`.
  - These bypass the parser cache; use them for runtime-dynamic colours (a hex from the API).

---

## 2. Layout: WDiv, WSpacer, WBreakpoint

### `WDiv`

Universal container. Replaces `Container`, `Row`, `Column`, `Wrap`, `Stack`, `SizedBox` for most cases.

```dart
const WDiv({
  Key? key,
  String? className,
  Widget? child,
  List<Widget>? children,           // child XOR children
  WindStyle? style,                 // pre-parsed override (rare)
  Set<String>? states,
  bool scrollPrimary = false,        // pass true alongside `overflow-y-auto` for iOS tap-to-top
  Color? backgroundColor,           // runtime escape hatch; bypasses className
  String? semanticLabel,            // spoken for the whole box, replaces descendant semantics, no button role
  bool excludeSemantics = false,    // drops descendants from semantics; not with semanticLabel
  double? leftFraction,             // absolute only: 0.15 is left-[15%]; for run-time values
  double? topFraction,              // absolute only: the same from the top
})
```

Behaviour:
- Auto-wraps in `WAnchor` when className contains the literal substrings `hover:`, `focus:`, or `active:`.
- A flex class works beside a state class (`flex-1 hover:bg-gray-100`), and under a `WAnchor`: the `Expanded` goes around the anchor. `hover:flex-1`, `focus:flex-1` and `active:flex-1` are ignored there; breakpoints, `disabled:` and the widget's own `states` apply.
- Honours layout tokens (flex, grid, wrap, block), sizing, spacing (padding/margin/gap), positioning, borders, shadows, opacity, transitions, animations.
- Composition pipeline (innermost → outermost): aspect ratio → opacity → animation → box (`Align` → `Padding` inset by the border → `DecoratedBox` → `ConstrainedBox`, the primitives `Container` would build, without the `Container`; `AnimatedContainer` under `duration-*`) → scroll/clip → outer sizing → fractional sizing → margin → alignment → flex/expanded.
- `scrollPrimary: true` only applies when className contains `overflow-y-auto`, `overflow-y-scroll`, `overflow-x-auto`, `overflow-x-scroll`, or `overflow-scroll`.
- `flex-*` classes skip the Expanded wrap when the main axis is scrollable, through an internal scope (`WindFlexOverflowScope`, not exported by the barrel, so an app cannot reference it). This is invisible to consumers and prevents unbounded-constraint assertions.

### `WSpacer`

Lightweight container that reads only `w-N` / `h-N` and `hidden` (`h-4 md:hidden` is nothing from `md` on). Everything else is ignored.

```dart
const WSpacer({
  Key? key,
  String? className,
})
```

Use for explicit gaps inside non-flex contexts. Inside `flex` / `wrap` / `grid`, prefer `gap-N` on the parent.

### `WBreakpoint`

Per-breakpoint `WidgetBuilder` map. Escape hatch when className prefixes are not enough.

```dart
const WBreakpoint({
  Key? key,
  required WidgetBuilder base,           // required fallback
  WidgetBuilder? sm,
  WidgetBuilder? md,
  WidgetBuilder? lg,
  WidgetBuilder? xl,
  WidgetBuilder? xxl,                    // theme key '2xl'
  Map<String, WidgetBuilder>? custom,    // custom theme breakpoints
})
```

Resolves in descending breakpoint order; picks the highest defined builder whose breakpoint ≤ active breakpoint. Falls back to `base`. Custom breakpoints (theme-defined) coexist naturally with built-ins.

```dart
WBreakpoint(
  base: (_) => const MobileLayout(),
  md: (_) => const TabletLayout(),
  lg: (_) => const DesktopLayout(),
)
```

---

## 3. Display: WText, WIcon, WImage, WSvg

### `WText`

Typography only. No `child` / `children`.

```dart
const WText(
  String data,                       // required positional
  {
    Key? key,
    String? className,
    WindStyle? style,
    TextStyle? textStyle,             // merges with parsed style; className wins
    bool selectable = false,
    Set<String>? states,
    Color? foregroundColor,           // runtime escape hatch
    String? semanticsLabel,           // spoken in place of the visible text
  },
)
```

Behaviour:
- Renders `Text(data)` or `SelectableText(data)` based on `selectable`.
- Honours typography tokens, colour, alignment, transforms, decoration, padding, margin, flex-sizing.
- Width: `w-N`, `max-w-*`, and `w-full` / `w-1/2` as a share of a bounded parent, so `w-full text-center` centres in an `items-start` column. The last of a fixed width and a fraction wins. An unbounded parent (raw `Row`, horizontal scroll) leaves the content width, with no error. In a `flex flex-row`, `w-full` takes the free space but `w-1/2` and `md:w-full` do nothing (in a `justify-between` or `overflow-hidden` row `w-1/2` is half of the text's equal share): use `basis-1/2`, `flex-1`, `md:flex-1`. `h-full` and height fractions do nothing.
- No animation or opacity at the text level; wrap in `WDiv` for those.
- Text transformation (`uppercase` / `lowercase` / `capitalize`) applied at core level before rendering.

#### `WText.rich` and `WSpan`

One paragraph whose parts carry their own className. `WText.rich(List<WSpan> spans, {...})` takes the named parameters above; `const WSpan(String text, {String? className, VoidCallback? onTap, String? semanticsLabel})` is a value, not a widget: no nesting.

```dart
WText.rich(
  [
    WSpan('Stir for '),
    WSpan('6 minutes', className: 'text-orange-600 dark:text-orange-400 whitespace-nowrap'),
    WSpan(' over low heat.'),
  ],
  className: 'text-lg text-gray-800 dark:text-gray-100',
)
```

- A span merges only what its className sets over the paragraph: colour, size, weight, style, family, decoration, tracking, leading, numeric variants, case transform (`normal-case` turns the paragraph's off) and a solid `bg-*`. Its `text-*` wins over the paragraph's `foregroundColor`.
- Box classes on a span (padding, margin, size, flex, alignment, `truncate`, `line-clamp-N`) are ignored; put them on the `WText`, where they cover the whole paragraph.
- `whitespace-nowrap` keeps a span on one line; write the space to its neighbours in the neighbouring spans. A span longer than the line still breaks, inside a word.
- `hidden` (with any prefix) drops the span, from the semantics too. Without `onTap`, `hover:` needs an anchor around the text, as on any `WText`.
- `data` is the text of all spans joined. `semanticsLabel` on the `WText` replaces the whole paragraph, links included; on a span it replaces that span's words.
- `onTap` makes the span a link: click cursor, link semantics with its own tap action, `hover:` / `active:` from the pointer on its own words (off in a `selectable` text). Style it as a link yourself. `WText` owns the recognizer: never drop to `Text.rich` with a `TapGestureRecognizer`, and a closure written in `build` is fine. Give links with the same words different `semanticsLabel`s: a list that changes during a press finds a link again by its words and label. While the number of spans stays the same, a link whose words change in place keeps the press, so a countdown stays tappable.
- A link in a text takes no keyboard focus (a Flutter limit; `focus:` does not follow it). Add a `WButton` or a tappable `WAnchor` for the same target where keyboard access matters. Inside a tappable `WAnchor` a screen reader can activate only the anchor.

### `WIcon`

Material icon. Use `_outlined` variants by convention.

```dart
const WIcon(
  IconData icon,                    // required positional
  {
    Key? key,
    String? className,
    Set<String>? states,
    Color? foregroundColor,           // runtime escape hatch
    String? semanticLabel,
    TextDirection? textDirection,
  },
)
```

Resolution:
- Size: `styles.width ?? styles.height ?? styles.fontSize ?? inheritedSize`. Inherits from `DefaultTextStyle`.
- Colour: `foregroundColor ?? styles.color ?? inheritedColor` (the inherited colour also comes from `DefaultTextStyle`). `foregroundColor` overrides any `text-*` / `dark:text-*`; use it for a runtime value, not for a design token.
- Animation: wraps in `WindAnimationWrapper` when className contains `animate-*`.
- Opacity: `AnimatedOpacity` when both `opacity-*` and `duration-*` are present; otherwise plain `Opacity`.
- `hidden` (with any prefix, `md:hidden`) draws nothing and takes no room.

### `WImage`

Network, asset, or `ImageProvider` source.

```dart
const WImage({
  Key? key,
  String? src,                                       // URL or 'asset://path'
  ImageProvider? image,                              // takes precedence over `src`
  String? alt,
  String? className,
  Set<String>? states,
  Widget? placeholder,
  ImageErrorBuilder? errorBuilder,                   // (context, error, stack) => Widget
  ImageLoadingBuilder? loadingBuilder,
  ImageFrameBuilder? frameBuilder,
  VoidCallback? onLoaded,
  void Function(Object error, StackTrace? stackTrace)? onError,
})
```

Assertion: `src != null || image != null`.

Source dispatch:
- `image: ImageProvider` wins (precedence over `src`).
- `src: 'asset://path/to/asset.png'` → `AssetImage('path/to/asset.png')` (prefix stripped).
- `src: 'https://...'` → `NetworkImage(src)`.

Loading (the same on every source):
- `placeholder` shows until the first frame. A `loadingBuilder` or `frameBuilder` takes its place.
- `duration-*` (plus optional `ease-*`) fades the image in over the placeholder, which stays beneath until the fade ends. It also works without a placeholder; without `duration-*` the image swaps at once.
- An already loaded image, `MediaQuery.disableAnimations`, iOS Reduce Motion and a `TickerMode` that is off cut in.
- Until the first frame the placeholder takes the taps; after it the image does.
- Placeholder and image share one box; size the `WImage` (`w-*` `h-*` or a sized parent) so nothing moves when the image arrives.
- Semantics: the placeholder's until the first frame, then the image's `alt`. Never both.
- `frameBuilder` is Flutter's `Image.frameBuilder`; with it Wind draws no placeholder and no fade.
- `onLoaded` / `onError` run once per load after the frame (safe to `setState`), synchronously loaded images included. A new source reports again, and so does `Image`'s own retry of a failed load. `onError` does not handle the error: without `errorBuilder` Flutter still reports it (debug builds draw its error box; release and profile builds keep the placeholder).
- A custom `ImageProvider` with no `==` that is its own cache key goes in a field: built inline it loads again on every rebuild, and `setState` in `onLoaded` loops.

Tokens consumed:
- `object-cover` (default) / `object-contain` / `object-fill` / `object-none` / `object-scale-down` → `BoxFit`
- `object-center` (default) / `object-top` / `object-bottom` / `object-left` / `object-right` / `object-left-top` / `object-left-bottom` / `object-right-top` / `object-right-bottom` → the image's `Alignment`, so `object-cover object-top` keeps the upper part of a backdrop in a short wide banner. Read off the raw className like `object-*` fit: first match wins, a prefixed form (`md:object-top`) is not applied
- `aspect-*` → `AspectRatio` wrapping
- `rounded-*` → `ClipRRect`
- `border-*` → `Container` decoration (`shadow-*` is not applied)
- `w-*` / `h-*` → outer `SizedBox`
- `w-full` / `h-full` / `w-1/2` / `h-1/2` → a fraction of a bounded axis, cut by the `min-*` / `max-*` of that axis (`w-full max-w-sm`; a limit on an axis without a resolved fraction does nothing); an unbounded axis follows the image's aspect ratio when the other axis is set, so in a `flex-col` write `w-full h-30`, or a small logo grows to the column's width and can overflow; and a `Row` gives a non-flex child an unbounded width, so under `flex` pass it through `children:` or size the parent with `place-items-center`
- `opacity-*` → `Opacity`
- `grayscale` → one filter around the image, its placeholder and its error builder
- `duration-*` / `ease-*` → the fade-in of the first frame
- `hidden` (`hidden md:block`) → `SizedBox.shrink()`; the image is not loaded while hidden

### `WSvg`

Two constructors: asset path or raw SVG string. `hidden` (`hidden md:block`) draws nothing and takes no room.

```dart
const WSvg({
  Key? key,
  required String src,                // asset path
  String? className,
  Set<String>? states,
  String? semanticsLabel,
})

const WSvg.string(
  String svg, {                       // raw SVG markup, positional
  Key? key,
  String? className,
  Set<String>? states,
  String? semanticsLabel,
})
```

Colour resolution priority:
1. `stroke-*` token (outlined-icon use case)
2. `fill-*` token
3. `text-*` token (fallback)
4. Inherited from `DefaultTextStyle`

Apply via `ColorFilter.mode(color, BlendMode.srcIn)`. The `preserve-colors` token disables the filter entirely for multi-colour SVGs (QR codes, logos). `grayscale` applies after the tint.

---

## 4. Interactive: WAnchor, WButton, WFocusRegion

### `WAnchor`

Low-level state propagator. Tracks hover, focus and press; provides `WindAnchorStateProvider` to descendants. Emits `Semantics(button: true)` for accessibility / E2E **when it carries a gesture, or when `semanticLabel`, `selected`, `toggled`, `checked` or `expanded` is set**. A gestureless, unlabelled anchor (what `WDiv` auto-wraps into for `hover:` / `focus:` / `active:`) publishes no node of its own, so a hoverable card announces as its content instead of as a button with no tap action behind it. An explicit `semanticLabel` always publishes the node, which is how a disabled control still reports that it exists and is unavailable; set it on a control, never on decoration.

```dart
const WAnchor({
  Key? key,
  required Widget child,
  VoidCallback? onTap,
  VoidCallback? onLongPress,
  VoidCallback? onDoubleTap,
  bool isDisabled = false,
  Set<String>? states,
  MouseCursor? mouseCursor,           // click with gestures, basic when disabled, MouseCursor.defer with none
  String? semanticLabel,              // accessible name for icon-only anchors (no child text for Semantics to absorb)
  bool? selected,                     // these four: the state read on the control's own node; no class turns on (that is `states`)
  bool? toggled,                      // not together with checked (asserts)
  bool? checked,
  bool? expanded,
  bool trackFocus = true,             // gestureless only: false drops the Focus node (WDiv passes false without focus:)
  FocusNode? focusNode,               // caller-owned, never disposed by the anchor; installs Focus even when gestureless
  bool autofocus = false,             // takes focus on the first frame when nothing in scope has it
})
```

Three accessibility paths, checked in this order:

1. `semanticLabel != null`: `Semantics(button: true, enabled: !isDisabled, label: semanticLabel, onTap/onLongPress lifted, excludeSemantics: true)` → the rest below. The label replaces the child subtree rather than concatenating with it, and the node is published whether or not a gesture exists. The node also carries `focusable`, `focused` (the anchor's primary focus) and the focus action, lifted from the excluded `Focus`, so Flutter web gives it a `tabindex` and Tab reaches it. A disabled anchor, one that installs no `Focus`, and one under an ancestor with `descendantsAreFocusable: false` (the node's effective `canRequestFocus`, read on each rebuild or focus event, as `Focus` does) are not focusable. The focus action is not exposed on iOS; the node still reports its focus state there.
2. No label, no gesture and no stated `selected` / `toggled` / `checked` / `expanded`: no node of its own.
3. No label, with a gesture or a stated one of those four: `MergeSemantics` → `Semantics(button: true, enabled: !isDisabled, ...)` → the rest below.

A labelled control is a node of its own, so a text beside it is read apart. It gives that up, and folds upwards, for an annotation directly around it (`Semantics(selected: x, child: WAnchor(semanticLabel: ...))`) and for a `selected` / `toggled` / `checked` / `expanded` annotation around its row. Prefer the properties over such a wrapper: they keep the text beside the control apart, and they are the only form that works on an unlabelled anchor and on one that is the cached `child` of a builder. `WTooltip` keeps the control's node; Flutter's `Tooltip` folds the text beside it in.

The rest, in all three: `MouseRegion(onEnter/onExit)` → `WindAnchorStateProvider` (broadcasts hover/focus/press/disabled state) → optional `GestureDetector` and `Actions` (both only if any callback is non-null) → `Focus` (with a gesture, or when `trackFocus` is true, or when `focusNode` / `autofocus` is given) → `child`.

State tracking:
- Hover: `MouseRegion.onEnter` / `onExit` set `_isHovering`; calls `setState` only on change.
- Focus: `FocusNode` listener reads `hasFocus` and calls `setState` on change.
- Press: the tap recognizer's down, up and cancel set `_isPressed` (`WindAnchorState.isPressed`, the `active:` prefix), and a long press keeps it on until the finger lifts. An anchor with only `onLongPress` tracks the press through that recognizer and adds no tap recognizer, which would take the tap of the row around it. `onDoubleTap` alone tracks none. The press starts after a 100 ms wait while another gesture could win: a scroll view, `onLongPress` or `onDoubleTap` beside `onTap`, a tappable anchor around it. `onDoubleTap` keeps it up to 300 ms past the release. A press rebuilds only widgets whose className (aliases expanded) contains `active:`. Key and remote activation set no press.

Keyboard and remote activation:
- `Actions` maps `ActivateIntent` and `ButtonActivateIntent` to `onTap`, and is installed only when `onTap != null`, with an empty map while disabled, so disabling never remounts the child. `WidgetsApp` raises those intents for `Enter`, `Space`, numpad `Enter`, gamepad A and `select` (the Android TV D-pad centre, the Apple TV remote click), so `WAnchor` binds no key itself and inherits whatever the platform adds. Only `onTap` is bound: `ActivateIntent` is the primary action and there is no second key for `onLongPress` / `onDoubleTap`.
- The install gate is narrower than `hasGestures` on purpose. A `CallbackAction` is always enabled and `ShortcutManager` reports a key handled for any enabled action, so an always-installed map made a long-press-only or disabled anchor swallow the activation key belonging to its parent, and on web beat `Space`'s `PrioritizedIntents([ActivateIntent, ScrollIntent])` race so the page stopped scrolling. An early return inside the callback does not fix that: the action still reports enabled.
- `Focus` is installed only when the anchor has a gesture, `trackFocus` is true, or a `focusNode` or `autofocus` is given (a given node is the caller's: the anchor listens to it and never disposes it, and `focus:` classes follow it). `WDiv` passes `trackFocus: className.contains('focus:')`, so a hover-only or active-only div has no node, is no Tab or D-pad stop, and publishes no `focusable` semantics. The provider and `MouseRegion` stay unconditional: every parse reads the provider, and hover needs the region. It also publishes no focus-within to its children: a `focus:` label beside a `WInput` under a hover-only row stays unlit, so give the row any `focus:` class when a sibling has to light.
- `canRequestFocus: !isDisabled && (hasGestures || no ancestor anchor state || focusNode or autofocus given)`. A gestureless `WAnchor` under another anchor, with no `focusNode` and no `autofocus`, is a styling wrapper, not a traversal stop, so one control costs one press of the remote; given either, it requests focus like any control. Standalone (nothing to inherit from) it keeps its node, because that is how a consumer styles a custom control.
- A gestureless wrapper inherits the ancestor's `hasPrimaryFocus`, `isPressed` and `isDisabled`, not its `isFocused`, and it republishes `hasPrimaryFocus` with the inherited value ORed in so the signal chains: a wrapper's own node holds primary focus only when the caller requests it through a `focusNode` or `autofocus`, so stopping at it left a ring two wrappers deep dark, and any `hover:` / `active:` class on an intermediate div creates that second wrapper. `WindAnchorState.isFocused` is focus-within (it comes from `FocusNode.hasFocus`, true for an ancestor of the real holder), so inheriting it lit the ring on every wrapper under a tappable card while the user typed in a field inside that card, including wrappers sitting beside the field. The container case still works without inheritance: a ring-styled `WDiv` wrapping a `WInput` lights through its own node. `isHovering` is never inherited: hover is a pointer position and sibling divs inside one anchor highlight independently.

### `WButton`

Pressable surface with built-in loading state. Always wraps in `WAnchor`. Disabled or loading: callbacks never fire, but the button stays in the Semantics tree as a button with `enabled: false`.

```dart
const WButton({
  Key? key,
  required Widget child,
  VoidCallback? onTap,
  VoidCallback? onLongPress,
  VoidCallback? onDoubleTap,
  bool isLoading = false,            // injects `loading:` state, blocks taps
  bool disabled = false,             // injects `disabled:` state, blocks taps
  String? className,
  String? loadingText,               // shown next to spinner
  Widget? loadingWidget,             // overrides default CircularProgressIndicator
  double loadingSize = 16,
  Color? loadingColor,               // explicit override; otherwise contrast-detected
  Set<String>? states,
  String? semanticLabel,             // accessible name for icon-only buttons (no child text for Semantics to absorb)
  bool? selected,                    // these four as on WAnchor: the state read on the button's node
  bool? toggled,
  bool? checked,
  bool? expanded,
  FocusNode? focusNode,              // caller-owned, never disposed by the button; forwarded to WAnchor
  bool autofocus = false,            // takes focus on mount only when nothing in scope is focused; forwarded to WAnchor
})
```

Loading state mechanics:
- `isLoading: true` paints a default 16×16 `CircularProgressIndicator` (2 px stroke) plus an optional non-blank `loadingText` in a flex row instead of the child. A `loadingWidget` replaces both: the default spinner and `loadingText` are not rendered.
- A loading button keeps its accessible name: `semanticLabel`, else the rendered `loadingText` (non-blank, with no `loadingWidget`), else the child's own text. In the last case the child stays mounted but unpainted (`Opacity(0, alwaysIncludeSemantics: true)` in a `Stack` beside the spinner, under `ExcludeFocus` so nothing in it takes keyboard focus), so the layout is unchanged and `find.text` still matches it. Text inside a `loadingWidget` joins the child's text in that name ("Working" and "Save" both read), so pass a `semanticLabel` when the two would read badly together. It stays a button node with `enabled: false`.
- A disabled or loading button cannot take focus, so a keyboard user holding focus on it when loading starts loses it.
- All taps are absorbed via `AbsorbPointer` when loading.
- Spinner colour resolution chain: explicit `loadingColor` → `styles.color` (from `text-*`, skipped when fully transparent, because `text-transparent` hides the label, not the spinner) → contrast colour (W3C relative-luminance against background) → white fallback.

Label alignment:
- `justify-center` centres the child on both axes.
- Without `justify-center`, `items-center` / `items-end` align it on the cross axis only (vertical for a row, horizontal under `flex-col`) and keep it at the start of the main axis, so `inline-flex items-center px-4 h-14` paints its label vertically centred. The button keeps its content size unless a width or height is set.
- Only the cross axis is loosened: the main axis passes its constraints through, so a `w-full` (or parent-tightened) button still gives a `text-center` child its full width and centres it.
- No `items-*`, `items-start`, `items-stretch` or `items-baseline` leave the label at the top start.
- `place-items-start` / `-center` / `-end` place the label on both axes, after `justify-center` and before `items-*`.

Placement of the button itself: `self-*`, `justify-self-*` and `place-self-*` (stretch included) move the button in its slot outside its anchor, so the tap target, hover region and focus rect stay the button's own box. `self-start` in a `flex flex-col` keeps the button at its content width at the start instead of the column width; `self-stretch` fills the cross axis. Aliases expand first, and `loading:` / `disabled:` variants apply; a `hover:` or `focus:` variant does not.

Disabled state:
- `disabled: true` blocks all taps and sets the cursor to `SystemMouseCursors.forbidden`.
- The `disabled:` state prefix activates className branches.

State injection summary:
- `loading`: from `isLoading: true`
- `disabled`: from `disabled: true` on the button's own `className`; a loading button also disables its anchor, so a `WText` or `WIcon` inside it resolves `disabled:` too, while the button itself only gets `loading:`
- `hover` / `focus`: from `WAnchor` automatically

### `WFocusRegion`

Focus group for keyboard and remote navigation over one area (a nav menu, a horizontal card row, a page body). Any focusable descendant takes part; no node of yours is needed.

```dart
const WFocusRegion({
  Key? key,
  required Widget child,
  String? restoreId,                  // keeps the remembered index in the nearest PageStorage across a new State
  bool reveal = true,                 // scrolls a newly focused descendant fully into view
  bool remember = true,               // false: no memory, no restore, nothing stored; reveal unchanged
})
```

Tree: `FocusTraversalGroup` (inherited policy, so Tab finishes the region first) → `Focus(canRequestFocus: false, skipTraversal: true, includeSemantics: false)` with one node the region owns and disposes → `child`. One `FocusManager` listener per region sees every primary focus change; a move inside the region never notifies the region's own node.

Memory:
- Every descendant that gains primary focus is remembered: weakly as the node, and as its index among the region's `traversalDescendants` in widget-tree order (written to `PageStorage` under `restoreId`, namespaced, when the id is set).
- Focus that an arrow (the D-pad included) or Tab brings in from outside is moved to the remembered node when it is still a descendant and can take focus; otherwise to the descendant at the remembered index when that index exists; otherwise traversal's choice stands.
- A touch, a click or a programmatic `requestFocus()` is never redirected, an Enter handler's or a closing dialog's included. One `HardwareKeyboard` handler shared by every mounted region (it consumes nothing) marks an arrow or Tab press, and the mark is cleared right after the focus change that press requested. Exception: a `requestFocus()` your own arrow or Tab handler makes reads as that key's move.
- Nesting: an entered region does not restore when its nearest enclosing `WFocusRegion` was entered by the same change (the previous primary focus is not among that region's descendants). The outermost entered region wins, because every region requests from its own listener and the last request would otherwise be an inner row's. A region that stands aside keeps its own memory. Inside an already-focused outer region, an inner region restores normally (row to row inside a body).
- A changed `restoreId` drops the memory until focus moves again, so a position recorded under one id never applies to another.
- `remember: false` keeps the group and the reveal but remembers nothing, writes nothing to `PageStorage` and never restores: keyboard entry lands where traversal picks (a desktop page body that wants reveal only). Such a region is walked through, never picked, when the outermost entered region is chosen, so a remembering row inside it still restores. Switching it off on a mounted region clears the memory and the stored index.
- Each route owns its `PageStorage`: a page popped and pushed again starts empty unless a `PageStorage` in it names a bucket the app keeps.
- The index counts descendants built at that moment: a lazy list that disposed items before the remembered one shifts it.
- `WFocusUncounted({Key? key, required Widget child})` around a control that comes and goes (a promoted card, a notice) leaves its focusable descendants out of the index. Traversal still reaches them and the region returns to one while it is mounted; once it is gone, or in a new State, the last counted index decides. In a flex `WDiv` wrap it as `WDiv(child: WFocusUncounted(...))` and move the child's layout classes (`flex-1`, `w-full`) to that `WDiv`, because the parent reads them off its direct children only.
- A nested `Navigator` inside the region: a node on a route a push covered (a `FocusScopeNode` with `skipTraversal`, between the node and the region, whose parent is that navigator's `focusNode` and whose `ModalRoute.of` is a non-current route of that navigator) is neither counted nor restored to, so the index and the live node only ever name the top route's controls. Any other `FocusScope(skipTraversal: true)`, a popover's in the navigator's overlay included, skips only itself; its controls count as usual.

Reveal: `RenderObject.showOnScreen` on the focused node's box, which walks every enclosing viewport, with the box inflated per axis by `(focusScale - 1) * extent / 2` plus the theme's bare `ring` width and `ring-offset-2` offset (3 + 2 by default); 200 ms, `Curves.easeOutCubic` (after an arrow or Tab the traversal policy has already jumped to the edge, so only that room animates). The region nearest the focused control decides, so an outer region never overrides an inner `reveal: false`. A `FocusScopeNode` (a route opening inside the region gives its scope the focus) is never revealed. It scales nothing: `WDiv` lifts its own `focus:` box.

---

## 5. Form (raw): WInput, WCheckbox, WSelect, WDatePicker, WWheelPicker, WCodeInput

Use raw variants when:
- The field is standalone (no `Form` ancestor).
- State is managed externally (Riverpod, Bloc, ChangeNotifier).
- Validation is bespoke (handled in the controller, not via `FormState.validate()`).

For multi-field forms with declarative validators, use the `WForm*` family (§6).

### `WInput`

Controlled `TextField`.

```dart
const WInput({
  Key? key,
  String? value,                     // controlled value
  ValueChanged<String>? onChanged,
  ValueChanged<String>? onSubmitted,
  VoidCallback? onEditingComplete,
  VoidCallback? onTap,
  TapRegionCallback? onTapOutside,
  InputType type = InputType.text,   // text|password|email|number|multiline
  String? placeholder,
  String? placeholderClassName,
  String? className,
  Set<String>? states,
  bool enabled = true,
  bool readOnly = false,
  bool autofocus = false,
  TextEditingController? controller, // optional; widget creates internal one if null
  FocusNode? focusNode,              // optional; widget creates internal one if null
  TextInputType? keyboardType,       // replaces the keyboard `type` picks
  bool decimal = true,               // InputType.number only
  bool signed = true,                // InputType.number only
  Brightness? keyboardAppearance,    // iOS; follows Wind's theme brightness when null
  TextInputAction? textInputAction,
  Iterable<String>? autofillHints = const <String>[],
  TextCapitalization textCapitalization = TextCapitalization.none,
  bool autocorrect = true,
  bool enableSuggestions = true,
  int? maxLines,
  int minLines = 1,
  List<TextInputFormatter>? inputFormatters,
  String? decimalSeparator,          // the one decimal mark of InputType.number; '.' when null
  Widget? prefix,                    // left inset follows the content padding, 8 px gap to the text
  Widget? suffix,                    // 8 px gap to the text, right inset follows the content padding
  String? semanticLabel,
})
```

Assertions: pass `value` (controlled) or `controller` (external), never both, and a stated `decimalSeparator` is one character. With `type: InputType.number` and no `inputFormatters`, the default number filter also rejects a digit, `+` or `-` as the separator, and the build asserts. The content padding is 12 px horizontal and 8 px vertical unless the className sets `p-*`. `text-left` / `text-center` / `text-right` / `text-start` / `text-end` align the typed text and the placeholder; without one the field reads from its start edge.

There is no `obscureText` or `maxLength`: `type: InputType.password` obscures, and a length limit is a `LengthLimitingTextInputFormatter` in `inputFormatters`. `type` picks the keyboard unless `keyboardType` states one, which changes the keyboard only, not the formatters. The iOS keyboard takes the brightness Wind's theme is drawing (`keyboardAppearance` overrides it), applied when the keyboard opens.

Keyboard config from `type`:
- `text` → `TextInputType.text`
- `password` → `TextInputType.visiblePassword`, `obscureText: true`
- `email` → `TextInputType.emailAddress`
- `number` → `TextInputType.numberWithOptions(decimal: decimal, signed: signed)`, both `true` by default. iOS opens its punctuation keyboard whenever `signed` is `true`: `signed: false` gives the decimal pad and both `false` the number pad (`TextInputType.number`). The pads have no return key, so `onSubmitted` cannot fire from them: close them with `WKeyboardActions`. The filter follows both (`signed: false` refuses a minus, `decimal: false` a mark). `decimalSeparator` is the one decimal mark the text holds. When it is stated, `.` included, a `.` or `,` typed one at a time becomes it and a longer insert with the other mark is refused; with `null` the field holds a `.` and drops a typed `,`
- `multiline` → `TextInputType.multiline`, allows newlines via Enter

State injection: `focus` (auto when focused) + `disabled` (auto when `!enabled`) + custom states from `states`.

Controller / focusNode ownership:
- External `controller` / `focusNode` not owned (consumer disposes).
- Internal created only when external is null. Disposed on `dispose()`.
- `didUpdateWidget` syncs `value` prop → internal controller text (cursor preserved).

### `WCheckbox`

```dart
const WCheckbox({
  Key? key,
  required bool value,
  ValueChanged<bool>? onChanged,
  String? className,
  String? iconClassName,
  bool disabled = false,
  IconData? checkIcon,               // default Icons.check (MaterialIcons 0xe156)
  Set<String>? states,
})

const WCheckbox.indicator({          // same props minus onChanged
  Key? key,
  required bool value,
  String? className,
  String? iconClassName,
  bool disabled = false,
  IconData? checkIcon,
  Set<String>? states,
})
```

State injection: `checked` (when `value: true`) + `disabled` (from `disabled: true` or a null `onChanged`, see section 1) + custom states.

`WCheckbox.indicator` is the box of a control whose enclosing tappable `WAnchor` owns focus, Enter / Space and the tap (a box + label row). Its anchor has no focus node and no gesture, so it is never a stop and publishes no tap action; it inherits the enclosing anchor's primary focus and disabled state, so `focus:` / `disabled:` classes on the box light from the row, and the row's focus rect (box + label) is what directional traversal and reveal measure. Not the same as `onChanged: null`: it reports enabled and keeps `disabled:` off unless `disabled: true` or the row is disabled. `WFormCheckbox`'s labelled row uses it.

Default className (your `className` is appended after it, so a token you pass wins over the same family here):
```
w-5 h-5 rounded border border-gray-300 items-center justify-center
error:border-red-500 checked:bg-primary checked:border-transparent
```

`checked:bg-primary` reads the `primary` colour family, which the default theme seeds with the blue swatch. Override it with `colors: {'primary': ...}` on `WindThemeData` to recolour every checked box, or pass your own `checked:bg-*` in `className` for one box.

No `semanticLabel` prop: the widget publishes one node carrying the `checked` state and no name, since the check glyph is its only child. A sibling `WText` is a visible label, not a semantic one. Wrap the pair in `MergeSemantics` for a single named node: `MergeSemantics(child: WDiv(className: 'flex flex-row items-center gap-3', children: [WCheckbox(...), WText('Accept terms')]))`.

### `WSelect<T>`

Dropdown with single or multi-select, search, async search, tagging, pagination. `focus:` applies while open and on keyboard focus of the trigger (not while disabled).

```dart
const WSelect({
  Key? key,
  // Single-select mode:
  T? value,
  ValueChanged<T>? onChange,
  // Multi-select mode:
  bool isMulti = false,
  List<T>? values,
  ValueChanged<List<T>>? onMultiChange,
  // Required:
  required List<SelectOption<T>> options,
  // Search:
  bool searchable = false,
  Future<List<SelectOption<T>>> Function(String query)? onSearch,
  String searchPlaceholder = 'Search...',
  // Tagging / create new:
  Future<SelectOption<T>> Function(String query)? onCreateOption,
  CreateOptionBuilder? createOptionBuilder,
  // Pagination:
  Future<List<SelectOption<T>>> Function()? onLoadMore,
  bool hasMore = false,
  VoidCallback? onOpen,
  // Styling:
  String? className,                 // trigger container
  String? menuClassName,             // dropdown overlay
  Set<String>? states,
  double maxMenuHeight = 300,
  double? menuWidth,                 // defaults to trigger width
  bool disabled = false,
  String placeholder = 'Select an option',
  // Builders:
  SelectTriggerBuilder<T>? triggerBuilder,
  MultiSelectTriggerBuilder<T>? multiTriggerBuilder,
  SelectItemBuilder<T>? itemBuilder,
  SelectedChipBuilder<T>? selectedChipBuilder,
  EmptyStateBuilder? emptyBuilder,
  LoadingBuilder? loadingBuilder,
})
```

Behaviour:
- `OverlayPortal` + `CompositedTransformFollower` for positioning.
- Auto-flips upward when space below trigger < `maxMenuHeight` and triggerY > spaceBelow.
- "Window" in the placement rules of `WSelect` and `WPopover` means the `Overlay` the menu opens in, so a nested `Overlay` or navigator bounds it. A scaling ancestor does not move the menu.
- Multi-select keeps menu open after each selection; default chips use `bg-primary-100 rounded px-2 py-0.5`.
- Search: async `onSearch` runs filtering remotely; without it, local `contains`-based filter.
- Pagination: scroll listener triggers `onLoadMore` at 50 px from bottom when `hasMore: true`.
- Opening the menu clears the search and puts the visible list back to `options`, so rows fetched through `onLoadMore` are gone. `onOpen` fires there: a paginating caller resets its cursor, or the next scroll asks for the page after the one the reader can see. Only reset if `options` resets too; a caller that mirrors fetched pages into `options` would re-fetch and duplicate.
- Horizontal clamp: the menu is offset with `computeHorizontalClamp` (the helper `WPopover` uses), so a menu wider than the room to the right of the trigger (a narrow chip trigger, a fixed-width `menuClassName` such as `w-64`) is seated 8 px inside the window edge, on the downward and the open-upward path. A menu that fits is not moved. The 8 px inset holds only while the menu fits in the window with 8 px to spare: a menu between that and the window width sits flush with the right edge, and a menu wider than the window keeps its left edge 8 px in and overflows on the right, because the menu width is not capped.
- Dark mode: every default colour carries a `dark:` peer (surface `bg-white dark:bg-gray-800`, trigger, chevron, chips, search border, empty text, menu border and shadow, check icons), so no `menuClassName` is needed to fix a white menu in dark mode. A `menuClassName` with no background class (only a radius or a shadow) keeps the default surface; any background it sets, including `bg-transparent`, wins. A `shadow-*` it names replaces the default shadow (`shadow-none` removes it).
- Chosen option: words in `primary` shade 700 (dark: 300), check in 600 (dark: 400). "Create" row: words in 500 (dark: 400), icon in 400. In dark mode only, an enabled chosen option and the "create" row take the colour of a theme `text-primary` alias, for a ramp whose dark primary is near white; an alias with no colour leaves the shades.
- Custom trigger: the select publishes its hover, focus and disabled state above `triggerBuilder` / `multiTriggerBuilder` output, so a `WDiv('focus:ring-2 ...')` returned there lights while the select is focused and is not a second Tab stop; the select stays one stop and Enter opens it.
- Keyboard, menu closed: a focused trigger opens on Enter, NumpadEnter, Space, ArrowDown or the remote activation keys (D-pad centre `select`, `gameButtonA`); other keys are not consumed.
- Keyboard, menu open: ArrowUp / ArrowDown move the highlight to the next enabled option (disabled ones are skipped, no wrap); Home / End jump to the first / last enabled option; Enter, NumpadEnter, Space, `select` or `gameButtonA` select the highlighted option (single mode calls `onChange`, closes and refocuses the trigger; multi mode toggles and stays open); Escape closes and refocuses the trigger. The highlight is the hover state, so `itemBuilder`'s `isHovered` reflects it. A keyboard open highlights the selected option (else the first enabled one); a pointer open starts with none. The highlighted row scrolls into view.
- Keyboard with `searchable: true`: opening moves focus to the search field (even away from another focused text field) and ArrowUp, ArrowDown, Enter and Escape work from it; Space and Home / End stay with the field. With no match and `onCreateOption` set, Enter runs the create action.

### `WDatePicker`

Calendar popover with single, range, or date-plus-time mode.

```dart
const WDatePicker({
  Key? key,
  WDatePickerMode mode = WDatePickerMode.single,
  // Single mode:
  DateTime? value,
  ValueChanged<DateTime>? onChanged,
  // Range mode:
  DateRange? range,
  ValueChanged<DateRange>? onRangeChanged,
  // Constraints:
  DateTime? minDate,
  DateTime? maxDate,
  // Styling:
  String? className,                 // the trigger
  String? menuClassName,             // appended to the calendar panel's classes; days keep their own
  String placeholder = 'Select date',
  bool disabled = false,             // injects the `disabled:` state, blocks opening
  Set<String> states = const {},
  DateDisplayFormat? displayFormat,  // custom formatter callback
  // dateTime mode only:
  int minuteStep = 5,                // asserted 1..59, clamped in release
  String timeLabel = 'Time',
  String doneLabel = 'Done',
  String? semanticLabel, // trigger name, placeholder when null
})
```

Behaviour:
- Wraps a `WPopover` (auto-flip handled by popover).
- Single mode closes after selection. Range mode requires two clicks; auto-swaps if end < start.
- `dateTime` mode uses `value` / `onChanged` like single mode, but emits the picked day composed with an hour and minute instead of midnight. It stays open after a day tap: a time row (two 24-hour spinners plus a confirm control labelled by `doneLabel`) closes it. `onChanged` fires on every day tap and every time step, so treat it as a live value, not a commit signal. `minDate` / `maxDate` apply to the full instant, so a step leaving the window renders disabled and a day tap landing outside it is pulled to the bound; 23:00 never wraps to 00:00.
- Bounds gotcha in `dateTime` mode: a bare-day `maxDate` (`DateTime(2026, 8, 31)`) is Aug 31 00:00, so the last day admits only midnight and its step controls render disabled. Pass an explicit end-of-day (`DateTime(2026, 8, 31, 23, 59)`) to open the whole day. `minDate` has no equivalent trap, a bare day opens at 00:00.
- The mode is controlled: feed each emitted value back through `value`. Setting `value` back to `null` (a form reset) also re-seeds the time row from the wall clock.
- The emitted `DateTime` is local and carries no offset (`DateTime` cannot hold an arbitrary one), so a value crossing the wire is the caller's `toUtc()` to make.
- Calendar grid: 42 cells (6 weeks starting Monday); current month + adjacent days; state styling for selected / today / inactive / hover preview.
- `displayFormat: (DateTime) => String` overrides the default "Jan 15, 2025" pattern.

The closed trigger is one `button` semantics node (tap, `expanded`): named by `semanticLabel` or the placeholder, its value the text shown. It is not a text field.

### `WWheelPicker<T>`

One iOS-style rotating column (`ListWheelScrollView` with `FixedExtentScrollPhysics`), identical on iOS, Android and the web. Controlled: feed each reported item back through `value`.

```dart
const WWheelPicker({
  Key? key,
  required List<T> items,            // wheel order, never empty
  required T? value,                 // null or unlisted: the first enabled item (index 0 when none is enabled)
  required ValueChanged<T> onChanged,
  String Function(T item)? labelBuilder,  // default item.toString()
  bool Function(T item)? isEnabled,       // default every item
  double itemExtent = 44,
  int visibleItemCount = 5,          // height = itemExtent * visibleItemCount
  bool looping = false,
  String? className,                 // container: bg, rounded, padding (padding adds to the height)
  String? itemClassName,             // default 'text-lg text-gray-500 dark:text-gray-400'
  String? selectedItemClassName,     // default 'text-lg font-semibold text-gray-900 dark:text-white'
  String? disabledItemClassName,     // default 'text-lg text-gray-300 dark:text-gray-600'
  String? selectionClassName,        // default 'bg-gray-100 dark:bg-gray-800 rounded-lg'
  String? semanticLabel,
  bool haptics = true,
})
```

Behaviour:
- `onChanged` fires once per settle (after the snap, never per scroll frame), only for an enabled item that differs from `value`. A pick the parent refuses (keeps the old `value`) is reported again on its next settle.
- A new `value` from the parent animates the wheel there and does not call `onChanged`, also when it is null or unlisted and the wheel falls back to the first enabled item. Two exceptions: a `value` that arrives during a drag or fling is not followed, and the gesture's settle reports its own item when that differs from the latest `value`; a `value` that `isEnabled` rejects is followed and then stepped to the nearest enabled item, which is reported.
- Settling on a disabled item animates to the nearest enabled one (the earlier wins a tie) and reports that: keep a day wheel at 31 items and disable the days past the month's end. The same happens, silently, when a new `isEnabled` or the initial `value` leaves the wheel on a disabled item.
- When `items` changes and `value` is still listed, the wheel moves to it without a report. When `value` is gone and the selection is past the new end (31 days to 28), the wheel jumps to the new last item and reports it.
- The centred row takes `selectedItemClassName` instead of `itemClassName`; a disabled row takes `disabledItemClassName` even when centred. Off-centre rows are not faded by opacity, so the muted colour comes from `itemClassName`.
- Input: touch and mouse drag, a tap on a visible row animates to it, scroll events are claimed through `pointerSignalResolver` (so the wheel's own scrollable never jumps several) and step one item each time their accumulated delta reaches `itemExtent`: a mouse wheel notch at least `itemExtent` tall (about 100 px on the web against the default 44) moves exactly one item, a smaller notch or a trackpad's small deltas add up across events, and a scroll at either end is left to an enclosing scroll view.
- Semantics: one adjustable node per column, `label: semanticLabel`, `value` the centred label, increase and decrease step to the neighbouring enabled item; a disabled centre publishes no value.
- `haptics`: `HapticFeedback.selectionClick` each time the centred item changes under the user's hand; moves caused by a new `value` or `items` are silent.

### `WCodeInput`

A one-time code as one box per digit over a single real `WInput` (`AutofillHints.oneTimeCode`, digits keyboard). The field takes the keyboard, the paste and the screen reader; the boxes only draw its controller. No letters, no obscured mode, no `WForm*` wrapper.

```dart
const WCodeInput({
  Key? key,
  String? value,                        // or controller, never both
  ValueChanged<String>? onChanged,      // user edits only
  ValueChanged<String>? onCompleted,    // a user edit filled the last box, typed or pasted
  TextEditingController? controller,    // yours, never disposed by the widget
  FocusNode? focusNode,                 // yours, never disposed by the widget
  bool autofocus = false,
  int length = 6,
  String? semanticLabel,
  bool invalid = false,                 // error: on every box
  bool disabled = false,                // disabled: on, no focus or typing
  String? className,                    // default 'flex flex-row w-full gap-2'
  String? boxClassName,                 // default 60 px bordered box, flex-1, with focus: error: disabled:
  String? digitClassName,               // default 'font-mono text-[28px] font-medium text-gray-900 dark:text-white'
  String? caretClassName,               // default 'w-[1px] h-7 bg-gray-900 dark:bg-white'
})
```

Behaviour:
- Only `0` to `9`, at most `length`: a pasted `48 29-1755` reads `482917`.
- The insertion point stays after the last digit; Backspace removes the last one. The one selection kept is that of the whole code, which the next key replaces or clears.
- At least `length` digits inserted at once (paste, autofill) replace the code with the first `length`; fewer are appended. A full field takes no further single digit, so `clear()` it after a refusal. Pasting the code already there calls nothing.
- Disabling drops focus: after a refusal, `requestFocus()` in a post-frame callback once the field is enabled again.
- `focus:` is on the box that takes the next digit while the field has focus (the last one when full, the first while the whole code is selected); no box is a Tab stop. `error:` and `disabled:` reach the digits and the caret too.
- A code set from outside redraws the boxes (digits only, up to `length`) without `onChanged` or `onCompleted`.
- Give the boxes a height: an empty box without one collapses. A digit too large for its box is scaled down. `w-px` is not in the spacing scale, so write a hairline caret as `w-[1px]`.
- One text field for a screen reader, named by `semanticLabel`; the boxes read left to right in every locale.

---

## 6. Form (FormField): WFormInput, WFormSelect, WFormMultiSelect, WFormCheckbox, WFormDatePicker

Each extends `FormField<T>` and integrates with Flutter's `Form` + `GlobalKey<FormState>`. Validators receive the nullable typed value. The `error:` state injects automatically when `FormFieldState.hasError`.

### `WFormInput extends FormField<String>`

```dart
WFormInput({                         // not const
  Key? key,
  // FormField:
  String? initialValue,
  FormFieldValidator<String>? validator,
  FormFieldSetter<String>? onSaved,
  AutovalidateMode? autovalidateMode,
  String? restorationId,
  bool enabled = true,
  // Layout:
  String? label,
  String labelClassName,             // default 'text-sm font-medium text-gray-700 dark:text-gray-300 mb-1'
  String? hint,
  String hintClassName,              // default 'text-gray-500 dark:text-gray-400 text-xs mt-1'
  bool showError = true,
  String errorClassName,             // default 'text-red-500 dark:text-red-400 text-xs mt-1'
  // WInput passthrough:
  TextEditingController? controller,
  FocusNode? focusNode,
  InputType type = InputType.text,
  String? placeholder,
  String? placeholderClassName,
  String? className,
  Set<String>? states,
  ValueChanged<String>? onChanged,
  ValueChanged<String>? onSubmitted,
  VoidCallback? onEditingComplete,
  VoidCallback? onTap,
  TapRegionCallback? onTapOutside,
  TextInputAction? textInputAction,
  Iterable<String>? autofillHints = const <String>[],
  TextCapitalization textCapitalization = TextCapitalization.none,
  bool autocorrect = true,
  bool enableSuggestions = true,
  bool readOnly = false,
  bool autofocus = false,
  int? maxLines,
  int minLines = 1,
  List<TextInputFormatter>? inputFormatters,
  String? decimalSeparator,
  bool decimal = true,
  bool signed = true,
  Brightness? keyboardAppearance,
  Widget? prefix,
  Widget? suffix,
})
```

State synchronisation:
- `controller` text → `FormFieldState.value` via an internal listener.
- `FormFieldState.value` → controller text on rebuild (`didUpdateWidget`), for example after `FormState.reset()`.
- There is no `value` prop. Seed the field with `initialValue`, or with the text already in `controller`; passing both is allowed and the controller's text wins.
- `state.hasError` → `'error'` added to `effectiveStates` → `error:border-red-500` activates.

Validator signature: `String? Function(String?)` inherited from `FormField<String>`.

### `WFormSelect<T> extends FormField<T>`

Single-select with validation. Same props as `WSelect` plus FormField additions.

```dart
WFormSelect({                        // not const
  Key? key,
  T? value,                          // initial selected value
  // FormField:
  FormFieldValidator<T>? validator,
  FormFieldSetter<T>? onSaved,
  AutovalidateMode? autovalidateMode,
  String? restorationId,
  bool enabled = true,
  // WSelect passthrough:
  required List<SelectOption<T>> options,
  ValueChanged<T?>? onChange,
  String placeholder = 'Select an option',
  String? className,
  String? menuClassName,
  bool searchable = false,
  String searchPlaceholder = 'Search...',
  Future<List<SelectOption<T>>> Function(String query)? onSearch,
  Future<SelectOption<T>> Function(String query)? onCreateOption,
  CreateOptionBuilder? createOptionBuilder,
  Future<List<SelectOption<T>>> Function()? onLoadMore,
  bool hasMore = false,
  VoidCallback? onOpen,
  bool disabled = false,
  double? menuWidth,
  double maxMenuHeight = 300,
  Set<String>? states,
  SelectTriggerBuilder<T>? triggerBuilder,
  SelectItemBuilder<T>? itemBuilder,
  EmptyStateBuilder? emptyBuilder,
  LoadingBuilder? loadingBuilder,
  // Layout: same defaults as WFormInput
  String? label,
  String labelClassName,             // default 'text-sm font-medium text-gray-700 dark:text-gray-300 mb-1'
  String? hint,
  String hintClassName,              // default 'text-gray-500 dark:text-gray-400 text-xs mt-1'
  bool showError = true,
  String errorClassName,             // default 'text-red-500 dark:text-red-400 text-xs mt-1'
})
```

### `WFormMultiSelect<T> extends FormField<List<T>>`

Multi-select with validation. Validator inspects the full `List<T>?`.

```dart
WFormMultiSelect({                   // not const
  Key? key,
  List<T>? values,                   // initial selected list
  // FormField (operates on List<T>):
  FormFieldValidator<List<T>>? validator,
  FormFieldSetter<List<T>>? onSaved,
  AutovalidateMode? autovalidateMode,
  String? restorationId,
  bool enabled = true,
  // WSelect passthrough:
  required List<SelectOption<T>> options,
  ValueChanged<List<T>>? onMultiChange,
  String placeholder = 'Select options',
  String? className,
  String? menuClassName,
  bool searchable = false,
  String searchPlaceholder = 'Search...',
  Future<List<SelectOption<T>>> Function(String query)? onSearch,
  Future<SelectOption<T>> Function(String query)? onCreateOption,
  CreateOptionBuilder? createOptionBuilder,
  Future<List<SelectOption<T>>> Function()? onLoadMore,
  bool hasMore = false,
  VoidCallback? onOpen,
  bool disabled = false,
  double? menuWidth,
  double maxMenuHeight = 300,
  Set<String>? states,
  MultiSelectTriggerBuilder<T>? multiTriggerBuilder,
  SelectedChipBuilder<T>? selectedChipBuilder,
  SelectItemBuilder<T>? itemBuilder,
  EmptyStateBuilder? emptyBuilder,
  LoadingBuilder? loadingBuilder,
  // Layout: same defaults as WFormSelect
  String? label,
  String labelClassName,
  String? hint,
  String hintClassName,
  bool showError = true,
  String errorClassName,
})
```

### `WFormCheckbox extends FormField<bool>`

Custom `createState()` returns `_WFormCheckboxState` (not default) to sync external `value` prop via `didUpdateWidget`.

```dart
WFormCheckbox({                      // not const
  Key? key,
  bool value = false,
  ValueChanged<bool>? onChanged,
  // FormField:
  FormFieldValidator<bool>? validator,
  FormFieldSetter<bool>? onSaved,
  AutovalidateMode? autovalidateMode,
  String? restorationId,
  bool enabled = true,
  // Layout:
  Widget? label,                     // custom label widget
  String? labelText,                 // or a plain text label
  String labelClassName,             // default 'text-sm text-gray-700 dark:text-gray-300'
  String? hint,
  String hintClassName,              // default 'text-gray-500 dark:text-gray-400 text-xs mt-1'
  bool showError = true,
  String errorClassName,             // default 'text-red-500 dark:text-red-400 text-xs mt-1'
  // WCheckbox passthrough:
  String? className,
  String? iconClassName,
  bool disabled = false,
  IconData? checkIcon,
  Set<String>? states,
})
```

Layout: checkbox + label side-by-side (8 px gap) in a row; error/hint rendered below with `pl-8 pt-1`.

Focus: one Tab / D-pad stop whatever the label or hint, and the stop is the row: its `WAnchor` takes focus, Enter / Space and the tap (on box or label, toggles once), so its focus rect spans box + label for arrow-key traversal and reveal. The box is a `WCheckbox.indicator` that inherits the row's focus, so put `focus:` classes in `className` (they style the box). The label merges into the box's checked semantics node. Disabled: not focusable, inert.

### `WFormDatePicker extends FormField<DateTime>`

In `dateTime` mode the field's value is a full `DateTime` carrying the picked hour and minute, so a validator can compare two window bounds. `initialValue` seeds the field on first build only, as `FormField` does.

Range mode gotcha: stores only `range.start` in `FormFieldState<DateTime>`. Validators can only inspect the start date. For range completeness validation, reach for the internal state separately.

```dart
WFormDatePicker({                    // not const
  Key? key,
  DateTime? initialValue,
  DateRange? initialRange,
  WDatePickerMode mode = WDatePickerMode.single,
  ValueChanged<DateTime>? onChanged,
  ValueChanged<DateRange>? onRangeChanged,
  // FormField:
  FormFieldValidator<DateTime>? validator,
  FormFieldSetter<DateTime>? onSaved,
  AutovalidateMode? autovalidateMode,
  bool enabled = true,
  // Constraints:
  DateTime? minDate,
  DateTime? maxDate,
  // Layout:
  String? label,
  String labelClassName,             // default 'text-sm font-medium text-gray-700 dark:text-gray-300 mb-1'
  String? hint,
  String hintClassName,              // default 'text-gray-500 dark:text-gray-400 text-xs mt-1'
  bool showError = true,
  String errorClassName,             // default 'text-red-500 dark:text-red-400 text-xs mt-1'
  // Styling:
  String? className,
  String? menuClassName,             // forwarded to WDatePicker
  String? placeholder,
  Set<String>? states,
  DateDisplayFormat? displayFormat,
  // dateTime mode only (forwarded to WDatePicker):
  int minuteStep = 5,
  String timeLabel = 'Time',
  String doneLabel = 'Done',
})
```

---

## 7. Keyboard: WKeyboardActions

Above-keyboard toolbar that adds a Done button and Previous/Next field-navigation controls. Most common use case is iOS numeric keyboards that have no built-in Done button.

```dart
const WKeyboardActions({
  Key? key,
  required Widget child,
  required List<FocusNode> focusNodes,
  String platform = 'all',       // 'all' | 'ios' | 'android'
  bool nextFocus = true,         // show Previous/Next arrows
  String? toolbarClassName,      // Wind bg-* classes for toolbar background
  Widget Function(FocusNode)? closeWidgetBuilder, // replaces default "Done" button
})
```

Usage:
- Create one `FocusNode` per input field. Pass them in focus-navigation order via `focusNodes`.
- Set `platform: 'ios'` to limit the toolbar to iOS (most common pattern for numeric keyboards). The parameter is a `String`; the exported `WKeyboardPlatform` enum (`android`, `ios`, `all`) is what the widget maps it to internally and is not accepted by the constructor.
- `WKeyboardToolbarInset.of(context)` (an exported `InheritedWidget`) returns the measured height of the bar, zero when none is up. `WInput` already adds it to its clearance; see `forms.md`.
- Set `nextFocus: false` for single-field forms: shows only the Done button.
- `toolbarClassName` accepts any `bg-*` Wind class; always pair with `dark:`. When null the toolbar uses `Theme.of(context).colorScheme.surfaceContainerHighest`.
- `closeWidgetBuilder(node)` receives the focused `FocusNode`; call `node.unfocus()` to dismiss.

```dart
WKeyboardActions(
  platform: 'ios',
  focusNodes: [_nameFocus, _amountFocus],
  toolbarClassName: 'bg-gray-100 dark:bg-gray-800',
  child: Column(
    children: [
      WInput(focusNode: _nameFocus, placeholder: 'Jane Doe'),
      WInput(
        focusNode: _amountFocus,
        placeholder: '0.00',
        type: InputType.number,
      ),
    ],
  ),
)
```

Dispose every `FocusNode` you own in `State.dispose()`. `WKeyboardActions` attaches and removes listeners automatically when the widget updates or disposes.

---

## 8. Animation: WindAnimationWrapper

Low-level stateful wrapper that runs a looping `AnimationController` and applies one of four visual effects to its `child`. It is the
engine behind `animate-*` className tokens; use it directly when you need programmatic control over type, duration, or curve.

```dart
const WindAnimationWrapper({
  Key? key,
  required Widget child,
  required WindAnimationType animationType,
  Duration duration = const Duration(milliseconds: 1000),
  Curve curve = Curves.linear,
})
```

| Prop | Type | Default | Description |
|:-----|:-----|:--------|:------------|
| `child` | `Widget` | **Required** | The widget to animate. |
| `animationType` | `WindAnimationType` | **Required** | `spin`, `ping`, `pulse`, `bounce`, or `none`. |
| `duration` | `Duration` | `Duration(milliseconds: 1000)` | Full cycle length for all types. |
| `curve` | `Curve` | `Curves.linear` | Easing curve passed to the controller. `ping`, `pulse` and `bounce` apply their own `CurvedAnimation` internally. |

Animation mechanics per type:

| Type | Effect | Flutter primitive |
|:-----|:-------|:------------------|
| `spin` | 360-degree continuous rotation. | `RotationTransition` |
| `ping` | Scale 1.0 to 1.5 with matching opacity fade. | `AnimatedBuilder` + `Transform.scale` + `Opacity` |
| `pulse` | Opacity oscillates 1.0 to 0.5, reversing. | `FadeTransition` + `repeat(reverse: true)` |
| `bounce` | Vertical offset 0 to -5 px, reversing. | `AnimatedBuilder` + `Transform.translate` |
| `none` | No-op; returns child unchanged. | Direct child pass-through |

Under the user's reduced-motion setting `ping` and `bounce` show the child still; `spin` and `pulse` keep running.

Lifecycle: `didUpdateWidget` stops and restarts the controller when `animationType` or `duration` changes. No manual controller
management is needed by the caller.

Typical usage via className (preferred):

```dart
WIcon(Icons.refresh_outlined, className: 'text-blue-500 dark:text-blue-400 animate-spin')
```

Programmatic usage (needed when child has no `className`):

```dart
WindAnimationWrapper(
  animationType: WindAnimationType.pulse,
  duration: const Duration(milliseconds: 2000),
  child: WDiv(className: 'h-4 w-48 bg-gray-200 dark:bg-gray-700 rounded'),
)
```

---

## 9. Overlay: WPopover, WTooltip

OverlayPortal-based popover with controller + auto-flip + close-on-tap-outside.

```dart
const WPopover({
  Key? key,
  required PopoverTriggerBuilder triggerBuilder,
  required PopoverContentBuilder contentBuilder,
  PopoverController? controller,         // external open/close control
  bool enableTriggerOnTap = true,        // tap on trigger toggles popover; false: no focus stop but the trigger's control
  String? semanticLabel,                 // names the trigger's button node (needs enableTriggerOnTap)
  PopoverAlignment alignment = PopoverAlignment.bottomLeft,
  String? className,                     // overlay container styling
  Offset offset = const Offset(0, 4),    // trigger-to-popover gap
  double maxHeight = 400,                // content scrolls past it; also capped to the room on its side while autoFlip
  double? width,                         // fixed overlay width (WSelect parity); overrides w-* token
  double? maxWidth,                      // upper bound; falls back to max-w-* token then the Overlay width (MediaQuery width with autoFlip off)
  bool disabled = false,
  bool closeOnContentTap = false,
  bool closeOnOutsideTap = true,         // false keeps the panel open on an outside tap
  bool consumeOutsideTap = false,        // true keeps the closing tap from the widget below
  VoidCallback? onOpen,
  VoidCallback? onClose,
  bool autoFlip = true,                  // flip alignment when overflow would occur
})
```

Builder signatures:
- `triggerBuilder: Widget Function(BuildContext, bool isOpen, bool isHovering)`
- `contentBuilder: Widget Function(BuildContext, VoidCallback close)`

`PopoverController`:
```dart
class PopoverController extends ChangeNotifier {
  bool get isOpen;
  void show();
  void hide();
  void toggle();
}
```

With `autoFlip` on, `open()` first lays the panel out for one frame at zero opacity, ignoring pointers and semantics (the content keeps its state when revealed), reads its real size and opens on the requested side whenever the panel fits there; the `maxHeight` and trigger-width estimates only place that frame. The same measured width holds a panel with no `width` or `w-*` inside the window horizontally, so a menu wider than its icon trigger needs no pinned width. The panel is hittable and visible to semantics one frame after it opens, so a widget test pumps a second frame (or `pumpAndSettle`) before tapping inside it. `autoFlip: false` skips the measuring frame.

An open panel (and an open `WSelect` menu) follows its trigger through a scroll, a page transition and an outer popover that moves, is held inside the window again wherever the trigger stops, and is hidden while the trigger is not painted. Its side stays the one it opened on. The height cap of a popover (not of a select menu) also follows the room on that side, so content that cannot scroll overflows once the trigger is scrolled near that edge.

`computeEffectiveAlignment` (a top-level function) is exposed as a standalone utility for pre-calculating the flipped alignment before showing an overlay.

Trigger interactivity: `enableTriggerOnTap` toggling is driven by a pointer-down `Listener`, not a tap `GestureDetector`, so it opens reliably even when `triggerBuilder` returns an interactive widget that owns its own `onTap` (a `WButton` or `WAnchor`). Both the trigger's `onTap` and the popover toggle fire on the same tap. The opening gesture cannot self-dismiss the popover (a one-shot first-frame guard absorbs the opening pointer-up); a genuine later outside tap still closes it. A mouse open, or any pointer open on the web, moves focus to the trigger (unless focus is already inside it; a native touch open moves none, so a focused field keeps its keyboard), so Escape closes a popover a click opened even with a plain `WDiv` trigger; the trigger's `focus:` state stays off until the next key, so a click lights no ring.

`semanticLabel` is the accessible name of an icon-only trigger (a bell, an avatar). It names the trigger's merged button node when `enableTriggerOnTap` is `true` (read in front of any visible trigger text), and that node reports `expanded` while the panel is open; with `enableTriggerOnTap: false` the popover adds no node, so label your own trigger and this value is ignored.

`closeOnOutsideTap: false` keeps the panel open on an outside tap (for a companion panel beside it); it still closes through the `PopoverController`, the trigger, Escape and the `close` callback of `contentBuilder`.

By default the outside tap that closes the panel also reaches the widget it lands on (a bottom navigation item, a list row). `consumeOutsideTap: true` claims that pointer in the gesture arena, so no `GestureDetector` below sees it (a drag starting there included; a raw `Listener` still gets the pointer down; a screen reader's activation is not stopped). Trigger taps still toggle; no effect while `closeOnOutsideTap` is `false`. Use it for menus; leave it off for a companion panel beside the page.

### `WTooltip`

Material-free, className-styled tooltip built on Flutter's `RawTooltip`.

```dart
const WTooltip({
  Key? key,
  required String message,
  required Widget child,
  String? className,                       // replaces the default box styling entirely
  PopoverAlignment alignment = PopoverAlignment.bottomCenter,
  Offset offset = const Offset(0, 4),      // trigger-to-tooltip gap
  Duration hoverDelay = const Duration(milliseconds: 500),
  bool excludeFromSemantics = false,       // the control carries the text itself
})
```

- Triggers: hover shows it after `hoverDelay`; keyboard focus shows it at once (only while Flutter's focus highlight mode is the keyboard one, so a touch focus does not); a touch long press shows it and it stays 1.5 s after release.
- Hides on pointer exit, blur or Escape. A blur closes the tooltip that focus opened, only while it is still open and the pointer is not over it (in either order of hover and focus; it then ends with the pointer); `RawTooltip` has no per-instance hide, so it also closes any other tooltip open at that moment. Escape is consumed only while a tooltip is open, so it still reaches the app's own shortcuts otherwise.
- Never takes focus and is not a Tab stop, even with a `focus:` class in `className`: the child keeps its own focus behaviour.
- `message` becomes the child's semantics tooltip. Around one `WAnchor`, `WButton` or a widget built on them (an enabled `WCheckbox` or `WSwitch`, a `WPopover` with a `WButton` trigger) it is on the node that carries the tap, so do not repeat it in `semanticLabel`. Around a row or list, a `WSelect`, a `WDatePicker`, a `WPopover` with a plain trigger or another library's tappable widget it is on a node around the child; when that control carries the text itself (a `Semantics` hint), pass `excludeFromSemantics: true`. An empty `message` renders the bare child: no overlay, no semantics tooltip.
- Default `className` is `bg-gray-900 dark:bg-gray-100 text-white dark:text-gray-900 text-xs px-2 py-1 rounded-md`; a given `className` replaces it entirely, so carry the `dark:` pairs yourself.
- Position goes through the popover helpers: the box flips to the other side and stays on screen, like `WPopover` with `autoFlip`. The box is capped at the overlay height less an 8 px margin on each side, and a longer message scrolls inside it, in a non-primary scroll view. While it scrolls, a pointer press does not dismiss the tooltip, so a drag inside it keeps it open.
- Needs an `Overlay` ancestor (any `MaterialApp` or `WidgetsApp` has one).

---

## 10. Structural: WDynamic

Server-driven UI. JSON tree → Wind widget tree.

```dart
const WDynamic({
  Key? key,
  required Map<String, dynamic> json,
  Map<String, Function> actions = const {},          // action handlers
  WDynamicController? controller,                    // external state container
  Set<String>? denyWidgets,                          // block specific widget types
  Map<String, WWidgetBuilder>? builders,             // custom widget types
  Map<String, IconData>? customIcons,                // override / extend icon map
  int maxDepth = 50,                                 // recursion limit
  Widget Function(String type, Map<String, dynamic> props)? onUnknownWidget,  // stand-in for a blocked or unknown type
  Widget Function(String type, Object error)? onError,                        // stand-in when a build throws
})
```

JSON node schema:
```json
{
  "type": "WDiv",
  "props": {"className": "...", "id": "...", "onTap": {...}},
  "children": [{"type": "WText", "props": {"text": "..."}}]
}
```

Allowed widget types by default:
- Wind: `WDiv`, `WText`, `WButton`, `WImage`, `WIcon`, `WAnchor`, `WInput`, `WCheckbox`, `WSvg`, `WSelect`, `WPopover`, `WDatePicker`, `WSpacer`
- Flutter core: `Column`, `Row`, `Center`, `SizedBox`, `Expanded`, `Container`, `Wrap`, `Stack`, `Positioned`, `Padding`, `Align`, `Opacity`, `AspectRatio`, `FittedBox`, `ClipRRect`, `Spacer`

Action format:
```json
{"action": "actionName", "args": {"key": "value"}}
```

Handler signatures (auto-detected):
- `Function(Map<String, dynamic> args)`
- `Function(Map<String, dynamic> args, WDynamicState state)`

`parseValueAction<T>` (used by inputs) auto-injects the changed value as `_value` in args and optionally updates state by `id` before dispatch.

Full JSON contract + state binding + security model: `${CLAUDE_SKILL_DIR}/references/dynamic.md`.

---

## 11. Composed: WBadge, WCard, WSwitch, WRadio, WTabs

Five design-system widgets composed from `WDiv` / `WText` / `WAnchor`. All visual tone is `className`-driven, so every colour token needs its `dark:` pair in the same string.

### `WBadge`

Inline status/label pill. Composes a rounded-full `WDiv` around a `WText(text-xs)`.

```dart
const WBadge(
  String label, {                        // positional; the pill text
  Key? key,
  String? className,                     // pill tone: bg-* / text-* / dark: pairs, padding, radius
})
```

### `WCard`

Surface container with optional `header` and `footer` slots. Delegates to a `flex-col` `WDiv`.

```dart
const WCard({
  Key? key,
  required Widget child,                 // card body
  Widget? header,                        // optional top slot
  Widget? footer,                        // optional bottom slot
  String? className,                     // surface styling; a default is applied when null
})
```

### `WSwitch`

Controlled toggle switch. Pushes the `checked:` state prefix when `value` is `true`.

```dart
const WSwitch({
  Key? key,
  required bool value,
  ValueChanged<bool>? onChanged,         // null (or disabled) makes it inert
  String? className,                     // the track: a flex Row; position the thumb with justify-* here
  String? thumbClassName,                // thumb shape and colour only
  bool disabled = false,
  Set<String>? states,
  String? semanticLabel,
})
```

The thumb is a flex child of the track, so the caller animates it with `justify-start` then `checked:justify-end` on the track `className`. `WSwitch` does not inject `relative`. `translate-*` moves an `absolute` child only, so it does nothing on the thumb. Wraps `WAnchor` for hover/focus/disabled propagation.

### `WRadio<T>`

Controlled radio button. Drives the `selected:` state prefix when `value == groupValue`. Group behaviour (mutual exclusivity) is the caller's responsibility.

```dart
const WRadio<T>({
  Key? key,
  required T value,                      // this button's value
  required T? groupValue,                // the group's current value
  ValueChanged<T>? onChanged,            // null (or disabled) makes it inert
  String? className,                     // the ring shell
  String? indicatorClassName,            // the inner dot
  bool disabled = false,
  Set<String>? states,
  String? semanticLabel,
})
```

### `WTabs`

Controlled tabs widget. The `selected:` state prefix activates on the active tab; a null `onChanged` marks the whole strip disabled.

```dart
WTabs({                                  // not const (asserts on tabs / selectedIndex)
  Key? key,
  required List<String> tabs,            // tab labels
  required int selectedIndex,            // active tab (must be in range)
  required Widget Function(int index) panelBuilder,  // receives the selected index each rebuild
  ValueChanged<int>? onChanged,          // null makes the strip non-interactive
  String? listClassName,                 // tab strip container
  String? tabClassName,                  // every tab
  String? selectedTabClassName,          // appended to the active tab only
  String? panelClassName,                // the panel region
  bool fullWidthList = true,             // strip spans the container; false for content-width / pill strips
})
```

`fullWidthList` defaults to `true` so a `border-b` underline spans the full container; Wind prepends `w-full` to the strip unless the caller already set a width token. Set `fullWidthList: false` for a content-width or pill tab strip.

---

## 12. Supporting types

### `SelectOption<T>`

```dart
class SelectOption<T> {
  final T value;
  final String label;
  final bool disabled;        // default false
  final Widget? icon;
  const SelectOption({required this.value, required this.label, this.disabled = false, this.icon});
}
```

Equality is based on value, label and disabled (not icon).

### `DateRange`

```dart
class DateRange {
  final DateTime start;
  final DateTime? end;                 // null until the second pick
  const DateRange({required this.start, this.end});
  bool get isComplete => end != null;
  DateRange copyWith({DateTime? start, DateTime? end});  // body omitted
}
```

### `InputType` enum

```dart
enum InputType { text, password, email, number, multiline }
```

### `WDatePickerMode` enum

```dart
enum WDatePickerMode { single, range, dateTime }
```

### `PopoverAlignment` enum

```dart
enum PopoverAlignment {
  bottomLeft, bottomRight, bottomCenter,
  topLeft, topRight, topCenter,
}
```

### `WindAnimationType` enum

```dart
enum WindAnimationType { spin, ping, pulse, bounce, none }
```

Every type except `none` loops infinitely. Wired via the `animate-*` className tokens.

### `WindThemeController`

Exposed via `context.windTheme` (extension on `BuildContext`). Principal members only; the controller also exposes a getter for each remaining theme map (`fontSizes`, `fontWeights`, `fontFamilies`, `borderWidths`, `borderRadius`) and `baseSpacingUnit`.

```dart
class WindThemeController extends ChangeNotifier {
  Brightness get brightness;
  Map<String, MaterialColor> get colors;
  Map<String, int> get screens;
  WindThemeData get data;

  void toggleTheme();                              // flips brightness; disables syncWithSystem
  void setTheme(WindThemeData newData);
  void updateTheme({                               // every argument is optional; null keeps the current value
    Brightness? brightness,
    Map<String, MaterialColor>? colors,
    Map<String, int>? screens,
    Map<String, double>? fontSizes,
    Map<String, FontWeight>? fontWeights,
    Map<String, String>? fontFamilies,
    Map<String, double>? borderWidths,
    Map<String, double>? borderRadius,
    double? baseSpacingUnit,
  });
  void resetToSystem();                            // re-enables OS-brightness sync
  ThemeData toThemeData();                         // for MaterialApp.theme
}
```

`context.windIsDark` is a shortcut for `context.windTheme.brightness == Brightness.dark`.

Full theme customisation (custom colours, custom breakpoints, font families, `baseSpacingUnit`): `${CLAUDE_SKILL_DIR}/references/theme.md`.

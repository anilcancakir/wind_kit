# WPopover

A flexible popover component for creating dropdown menus, notification panels, user menus, tooltips, and similar overlay patterns.

- [Basic Usage](#basic-usage)
- [Constructor](#constructor)
- [Props](#props)
- [Layout Modes](#layout-modes)
- [Event Handling](#event-handling)
- [State Variants](#state-variants)
- [Styling Examples](#styling-examples)
- [All Supported Classes](#all-supported-classes)
- [Customizing Theme](#customizing-theme)
- [Related Documentation](#related-documentation)

<x-preview path="popover/popover_basic" size="md" source="example/lib/pages/popover/popover_basic.dart"></x-preview>

```dart
WPopover(
  alignment: PopoverAlignment.bottomRight,
  className: 'w-64 bg-white dark:bg-gray-800 rounded-xl shadow-xl p-2',
  triggerBuilder: (context, isOpen, isHovering) => WButton(
    className: 'bg-blue-600 text-white',
    child: Text('Open Menu'),
  ),
  contentBuilder: (context, close) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      ListTile(title: Text('Profile'), onTap: close),
      ListTile(title: Text('Settings'), onTap: close),
    ],
  ),
)
```

<a name="basic-usage"></a>
## Basic Usage

The `WPopover` widget uses two builders: `triggerBuilder` for the element that activates the popover, and `contentBuilder` for the overlay content. It manages the overlay state and positioning automatically.

```dart
WPopover(
  triggerBuilder: (context, isOpen, isHovering) => WText(
    'Click me',
    className: 'text-blue-500 cursor-pointer',
  ),
  contentBuilder: (context, close) => WDiv(
    className: 'p-4',
    child: WText('Hello from Popover!'),
  ),
)
```

<a name="constructor"></a>
## Constructor

```dart
const WPopover({
  Key? key,
  required PopoverTriggerBuilder triggerBuilder,
  required PopoverContentBuilder contentBuilder,
  PopoverController? controller,
  bool enableTriggerOnTap = true,
  String? semanticLabel,
  PopoverAlignment alignment = PopoverAlignment.bottomLeft,
  String? className,
  Offset offset = const Offset(0, 4),
  double maxHeight = 400,
  double? width,
  double? maxWidth,
  bool disabled = false,
  bool closeOnContentTap = false,
  bool closeOnOutsideTap = true,
  bool consumeOutsideTap = false,
  VoidCallback? onOpen,
  VoidCallback? onClose,
  bool autoFlip = true,
})
```

<a name="props"></a>
## Props

| Prop | Type | Default | Description |
|:-----|:-----|:--------|:------------|
| `triggerBuilder` | `PopoverTriggerBuilder` | **Required** | Builder for the trigger widget. Receives `isOpen` and `isHovering` states; `hover:`, `focus:` and `disabled:` classes on the trigger also follow the popover. |
| `contentBuilder` | `PopoverContentBuilder` | **Required** | Builder for the popover content. Receives a `close` callback. |
| `className` | `String?` | `null` | Wind utility classes for the popover container styling. |
| `controller` | `PopoverController?` | `null` | Optional controller for programmatic show/hide/toggle. |
| `alignment` | `PopoverAlignment` | `bottomLeft` | Where to position the popover relative to the trigger. |
| `offset` | `Offset` | `Offset(0, 4)` | Gap between the trigger and the popover. |
| `maxHeight` | `double` | `400` | Maximum height for the overlay. Content taller than this does not scroll by itself: give the popover `overflow-y-auto` (or build the content on a scroll view). With `autoFlip` on, the overlay is also capped at the room left on its side of the trigger, so it never runs off the window. |
| `width` | `double?` | `null` | Pins the overlay to a fixed width (like `WSelect`'s `menuWidth`). Overrides a `w-*` token in `className`. |
| `maxWidth` | `double?` | `null` | Upper bound for the overlay width. Falls back to a `max-w-*` token, then to the width of the `Overlay` the panel opens in (the `MediaQuery` width with `autoFlip` off), so the overlay never stretches off-screen. Ignored when a fixed `width` (or `w-*`) is set. |
| `enableTriggerOnTap` | `bool` | `true` | Whether tapping the trigger toggles the popover. |
| `semanticLabel` | `String?` | `null` | Accessible name of the trigger, for a trigger with no visible text such as an icon-only bell or avatar. It is read in front of any visible trigger text. Applies only when `enableTriggerOnTap` is `true`; see [Event Handling](#event-handling). |
| `closeOnContentTap` | `bool` | `false` | Whether tapping inside the content closes the popover. |
| `closeOnOutsideTap` | `bool` | `true` | Whether a tap outside the panel closes the popover. With `false` the panel stays open on an outside tap and still closes through the controller, the trigger, Escape and the `close` callback of `contentBuilder`. |
| `consumeOutsideTap` | `bool` | `false` | Whether the outside tap that closes the popover is kept from the widget below it. Gesture detectors below see nothing; a raw `Listener` still gets the pointer down, and a screen reader's activation is not stopped. No effect while `closeOnOutsideTap` is `false`. |
| `disabled` | `bool` | `false` | When true, the trigger will not respond to interactions and is not a Tab stop. |
| `onOpen` | `VoidCallback?` | `null` | Callback fired when the popover is opened. |
| `onClose` | `VoidCallback?` | `null` | Callback fired when the popover is closed. |
| `autoFlip` | `bool` | `true` | When true, the popover flips its alignment to the opposite side if the natural position would render off-screen, and is held inside the viewport: pulled in horizontally (by its `width` or `w-*`, else by the width it measured when it opened), and capped vertically at the room on its side (the content needs `overflow-y-auto` or a scroll view to scroll). The viewport is the `Overlay` the panel opens in (the window, unless a nested `Overlay` or navigator is smaller), measured against the trigger, so a scaling ancestor does not move the panel. A nested `Overlay` therefore needs room for the panel: one barely larger than the trigger clips it. It never shrinks the panel: a fixed `width` (or `w-*`) wider than the screen still spills off it, so constrain fixed widths yourself. |

<a name="layout-modes"></a>
## Layout Modes

While `WPopover` itself isn't a layout container, it supports various **Alignment Modes** to determine how the overlay is positioned relative to the trigger.

### Alignment

`WPopover` intelligently "flips" the alignment if the requested position would cause the overlay to overflow the screen edges. Both flips go by the panel's real size, its height capped at `maxHeight`: the panel is laid out once, unpainted, on its first frame open, so a short menu near the foot of a phone screen still opens on its requested side when it fits there, and a menu wider than its trigger stays inside the window. When neither side has room for the panel, it keeps the roomier side and shrinks to the space there, 8 pixels short of the edge, so a tall menu scrolls instead of running off a small window. The content has to be able to scroll for that: give the popover `overflow-y-auto` (or build the content on a scroll view), or a plain column overflows once capped.

An open panel follows its trigger through a scroll, a page transition and an outer popover that moves, and it is held inside the window again wherever the trigger stops, with the side it opened on kept. While the trigger is not painted (a page faded out, `opacity-0`) the panel is hidden too.

- A trigger that is shown only on hover (`opacity-0 hover:opacity-100`) hides its own menu once the pointer goes to the menu. Keep the trigger visible while `isOpen` is true.
- The panel's height cap follows the room left at the trigger, so a panel that cannot scroll overflows when its trigger nears the window's edge. Give it `overflow-y-auto`.

<x-preview path="widgets/w_popover_alignment" size="md" source="example/lib/pages/widgets/w_popover_alignment.dart"></x-preview>

| Alignment | Description |
|:----------|:------------|
| `bottomLeft` | Below trigger, aligned to left edge (Default). |
| `bottomRight` | Below trigger, aligned to right edge. |
| `bottomCenter` | Below trigger, centred horizontally. |
| `topLeft` | Above trigger, aligned to left edge. |
| `topRight` | Above trigger, aligned to right edge. |
| `topCenter` | Above trigger, centred horizontally. |

<a name="event-handling"></a>
## Event Handling

The `triggerBuilder` provides the `isOpen` and `isHovering` states, allowing you to reactively style the trigger. The `contentBuilder` provides a `close` callback to dismiss the popover from within the content (e.g., when a menu item is clicked).

When `enableTriggerOnTap` is `true` (the default), tapping the trigger toggles the popover, and this works even when the trigger is an interactive widget that owns its own `onTap` (a `WButton` or `WAnchor`): the trigger's own callback and the popover toggle both fire on the same tap. Set `enableTriggerOnTap: false` for manual control via a `PopoverController`.

```dart
WPopover(
  triggerBuilder: (context, isOpen, isHovering) => WDiv(
    className: 'p-2 rounded ${isOpen ? "bg-blue-100" : "bg-gray-100"}',
    child: WText(isOpen ? 'Active' : 'Idle'),
  ),
  contentBuilder: (context, close) => WButton(
    onTap: close,
    child: Text('Click to Close'),
  ),
)
```

An icon-only trigger has no visible text to name it, so give `semanticLabel` the name a screen reader should announce. The label names the trigger's button node and applies only while `enableTriggerOnTap` is `true`. A trigger that also shows text is announced as the label followed by that text, so keep the label short or leave it off when the text already names the control. With `false` the popover adds no node of its own, so label your own trigger instead, through `WButton(semanticLabel:)` or `WAnchor(semanticLabel:)` (a second `Semantics` here would duplicate the node of a `WButton` trigger). The same node reports `expanded`, which is `true` while the panel is open.

```dart
WPopover(
  semanticLabel: 'Notifications',
  triggerBuilder: (context, isOpen, isHovering) => WButton(
    onTap: () {},
    child: WIcon(Icons.notifications_outlined),
  ),
  contentBuilder: (context, close) => MyContent(),
)
```

By default a tap outside the panel closes it. Set `closeOnOutsideTap: false` for a companion panel that should stay put while the user works elsewhere on the page. The panel still closes through the controller, the trigger, Escape and the `close` callback of `contentBuilder`.

```dart
WPopover(
  closeOnOutsideTap: false,
  triggerBuilder: (context, isOpen, isHovering) => WText('Pinned panel'),
  contentBuilder: (context, close) => WButton(
    onTap: close,
    child: Text('Close'),
  ),
)
```

The tap that closes the panel also reaches whatever it lands on, so on a phone a tap meant to dismiss a menu can press a bottom navigation item in the same gesture. Set `consumeOutsideTap: true` to keep that tap from the widget below. The pointer is claimed in the gesture arena, so no `GestureDetector` below sees it, a drag that starts there included; a raw `Listener` still gets the pointer down. It covers pointer input only: a screen reader's activation of the control below still reaches it, because Flutter's `TapRegion` cannot stop a semantics action. Taps on the trigger are not outside taps and still toggle, and the option has no effect while `closeOnOutsideTap` is `false`.

```dart
WPopover(
  consumeOutsideTap: true,
  triggerBuilder: (context, isOpen, isHovering) => WText('Account'),
  contentBuilder: (context, close) => AccountMenu(onPick: close),
)
```

### Keyboard

The trigger is one Tab stop. Enter, Space, and the Android TV D-pad centre toggle the popover, through the same `ActivateIntent` a `WAnchor` answers, so the keys follow whatever the platform binds to activation. Escape closes an open popover from the trigger or from anything focused inside the panel, returns focus to the trigger, and stops there: one press closes the popover and not also the dialog or sheet holding it, and a page pushed over an open popover keeps its own Escape. While the popover is closed, Escape is left alone and reaches the app's own shortcuts, so a dialog holding a popover still closes on it. After a keyboard open, focus stays on the trigger even on the web, where the browser drops it as the panel mounts. A mouse open, and any pointer open on the web, moves focus to the trigger as well, so Escape closes a popover a click opened whatever the trigger widget is, a plain `WDiv` included; a `focus:` class stays dark until the next key, so a click lights no ring. A touch open in a phone or tablet app moves no focus, so a focused text field keeps its keyboard. Focus that is already inside the trigger, or that a page pushed from the panel takes, is left where it is. The trigger and the panel form one traversal group in widget order, so the next Tab moves into the panel, top to bottom, whether it opened below the trigger or flipped above it, and Tab past its last control leaves the popover.

A disabled popover is not a Tab stop. With `enableTriggerOnTap: false`, Enter and Space do nothing, as a tap does nothing, and Tab and the arrow keys pass the popover by to the control inside its trigger; Escape still closes a popover the controller opened.

<a name="state-variants"></a>
## State Variants

Since the popover trigger is built via `triggerBuilder`, you can apply state-based styling manually or use Wind's state prefixes if the trigger is a Wind widget like `WButton` or `WDiv`.

The popover publishes its trigger's interaction state the way a `WAnchor` does, so a plain `WDiv` trigger answers `hover:`, `focus:` and `disabled:` without an anchor of its own. Give the trigger a `focus:` class, or a keyboard user cannot see where focus is:

```dart
WPopover(
  triggerBuilder: (context, isOpen, isHovering) => WDiv(
    className: '''
      p-2 rounded-lg bg-white dark:bg-gray-800
      focus:ring-2 focus:ring-blue-500
    ''',
    child: WIcon(Icons.notifications_outlined),
  ),
  contentBuilder: (context, close) => MyContent(),
)
```

```dart
WPopover(
  triggerBuilder: (context, isOpen, isHovering) => WButton(
    // Use the isOpen boolean for manual state toggling
    className: 'p-2 rounded-lg ${isOpen ? "bg-blue-600 text-white" : "bg-white text-gray-800"}',
    child: Text('Toggle Menu'),
  ),
  contentBuilder: (context, close) => MyContent(),
)
```

<a name="styling-examples"></a>
## Styling Examples

### Custom Size and Shadow

If no width is specified in `className`, the popover uses the trigger's width as a minimum. Use sizing utilities to define a specific width.

```dart
WPopover(
  className: 'w-80 bg-white rounded-2xl shadow-2xl border border-gray-100',
  triggerBuilder: (context, isOpen, isHovering) => Icon(Icons.more_horiz),
  contentBuilder: (context, close) => MyLargeMenu(),
)
```

### Dark Mode

`WPopover` fully supports dark mode styling using the `dark:` prefix.

```dart
WPopover(
  className: 'bg-white dark:bg-gray-900 border-gray-200 dark:border-gray-800 shadow-xl',
  triggerBuilder: (context, isOpen, isHovering) => MyTrigger(),
  contentBuilder: (context, close) => MyContent(),
)
```

<a name="all-supported-classes"></a>
## All Supported Classes

The popover overlay container is a `WDiv` and supports all standard Wind utilities.

| Category | Classes |
|:---------|:--------|
| Sizing | `w-{size}`, `max-w-{size}`, `h-{size}`, `max-h-{size}` |
| Background | `bg-{color}` |
| Borders | `border`, `border-{color}`, `rounded-{size}` |
| Shadow | `shadow-{size}`, `shadow-{color}-{shade}` |
| Padding | `p-{n}`, `px-{n}`, `py-{n}` |

<a name="customizing-theme"></a>
## Customizing Theme

`WPopover` has no theme keys of its own: style the panel through `className`. Colour and spacing tokens inside `className` resolve through `WindThemeData` like any other Wind class.

When `className` is `null`, the panel uses `bg-white dark:bg-gray-800 border border-gray-200 dark:border-gray-700 rounded-xl shadow-xl`. A `className` you pass replaces that default rather than extending it.

<a name="related-documentation"></a>
## Related Documentation

- [WSelect - A high-level dropdown built using WPopover](./w-select.md)
- [WDiv - The base container widget](../widgets/w-div.md)
- [WAnchor - Useful for interactive elements inside the popover](./w-anchor.md)

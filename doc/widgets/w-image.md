# WImage

The `WImage` widget brings utility-first styling to images in Flutter, providing HTML-like semantics with Tailwind-inspired classes for sizing, object fitting, and decoration.

- [Basic Usage](#basic-usage)
- [Constructor](#constructor)
- [Props](#props)
- [Layout Modes](#layout-modes)
- [Loading and Fade](#loading-and-fade)
- [Event Handling](#event-handling)
- [State Variants](#state-variants)
- [Styling Examples](#styling-examples)
- [All Supported Classes](#all-supported-classes)
- [Customizing Theme](#customizing-theme)
- [Related Documentation](#related-documentation)

<x-preview path="images/image_basic" size="md" source="example/lib/pages/images/image_basic.dart"></x-preview>

```dart
WImage(
  src: 'https://images.unsplash.com/photo-1441974231531-c6227db76b6e',
  alt: 'Forest landscape',
  className: 'w-96 h-64 object-cover rounded-xl',
)
```

<a name="basic-usage"></a>
## Basic Usage

The `WImage` widget handles both network and asset images. For network images, simply provide the URL to the `src` property. For asset images, use the `asset://` prefix.

```dart
// Network Image
WImage(
  src: 'https://example.com/image.jpg',
  className: 'w-32 h-32 rounded-full',
)

// Asset Image
WImage(
  src: 'asset://assets/images/logo.png',
  className: 'w-12 h-12',
)
```

<a name="constructor"></a>
## Constructor

```dart
const WImage({
  Key? key,
  String? src,
  ImageProvider? image,
  String? alt,
  String? className,
  Set<String>? states,
  Widget? placeholder,
  ImageErrorBuilder? errorBuilder,
  Widget Function(BuildContext, Widget, ImageChunkEvent?)? loadingBuilder,
  ImageFrameBuilder? frameBuilder,
  VoidCallback? onLoaded,
  void Function(Object error, StackTrace? stackTrace)? onError,
})
```

<a name="props"></a>
## Props

| Prop | Type | Default | Description |
|:-----|:-----|:--------|:------------|
| `src` | `String?` | `null` | Image source URL. Prefix with `asset://` for local assets. |
| `image` | `ImageProvider?` | `null` | Direct ImageProvider (e.g., `NetworkImage`, `FileImage`). |
| `alt` | `String?` | `null` | Alternative text for accessibility (semantic label). |
| `className` | `String?` | `null` | Wind utility classes for sizing, fit, and decoration. |
| `states` | `Set<String>?` | `null` | Custom states for dynamic styling. |
| `placeholder` | `Widget?` | `null` | Widget shown until the first frame, on every source. Ignored when `loadingBuilder` or `frameBuilder` is set. |
| `errorBuilder` | `ImageErrorBuilder?` | `null` | Custom builder for error handling. |
| `loadingBuilder` | `Widget Function(BuildContext, Widget, ImageChunkEvent?)?` | `null` | Custom builder for loading indicators, passed to `Image` on every source. Takes precedence over `placeholder`. |
| `frameBuilder` | `ImageFrameBuilder?` | `null` | Passed to `Image` on every source. It owns the frame look: Wind draws no placeholder and no fade. |
| `onLoaded` | `VoidCallback?` | `null` | Called once per load, after the frame that has its first image. |
| `onError` | `void Function(Object, StackTrace?)?` | `null` | Called once per load, after the frame in which it failed. |

> [!NOTE]
> Either `src` or `image` must be provided. If both are provided, `image` takes precedence.
>
> `WImage` declares its own `ImageLoadingBuilder` typedef with the same shape as Flutter's, so naming it in a file that also imports Flutter's widgets library is an ambiguous import. Spell out the function type, as in the constructor above.

<a name="layout-modes"></a>
## Layout Modes

`WImage` supports common image layout utilities to control how the image is resized and fitted within its container. A fixed `w-{n}` or `h-{n}` sets that size. A fraction (`w-full`, `h-full`, `w-1/2`) takes its share of an axis the parent bounds, and the `min-*` and `max-*` of that axis cut it, so `w-full max-w-sm` stops at 384px. A limit on an axis without such a fraction does nothing.

An axis the parent does not bound has no share to take. It follows the aspect ratio of the image when the other axis is set, as `height: auto` does in CSS, and is the image's own size otherwise. A column bounds no height, so `w-full` makes a square image there as high as the column is wide: give the image a height too (`w-full h-30`).

A `Row` gives a child that takes no flex an unbounded width. A `flex` row expands an image with a bare `w-full`, given as `child:` or under `children:`; a `w-1/2` or a prefixed `md:w-full` has no share to take there, so wrap it in a `flex-1 place-items-center` box, which bounds the width and leaves the image free inside it.

A breakpoint, `dark:` or platform prefix that adds or takes away such a fraction keeps the image mounted.

```dart
WDiv(
  className: 'w-full h-30 place-items-center',
  child: WImage(src: 'asset://assets/photo.jpg', className: 'w-full h-full object-cover'),
)
```

### Object Fit

Control how the image content should be resized to fit its container using `object-{fit}` classes.

<x-preview path="widgets/w_image_fit" size="md" source="example/lib/pages/widgets/w_image_fit.dart"></x-preview>

```dart
WImage(
  src: 'https://example.com/photo.jpg',
  className: 'w-64 h-64 object-contain bg-gray-200',
)
```

### Object Position

`object-cover` centres the crop, so in a short, wide banner the upper part of a tall photo (a face, a skyline) is cut off. Choose which part stays in view with `object-{position}` classes: `object-top`, `object-bottom`, `object-left`, `object-right`, `object-left-top`, `object-left-bottom`, `object-right-top`, `object-right-bottom` and `object-center` (the default). They combine with every fit class and map to the matching Flutter `Alignment` on the image.

<x-preview path="widgets/w_image_fit" size="md" source="example/lib/pages/widgets/w_image_fit.dart"></x-preview>

```dart
WImage(
  src: 'https://example.com/backdrop.jpg',
  className: 'w-96 h-40 object-cover object-top',
)
```

> [!NOTE]
> Like the `object-{fit}` classes, position classes are read straight off `className`: the first match wins and prefixed forms such as `md:object-top` or `hover:object-bottom` are not applied.

### Aspect Ratio

Ensure the image maintains a specific aspect ratio regardless of its content dimensions.

<x-preview path="widgets/w_image_ratio" size="md" source="example/lib/pages/widgets/w_image_ratio.dart"></x-preview>

```dart
WImage(
  src: 'https://example.com/banner.jpg',
  className: 'w-96 aspect-video object-cover',
)
```

<a name="loading-and-fade"></a>
## Loading and Fade

The `placeholder` stands in until the first frame, for a network `src`, an `asset://` path and an `image` provider alike. Add a `duration-*` class, with an optional `ease-*`, to fade the image in over it. The fade also runs without a placeholder; without `duration-*` the image replaces the placeholder at the first frame.

<x-preview path="images/image_basic" size="md" source="example/lib/pages/images/image_basic.dart"></x-preview>

```dart
WImage(
  src: 'https://example.com/photo.jpg',
  className: 'w-64 h-40 rounded-xl object-cover duration-300 ease-out',
  placeholder: const WImage(src: 'asset://assets/images/plate.png'),
)
```

An image that is already loaded shows at once, and so does any image when the platform asks for less motion (`MediaQuery.disableAnimations` or iOS Reduce Motion) or its ticker is off (`TickerMode`).

The placeholder and the image share one box, clipped and sized alike. Give the `WImage` a size (`w-*` and `h-*`, or a sized parent) so nothing moves when the image arrives: without one, the box follows the placeholder first and the image after.

While the placeholder stands in, it takes the taps and a screen reader meets it; from the first frame on the image takes them and the reader meets the image and its `alt`. It never meets both.

When the load fails, the `errorBuilder` replaces the placeholder. Without one, Flutter's own error handling applies: a debug build draws its error box, a release or profile build keeps the placeholder.

<a name="event-handling"></a>
## Event Handling

`onLoaded` and `onError` tell the app that the first frame arrived or that the load failed. Both run once per load, after the frame, so they may call `setState`. A new source reports again, and so does a retry: `Image` loads a failed network image again by itself, for instance when its route comes back into view. `onError` does not handle the error: without an `errorBuilder`, Flutter still reports it.

Keep an `ImageProvider` of your own that has no `==` in a field: when it is also its own cache key, one built inline in `build` loads again on every rebuild, and a `setState` in `onLoaded` then loops.

```dart
WImage(
  src: 'https://example.com/photo.jpg',
  className: 'w-64 h-40',
  onLoaded: () => setState(() => _isLoaded = true),
  onError: (error, stackTrace) => setState(() => _hasFailed = true),
  errorBuilder: (context, error, stackTrace) => const SizedBox.shrink(),
)
```

A `frameBuilder` gives you Flutter's own hook on every source, in place of the placeholder and the fade.

`WImage` is a display-only widget and does not include built-in gesture handlers. To make an image interactive, wrap it in a `WAnchor` or `WButton`.

```dart
WAnchor(
  onTap: () => print('Image clicked!'),
  child: WImage(
    src: 'https://example.com/avatar.jpg',
    className: 'w-12 h-12 rounded-full hover:opacity-80',
  ),
)
```

<a name="state-variants"></a>
## State Variants

You can use state prefixes to change the image's appearance based on parent state or custom state sets.

`WImage` has no anchor of its own, so `hover:` only fires when an ancestor publishes state (`WAnchor`, `WButton`, `WPopover`).

```dart
WAnchor(
  onTap: () {},
  child: WImage(
    src: 'https://example.com/photo.jpg',
    className: 'w-64 h-40 opacity-100 hover:opacity-75',
  ),
)
```

<a name="styling-examples"></a>
## Styling Examples

### Profile Avatars

Creating circular avatars with borders.

```dart
WImage(
  src: 'https://example.com/user.jpg',
  className: 'w-16 h-16 rounded-full border-2 border-white dark:border-gray-800 object-cover',
)
```

### Rounded Cards

Using a specific border radius on the top corners.

```dart
WImage(
  src: 'https://example.com/thumbnail.jpg',
  className: 'w-80 h-48 rounded-t-lg object-cover',
)
```

<a name="all-supported-classes"></a>
## All Supported Classes

| Category | Classes |
|:---------|:--------|
| Sizing | `w-{size}`, `h-{size}` |
| Object Fit | `object-cover`, `object-contain`, `object-fill`, `object-none`, `object-scale-down` |
| Object Position | `object-top`, `object-bottom`, `object-left`, `object-right`, `object-left-top`, `object-left-bottom`, `object-right-top`, `object-right-bottom`, `object-center` |
| Aspect Ratio | `aspect-square`, `aspect-video`, `aspect-{ratio}` |
| Borders | `border`, `border-{width}`, `border-{color}`, `rounded-{size}` |
| Effects | `opacity-{n}`, `grayscale`, `backdrop-blur-{size}`, `backdrop-saturate-{n}` |
| Fade-in | `duration-{ms}`, `ease-{curve}` |

`WImage` does not apply `shadow-*` classes. To cast a shadow, put the image inside a `WDiv` that carries the shadow.

`hidden`, behind any prefix too, takes the widget out: no room, nothing painted and nothing announced.

```dart
WImage(src: url, className: 'hidden md:block w-24 h-24');
```

<a name="customizing-theme"></a>
## Customizing Theme

The default spacing, border radius, and colours used by `WImage` are controlled via `WindThemeData`.

```dart
WindThemeData(
  borderRadius: {
    'xl': 12.0,
  },
  // WImage also respects the default spacing scale for w-* and h-* classes
)
```

<a name="related-documentation"></a>
## Related Documentation

- [WDiv](./w-div.md) - The fundamental layout container.
- [WSvg](./w-svg.md) - For vector-based graphics.
- [WIcon](./w-icon.md) - For system and custom icons.

import 'package:flutter/widgets.dart';

import '../parser/class_tokens.dart';
import '../parser/wind_parser.dart';
import '../parser/wind_state_shape.dart';
import '../parser/wind_style.dart';
import '../state/wind_motion_scope.dart';
import '../utils/wind_logger.dart';
import '../utils/wind_perf_counters.dart';
import 'wind_grayscale.dart';

/// Signature for building a custom error widget.
typedef ImageErrorBuilder = Widget Function(
  BuildContext context,
  Object error,
  StackTrace? stackTrace,
);

/// Signature for building a custom loading widget.
typedef ImageLoadingBuilder = Widget Function(
  BuildContext context,
  Widget child,
  ImageChunkEvent? loadingProgress,
);

/// **The Utility-First Image Component**
///
/// `WImage` brings HTML `<img>` semantics to Flutter with Tailwind-like
/// utility classes for styling.
///
/// ### Supported Features:
/// - **Sources:** Network URLs or `asset://` paths
/// - **Sizing:** fixed `w-32`, `h-32` (a fractional `w-full` or a `max-w-*` /
///   `min-h-*` constraint is not applied; give the image a sized parent)
/// - **Fit:** `object-cover`, `object-contain`, `object-fill`
/// - **Position:** `object-top`, `object-left-bottom`, `object-center`, ...
/// - **Aspect Ratio:** `aspect-video`, `aspect-square`, `aspect-[4/3]`
/// - **Decoration:** `rounded-lg`, `border-2`, `opacity-90`, `grayscale`
///   (`shadow-*` is not applied)
///
/// ### Loading:
/// The [placeholder] stands in until the first frame, on every source. A
/// `duration-*` (with an optional `ease-*`) fades the image in over it; an
/// already loaded image, and any image under reduced motion, cuts in.
///
/// ### Example Usage:
///
/// ```dart
/// WImage(
///   src: 'https://example.com/photo.jpg',
///   alt: 'User Avatar',
///   className: 'w-24 h-24 rounded-full object-cover border-2 border-white dark:border-slate-800',
/// )
/// ```
///
/// ### Asset Image:
///
/// ```dart
/// WImage(
///   src: 'asset://assets/images/logo.png',
///   className: 'w-24 h-24',
/// )
/// ```
class WImage extends StatelessWidget {
  /// The image source URL.
  ///
  /// For network images, use a standard URL.
  /// For asset images, prefix with `asset://` (e.g., `asset://assets/logo.png`)
  final String? src;

  /// The image provider.
  ///
  /// If `src` is provided, it will be used to create an `ImageProvider`.
  /// If `image` is provided, it will be used as the image source.
  final ImageProvider? image;

  /// Alternative text for accessibility.
  final String? alt;

  /// Tailwind-like utility classes for styling.
  ///
  /// Supports:
  /// - **Dimensions:** fixed `w-64`, `h-64` (`w-full`, `max-w-*` and `min-h-*`
  ///   are not applied)
  /// - **Object Fit:** `object-cover` (default), `object-contain`
  /// - **Object Position:** `object-top`, `object-bottom`, `object-left`,
  ///   `object-right`, the four corners (`object-left-top`, ...) and
  ///   `object-center` (default)
  /// - **Aspect Ratio:** `aspect-video`, `aspect-square`
  /// - **Appearance:** `rounded-lg`, `border`, `opacity-75` (`shadow-*` is not
  ///   applied)
  ///
  /// Example: `'w-64 aspect-video object-cover rounded-xl'`
  final String? className;

  /// Custom states for dynamic styling.
  final Set<String>? states;

  /// Widget shown until the first frame. A [loadingBuilder] or [frameBuilder]
  /// takes its place.
  final Widget? placeholder;

  /// Builder for custom error handling.
  final ImageErrorBuilder? errorBuilder;

  /// Builder for custom loading indicator, passed to [Image.loadingBuilder].
  final ImageLoadingBuilder? loadingBuilder;

  /// Passed to [Image.frameBuilder] on every source path. It owns the frame
  /// look: with it, Wind draws no [placeholder] and no fade.
  final ImageFrameBuilder? frameBuilder;

  /// Called once per source after the frame that has its first image, so the
  /// receiver may call `setState`.
  final VoidCallback? onLoaded;

  /// Called once per source after the frame in which the load failed. Flutter's
  /// own error handling is unchanged by it.
  final void Function(Object error, StackTrace? stackTrace)? onError;

  /// Creates a new [WImage] instance.
  const WImage({
    super.key,
    this.src,
    this.image,
    this.alt,
    this.className,
    this.states,
    this.placeholder,
    this.errorBuilder,
    this.loadingBuilder,
    this.frameBuilder,
    this.onLoaded,
    this.onError,
  }) : assert(src != null || image != null);

  /// Check if the source is an asset image
  bool get _isAsset => src != null && src!.startsWith('asset://');

  /// Get the actual path for asset images
  String get _assetPath => src != null ? src!.replaceFirst('asset://', '') : '';

  @override
  Widget build(BuildContext context) {
    WindPerfCounters.recordWidgetBuild('WImage');

    // Parse styles from className
    final ({WindStyle style, WindStateShape? shape}) parsed = className != null
        ? WindParser.parseWithShape(className!, context, states: states)
        : (style: const WindStyle(), shape: null);
    final WindStyle styles = parsed.style;

    // Parse object-fit from className
    final BoxFit fit = _parseObjectFit(className);

    // Parse object-position from className
    final Alignment alignment = _parseObjectPosition(className);

    // Build the image widget, one constructor for every source so that each
    // takes the same builders.
    final ImageProvider provider =
        image ?? (_isAsset ? AssetImage(_assetPath) : NetworkImage(src!));
    Widget imageWidget = Image(
      image: provider,
      fit: fit,
      alignment: alignment,
      semanticLabel: alt,
      errorBuilder: errorBuilder,
      loadingBuilder: loadingBuilder,
      frameBuilder:
          frameBuilder ?? _revealBuilder(context, styles, parsed.shape),
    );

    // Apply decoration (rounded corners) immediately via ClipRRect
    final BorderRadius borderRadius =
        (styles.decoration?.borderRadius as BorderRadius?) ?? BorderRadius.zero;

    if (styles.decoration != null && borderRadius != BorderRadius.zero) {
      WindPerfCounters.recordWrapperEmission('ClipRRect');
      imageWidget = ClipRRect(borderRadius: borderRadius, child: imageWidget);
    }

    // Apply border
    if (styles.decoration != null) {
      WindPerfCounters.recordWrapperEmission('Container');
      imageWidget = Container(
        decoration: styles.decoration,
        child: imageWidget,
      );
    }

    // Apply aspect ratio (must be inside sized container)
    if (styles.aspectRatio != null) {
      WindPerfCounters.recordWrapperEmission('AspectRatio');
      imageWidget = AspectRatio(
        aspectRatio: styles.aspectRatio!,
        child: imageWidget,
      );
    }

    // Apply sizing (outermost wrapper to provide constraints)
    if (styles.width != null || styles.height != null) {
      WindPerfCounters.recordWrapperEmission('SizedBox');
      imageWidget = SizedBox(
        width: styles.width,
        height: styles.height,
        child: imageWidget,
      );
    }

    imageWidget = wrapWithGrayscale(styles: styles, child: imageWidget);

    // Apply opacity, held at full while a state that fades the image is off:
    // adding the wrapper would mount the image again.
    final double? opacity =
        styles.opacity ?? ((parsed.shape?.opacity ?? false) ? 1.0 : null);
    if (opacity != null) {
      WindPerfCounters.recordWrapperEmission('Opacity');
      imageWidget = Opacity(opacity: opacity, child: imageWidget);
    }

    // Logger integration
    final logger = WindLogger(
      debug: styles.debug,
      widgetName: runtimeType.toString(),
    );

    if (styles.debug) {
      logger.logStep("ClassName", "'$className'");
      logger.logStep("Source", "'$src'");
      logger.setCoreWidget(
        _isAsset ? "Image.asset('$_assetPath')" : "Image.network('$src')",
      );
      logger.setFinalStyles(styles);
      if (styles.width != null || styles.height != null) {
        logger.wrapWith("SizedBox", "w: ${styles.width}, h: ${styles.height}");
      }
      if (styles.decoration?.borderRadius != null) {
        logger.wrapWith(
          "ClipRRect",
          "radius: ${styles.decoration!.borderRadius}",
        );
      }
      logger.printFinalCode();
    }

    return _ImageEvents(
      image: provider,
      onLoaded: onLoaded,
      onError: onError,
      child: imageWidget,
    );
  }

  /// The [Image.frameBuilder] that draws the [placeholder] and the fade, or null
  /// when neither is asked for.
  ImageFrameBuilder? _revealBuilder(
    BuildContext context,
    WindStyle styles,
    WindStateShape? shape,
  ) {
    final Widget? standIn = loadingBuilder == null ? placeholder : null;
    // A `duration-*` that only a state brings holds the fade's place in every
    // state, or the toggle would mount the image again.
    final bool fades =
        styles.transitionDuration != null || (shape?.transition ?? false);
    if (standIn == null && !fades) return null;

    final Duration duration = wMotionDuration(
      context,
      styles.transitionDuration,
    );
    final Curve curve = styles.transitionCurve ?? Curves.linear;

    return (_, child, frame, wasSynchronouslyLoaded) => _ImageReveal(
      isReady: frame != null,
      duration: wasSynchronouslyLoaded ? Duration.zero : duration,
      curve: curve,
      placeholder: standIn,
      child: child,
    );
  }

  /// Parse object-fit classes from className
  BoxFit _parseObjectFit(String? className) {
    if (className == null) return BoxFit.cover;

    for (final cls in classTokens(className)) {
      switch (cls) {
        case 'object-cover':
          return BoxFit.cover;
        case 'object-contain':
          return BoxFit.contain;
        case 'object-fill':
          return BoxFit.fill;
        case 'object-none':
          return BoxFit.none;
        case 'object-scale-down':
          return BoxFit.scaleDown;
      }
    }
    return BoxFit.cover; // Default like CSS background-size: cover
  }

  /// Parse object-position classes from className.
  ///
  /// Read off the raw className like [_parseObjectFit]: the first matching
  /// token wins and prefixed forms (`md:object-top`) are not consulted.
  Alignment _parseObjectPosition(String? className) {
    if (className == null) return Alignment.center;

    for (final cls in classTokens(className)) {
      switch (cls) {
        case 'object-bottom':
          return Alignment.bottomCenter;
        case 'object-center':
          return Alignment.center;
        case 'object-left':
          return Alignment.centerLeft;
        case 'object-left-bottom':
          return Alignment.bottomLeft;
        case 'object-left-top':
          return Alignment.topLeft;
        case 'object-right':
          return Alignment.centerRight;
        case 'object-right-bottom':
          return Alignment.bottomRight;
        case 'object-right-top':
          return Alignment.topRight;
        case 'object-top':
          return Alignment.topCenter;
      }
    }
    return Alignment.center; // Default like CSS object-position: 50% 50%
  }
}

/// [placeholder] until the image is ready, then the image fading in over it.
class _ImageReveal extends StatefulWidget {
  const _ImageReveal({
    required this.isReady,
    required this.duration,
    required this.curve,
    required this.placeholder,
    required this.child,
  });

  /// The image has its first frame.
  final bool isReady;

  /// How long the fade runs; zero cuts the image in.
  final Duration duration;
  final Curve curve;
  final Widget? placeholder;
  final Widget child;

  @override
  State<_ImageReveal> createState() => _ImageRevealState();
}

class _ImageRevealState extends State<_ImageReveal>
    with SingleTickerProviderStateMixin {
  late final AnimationController _fade;

  @override
  void initState() {
    super.initState();
    final bool cut = widget.isReady && widget.duration == Duration.zero;
    _fade =
        AnimationController(
          vsync: this,
          duration: widget.duration,
          value: cut ? 1 : 0,
        )..addStatusListener((status) {
          // The placeholder goes once the image covers it.
          if (status.isCompleted) setState(() {});
        });
    if (widget.isReady && !cut) _fade.forward();
  }

  @override
  void didUpdateWidget(_ImageReveal oldWidget) {
    super.didUpdateWidget(oldWidget);
    _fade.duration = widget.duration;

    if (!widget.isReady) {
      // A new source starts over.
      _fade.value = 0;
    } else if (widget.duration == Duration.zero) {
      _fade.value = 1;
    } else if (!oldWidget.isReady) {
      _fade.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _fade.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Widget image = FadeTransition(
      opacity: _fade.drive(CurveTween(curve: widget.curve)),
      alwaysIncludeSemantics: true,
      child: widget.child,
    );
    final Widget? placeholder = widget.placeholder;
    if (placeholder == null) return image;

    // One of the two is in the semantics tree at a time, and both keep their
    // slot, so neither is mounted again when the frame arrives.
    final double? fill = widget.isReady ? 0 : null;

    return Stack(
      alignment: Alignment.topLeft,
      fit: StackFit.passthrough,
      children: [
        if (!_fade.isCompleted)
          // Sizes the box until the image is there, then fills the image's.
          Positioned(
            key: const ValueKey<String>('placeholder'),
            left: fill,
            top: fill,
            right: fill,
            bottom: fill,
            child: ExcludeSemantics(
              excluding: widget.isReady,
              child: placeholder,
            ),
          ),
        ExcludeSemantics(
          key: const ValueKey<String>('image'),
          excluding: !widget.isReady,
          child: image,
        ),
      ],
    );
  }
}

/// Reports the first frame or the failure of [image], after the frame it arrives
/// in. It is in the tree with or without a callback, so setting or clearing one
/// mounts nothing again.
class _ImageEvents extends StatefulWidget {
  const _ImageEvents({
    required this.image,
    required this.onLoaded,
    required this.onError,
    required this.child,
  });

  final ImageProvider image;
  final VoidCallback? onLoaded;
  final void Function(Object error, StackTrace? stackTrace)? onError;
  final Widget child;

  @override
  State<_ImageEvents> createState() => _ImageEventsState();
}

class _ImageEventsState extends State<_ImageEvents> {
  late final DisposableBuildContext<_ImageEventsState> _scrollContext;
  ImageStream? _stream;
  ImageStreamListener? _listener;

  @override
  void initState() {
    super.initState();
    _scrollContext = DisposableBuildContext<_ImageEventsState>(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _follow();
  }

  @override
  void didUpdateWidget(_ImageEvents oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.image != oldWidget.image || _stream == null) _follow();
  }

  @override
  void dispose() {
    _stopListening();
    _scrollContext.dispose();
    super.dispose();
  }

  /// Listens to a source not listened to yet. Nothing is resolved for a
  /// [WImage] that never had a callback.
  void _follow() {
    if (_stream == null && widget.onLoaded == null && widget.onError == null) {
      return;
    }

    // Resolved, and told apart from the last source, as [Image] does both.
    final ImageStream stream = ScrollAwareImageProvider<Object>(
      context: _scrollContext,
      imageProvider: widget.image,
    ).resolve(createLocalImageConfiguration(context));
    if (stream.key == _stream?.key) return;

    _stopListening();
    _stream = stream;
    _listener = ImageStreamListener(
      (info, _) {
        info.dispose();
        _report(stream, () => widget.onLoaded?.call());
      },
      onError: (error, stackTrace) {
        _report(stream, () => widget.onError?.call(error, stackTrace));
        // Rethrown so that this listener does not count as having handled the
        // error, which would keep Flutter from reporting it.
        Error.throwWithStackTrace(error, stackTrace ?? StackTrace.empty);
      },
    );
    stream.addListener(_listener!);
  }

  void _report(ImageStream stream, VoidCallback callback) {
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        // Stopped here and not in the listener: a cached image answers before
        // [Image] has subscribed, and dropping the only listener then would
        // dispose a load the cache does not hold.
        if (!mounted || _listener == null || stream != _stream) return;
        _stopListening();
        callback();
      })
      ..ensureVisualUpdate();
  }

  void _stopListening() {
    final ImageStreamListener? listener = _listener;
    if (listener != null) _stream!.removeListener(listener);
    _listener = null;
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

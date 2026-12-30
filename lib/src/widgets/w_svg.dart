import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../parser/wind_parser.dart';
import '../parser/wind_state_shape.dart';
import '../parser/wind_style.dart';
import '../utils/wind_logger.dart';
import '../utils/wind_perf_counters.dart';
import 'wind_grayscale.dart';

/// **The Utility-First SVG Component**
///
/// `WSvg` brings HTML SVG semantics to Flutter with Tailwind-like utility
/// classes for styling. Like `WIcon`, it inherits color/size from parent styles.
///
/// ### Supported Features:
/// - **Sources:** Asset paths (`WSvg(src: ...)`) or raw strings (`WSvg.string(...)`)
/// - **Coloring:** `fill-blue-500`, `stroke-red-500`, `text-green-500` (fallback)
/// - **Sizing:** `w-6`, `h-6`, `text-xl`
/// - **Effects:** `opacity-50` and `grayscale` (animated when a `duration-*`
///   is set)
///
/// WSvg applies no animation, transform or stroke width: `animate-*`,
/// `scale-*` and `stroke-2` have no effect here. A `stroke-*` class is read as
/// a colour, so a width such as `stroke-2` resolves to no colour and replaces
/// an earlier `stroke-blue-500`. State variants such as `hover:` only apply
/// under a `WAnchor` ancestor, or through the `states` parameter.
///
/// ### Example Usage:
///
/// ```dart
/// WAnchor(
///   onTap: () {},
///   child: WSvg(
///     src: 'assets/icons/star.svg',
///     className: 'fill-yellow-500 hover:fill-yellow-400 w-6 h-6',
///   ),
/// )
/// ```
///
/// ### Outlined Icons Example:
///
/// ```dart
/// WSvg.string(
///   '<svg>...</svg>',
///   className: 'stroke-blue-500 w-8 h-8',
/// )
/// ```
class WSvg extends StatelessWidget {
  /// The asset path to the SVG file.
  final String? src;

  /// Raw SVG string content.
  final String? svgString;

  /// Tailwind-like utility classes for styling.
  ///
  /// Supports:
  /// - **Fill:** `fill-red-500`
  /// - **Stroke:** `stroke-blue-500`
  /// - **Size:** `w-6 h-6` or `text-xl`
  /// - **Fallback:** `text-gray-500` (applies to fill if no fill specified)
  ///
  /// Example: `'fill-current text-blue-500 w-8 h-8'`
  final String? className;

  /// Custom states for dynamic styling.
  final Set<String>? states;

  /// Semantic label for accessibility.
  final String? semanticsLabel;

  /// Creates a [WSvg] from an asset path.
  const WSvg({
    super.key,
    required this.src,
    this.className,
    this.states,
    this.semanticsLabel,
  }) : svgString = null;

  /// Creates a [WSvg] from a raw SVG string.
  const WSvg.string(
    String svg, {
    super.key,
    this.className,
    this.states,
    this.semanticsLabel,
  }) : svgString = svg,
       src = null;

  @override
  Widget build(BuildContext context) {
    WindPerfCounters.recordWidgetBuild('WSvg');

    // Get inherited text style from parent (like WIcon)
    final TextStyle inheritedStyle = DefaultTextStyle.of(context).style;
    WindPerfCounters.recordInheritedRead(WindInheritedRead.defaultTextStyle);
    final double? inheritedSize = inheritedStyle.fontSize;
    final Color? inheritedColor = inheritedStyle.color;

    // Parse styles from className
    final ({WindStyle style, WindStateShape? shape}) parsed = className != null
        ? WindParser.parseWithShape(className!, context, states: states)
        : (style: const WindStyle(), shape: null);
    final WindStyle styles = parsed.style;
    final WindStateShape? shape = parsed.shape;
    if (styles.isHidden) return const SizedBox.shrink();

    // Determine size: width/height > fontSize (from text-{size}) > inherited
    final double? size =
        styles.width ?? styles.height ?? styles.fontSize ?? inheritedSize;

    // Determine color priority:
    // 1. stroke-{color} (for outlined icons)
    // 2. fill-{color}
    // 3. text-{color}
    // 4. inherited from parent
    final Color? color =
        styles.strokeColor ??
        styles.fillColor ??
        styles.color ??
        inheritedColor;

    // Build the color filter: skipped entirely when `preserve-colors` is set,
    // so multi-colour SVGs (QR codes, logos) render with their own embedded colours.
    ColorFilter? colorFilter;
    if (!styles.preserveColors && color != null) {
      colorFilter = ColorFilter.mode(color, BlendMode.srcIn);
    }

    // Build the SVG widget
    Widget svgWidget;
    if (svgString != null) {
      svgWidget = SvgPicture.string(
        svgString!,
        width: size,
        height: size,
        colorFilter: colorFilter,
        semanticsLabel: semanticsLabel,
      );
    } else if (src != null) {
      svgWidget = SvgPicture.asset(
        src!,
        width: size,
        height: size,
        colorFilter: colorFilter,
        semanticsLabel: semanticsLabel,
      );
    } else {
      return const SizedBox.shrink();
    }

    // After the tint above, as a CSS filter follows the fill.
    svgWidget = wrapWithGrayscale(styles: styles, child: svgWidget);

    // Apply opacity if specified (animated when duration is set). A state that
    // sets either holds its wrapper while it is off, as `WDiv` does: swapping
    // it would mount the picture again.
    final double? opacity =
        styles.opacity ?? ((shape?.opacity ?? false) ? 1.0 : null);
    final Duration? duration =
        styles.transitionDuration ??
        ((shape?.transition ?? false) ? Duration.zero : null);
    if (opacity != null) {
      if (duration != null) {
        WindPerfCounters.recordWrapperEmission('AnimatedOpacity');
        svgWidget = AnimatedOpacity(
          duration: duration,
          curve: styles.transitionCurve ?? Curves.linear,
          opacity: opacity,
          child: svgWidget,
        );
      } else {
        WindPerfCounters.recordWrapperEmission('Opacity');
        svgWidget = Opacity(opacity: opacity, child: svgWidget);
      }
    }

    // Logger integration
    final WindLogger? logger = styles.debug
        ? WindLogger(debug: true, widgetName: runtimeType.toString())
        : null;

    if (styles.debug) {
      logger?.logStep("ClassName", "'$className'");
      if (src != null) logger?.logStep("Source", "'$src'");
      logger?.setCoreWidget("SvgPicture(${src != null ? 'asset' : 'string'})");
      logger?.setFinalStyles(styles);
      if (styles.opacity != null) {
        logger?.wrapWith("Opacity", "opacity: ${styles.opacity}");
      }
      logger?.printFinalCode();
    }

    return svgWidget;
  }
}

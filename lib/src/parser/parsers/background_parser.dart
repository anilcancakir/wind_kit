import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../theme/wind_theme_data.dart';
import '../../utils/color_utils.dart';
import '../wind_context.dart';
import '../wind_style.dart';
import 'file_image_stub.dart' if (dart.library.io) 'file_image_io.dart';
import 'wind_parser_interface.dart';

/// **Background Style Parser**
///
/// Handles all `bg-*` and gradient utility classes.
///
/// ### Supported Utility Classes:
/// - **Color:** `bg-red-500`, `bg-[#FF0000]`, `bg-red-500/50`
/// - **Image:** `bg-[url(...)]`, `bg-cover`, `bg-center`, `bg-no-repeat`
/// - **Gradient shape:** `bg-gradient-to-r`, `bg-linear-[105deg]`, `bg-radial`,
///   `bg-radial-[at_50%_30%]`
/// - **Gradient stops:** `from-red-500`, `via-white`, `to-blue-500`, and their
///   positions `from-10%`, `via-[62.5%]`, `to-90%`
///
/// Returns a [WindStyle] with a resolved `BoxDecoration`.
class BackgroundParser implements WindParserInterface {
  const BackgroundParser();

  /// Regex for background color classes.
  ///
  /// The arbitrary alternative takes 3, 4, 6 and 8 hex digits, which is
  /// exactly what [hexToColor] accepts and what `border-[#...]` already took.
  /// Nothing between them: `{3,8}` would take a five- or seven-digit typo and
  /// answer a colour nobody wrote. The four- and eight-digit forms lead with
  /// alpha (Flutter packs AARRGGBB where CSS writes RRGGBBAA), which is the
  /// only way to write a partially transparent background.
  static final _backgroundColorRegex = RegExp(
    r'^bg-(?:(?<color>[a-zA-Z0-9]+)-?(?<shade>[0-9]{0,3})|\[(?<arbitrary>#(?:[0-9a-fA-F]{3}|[0-9a-fA-F]{4}|[0-9a-fA-F]{6}|[0-9a-fA-F]{8}))\])$',
  );

  /// Regex for background image classes.
  ///
  /// The bare-bracket form (`bg-[path]`) is for asset paths and URLs only. A
  /// `#`-leading value is a color literal (`bg-[#FF0000]`), handled by
  /// [_backgroundColorRegex]; the negative lookahead keeps it out of here so
  /// an arbitrary-hex background does not also produce a bogus `AssetImage`.
  static final _backgroundImageRegex = RegExp(
    r'^bg-\[url\((.*?)\)\]$|^bg-\[(?!#)([^\]]+)\]$',
  );

  /// Map for background fit values
  static final _fitMap = <String, BoxFit>{
    'bg-cover': BoxFit.cover,
    'bg-contain': BoxFit.contain,
  };

  /// Map for background position values
  static final _alignmentMap = <String, Alignment>{
    'bg-center': Alignment.center,
    'bg-top': Alignment.topCenter,
    'bg-bottom': Alignment.bottomCenter,
    'bg-left': Alignment.centerLeft,
    'bg-right': Alignment.centerRight,
    'bg-top-left': Alignment.topLeft,
    'bg-top-right': Alignment.topRight,
    'bg-bottom-left': Alignment.bottomLeft,
    'bg-bottom-right': Alignment.bottomRight,
  };

  /// Map for background repeat values
  static final _repeatMap = <String, ImageRepeat>{
    'bg-no-repeat': ImageRepeat.noRepeat,
    'bg-repeat': ImageRepeat.repeat,
    'bg-repeat-x': ImageRepeat.repeatX,
    'bg-repeat-y': ImageRepeat.repeatY,
  };

  /// Regex for gradient direction
  static final _gradientDirectionRegex = RegExp(
    r'^bg-gradient-to-(?<dir>t|tr|r|br|b|bl|l|tl)$',
  );

  /// A signed decimal of at most six whole digits, so that none overflows to
  /// infinity, which a shader matrix asserts on.
  static const _decimal = r'-?(?:[0-9]{1,6}(?:\.[0-9]+)?|\.[0-9]+)';

  /// Regex for a gradient at a free angle: `bg-linear-[105deg]`.
  static final _linearAngleRegex = RegExp(
    r'^bg-linear-\[(?<degrees>'
    '$_decimal'
    r')deg\]$',
  );

  /// Regex for a radial gradient: `bg-radial`, `bg-radial-[at_50%_30%]`.
  static final _radialRegex = RegExp(
    r'^bg-radial(?:-\[at_(?<x>'
    '$_decimal'
    r')%_(?<y>'
    '$_decimal'
    r')%\])?$',
  );

  /// Regex for a stop position: `from-10%`, `via-[62.5%]`, `to-[-20%]`.
  static final _gradientPositionRegex = RegExp(
    r'^(?<type>from|via|to)-(?:(?<percent>[0-9]{1,6})%|\[(?<arbitrary>'
    '$_decimal'
    r')%\])$',
  );

  /// Regex for gradient stops (from, via, to)
  /// Matches: from-red-500, to-[#123456], via-[#80FF0000]
  ///
  /// Same hex lengths as [_backgroundColorRegex], for the same reason: a stop
  /// that fades to a partially transparent colour has no other spelling.
  static final _gradientStopRegex = RegExp(
    r'^(?<type>from|via|to)-(?:(?<color>[a-zA-Z0-9]+)-?(?<shade>[0-9]{0,3})|\[(?<arbitrary>#(?:[0-9a-fA-F]{3}|[0-9a-fA-F]{4}|[0-9a-fA-F]{6}|[0-9a-fA-F]{8}))\])$',
  );

  /// Map for gradient alignments
  static final _gradientAlignMap = <String, Map<String, Alignment>>{
    't': {'begin': Alignment.bottomCenter, 'end': Alignment.topCenter},
    'tr': {'begin': Alignment.bottomLeft, 'end': Alignment.topRight},
    'r': {'begin': Alignment.centerLeft, 'end': Alignment.centerRight},
    'br': {'begin': Alignment.topLeft, 'end': Alignment.bottomRight},
    'b': {'begin': Alignment.topCenter, 'end': Alignment.bottomCenter},
    'bl': {'begin': Alignment.topRight, 'end': Alignment.bottomLeft},
    'l': {'begin': Alignment.centerRight, 'end': Alignment.centerLeft},
    'tl': {'begin': Alignment.bottomRight, 'end': Alignment.topLeft},
  };

  /// Parses background related classes and returns updated WindStyle
  ///
  /// Example:
  /// ```dart
  /// final parser = BackgroundParser();
  /// final styles = WindStyle();
  /// final classes = ['bg-red-500', 'bg-cover', 'bg-center'];
  /// final context = WindContext(theme: WindThemeData());
  /// final updatedStyles = parser.parse(styles, classes, context);
  /// ```
  @override
  WindStyle parse(
    WindStyle styles,
    List<String>? classes,
    WindContext context,
  ) {
    if (classes == null) return styles;

    final color = parseColor(classes, context.theme);
    final image = parseImage(classes);
    final gradient = parseGradient(classes, context.theme);

    // If no background classes are found, return original styles
    if (color == null && image == null && gradient == null) {
      return styles;
    }

    // Get existing decoration or create a new one
    final decoration = styles.decoration ?? const BoxDecoration();

    return styles.copyWith(
      decoration: decoration.copyWith(
        color: color,
        image: image,
        gradient: gradient,
      ),
    );
  }

  /// Checks if the parser can handle the given class name
  ///
  /// Example:
  /// ```dart
  /// final parser = BackgroundParser();
  /// final canParse = parser.canParse('bg-red-500');
  /// // canParse will be true
  /// ```
  @override
  bool canParse(String className) {
    return className.startsWith('bg-') ||
        className.startsWith('from-') ||
        className.startsWith('via-') ||
        className.startsWith('to-');
  }

  /// Parses background color from the given classes
  /// Returns null if no valid background color is found
  /// If multiple background color classes are present,
  /// the last one takes precedence.
  /// Arbitrary colors in the format bg-[#RRGGBB] are also supported.
  ///
  /// Example:
  /// ```dart
  /// final color = BackgroundParser.parseColor(['bg-red-500', 'bg-blue-500'], themeData);
  /// // color will be blue-500
  /// ```
  ///
  /// Example with arbitrary color:
  /// ```dart
  /// final color = BackgroundParser.parseColor(['bg-[#FF5733]'], themeData);
  /// // color will be Color(0xFFFF5733)
  /// ```
  static Color? parseColor(List<String> classes, WindThemeData themeData) {
    for (var i = classes.length - 1; i >= 0; i--) {
      final className = classes[i];
      final opacityData = parseColorOpacity(className);
      final match = _backgroundColorRegex.firstMatch(opacityData.colorPart);

      if (match != null) {
        Color? color;

        if (match.namedGroup('arbitrary') != null) {
          final hexCode = match.namedGroup('arbitrary')!;
          color = hexToColor(hexCode);
        } else if (match.namedGroup('color') != null) {
          final colorName = match.namedGroup('color')!;
          final shadeStr = match.namedGroup('shade')!;
          final shade = shadeStr.isNotEmpty ? int.parse(shadeStr) : 500;

          if (themeData.isValidColor(colorName, shade: shade)) {
            color = themeData.getColor(colorName, shade);
          }
        }

        if (color != null) {
          if (opacityData.opacity != null) {
            return applyOpacity(color, opacityData.opacity!);
          }
          return color;
        }
      }
    }

    return null;
  }

  /// Parses background image from the given classes
  /// Returns null if no valid background image is found
  /// If multiple background image classes are present,
  /// the last one takes precedence.
  ///
  /// Example:
  /// ```dart
  /// final image = BackgroundParser.parseImage(['bg-[url(https://example.com/image.png)]', 'bg-cover', 'bg-center', 'bg-repeat-x']);
  /// // image will be a DecorationImage with the specified properties
  /// ```
  static DecorationImage? parseImage(List<String> classes) {
    String? imageUrlOrPath;
    BoxFit? fit;
    Alignment? alignment;
    ImageRepeat? repeat;

    for (var i = classes.length - 1; i >= 0; i--) {
      final className = classes[i];

      if (imageUrlOrPath == null) {
        final match = _backgroundImageRegex.firstMatch(className);
        if (match != null) {
          imageUrlOrPath = match.group(1) ?? match.group(2);
        }
      }

      if (fit == null) {
        final fitMatch = _fitMap.containsKey(className)
            ? _fitMap[className]
            : null;
        if (fitMatch != null) {
          fit = fitMatch;
        }
      }

      if (alignment == null) {
        final alignMatch = _alignmentMap.containsKey(className)
            ? _alignmentMap[className]
            : null;
        if (alignMatch != null) {
          alignment = alignMatch;
        }
      }

      if (repeat == null) {
        final repeatMatch = _repeatMap.containsKey(className)
            ? _repeatMap[className]
            : null;
        if (repeatMatch != null) {
          repeat = repeatMatch;
        }
      }
    }

    if (imageUrlOrPath != null) {
      ImageProvider imageProvider;
      if (imageUrlOrPath.startsWith('http://') ||
          imageUrlOrPath.startsWith('https://')) {
        imageProvider = NetworkImage(imageUrlOrPath);
      } else if (imageUrlOrPath.startsWith('/')) {
        final provider = fileImageProvider(imageUrlOrPath);
        // Null only on web/WASM where the `File` API is unavailable; degrade
        // gracefully rather than throw. Unreachable from native flutter test.
        if (provider == null) return null; // coverage:ignore-line
        imageProvider = provider;
      } else {
        String assetPath = imageUrlOrPath;
        if (imageUrlOrPath.startsWith('~/') ||
            imageUrlOrPath.startsWith('@/')) {
          assetPath = 'assets/${imageUrlOrPath.substring(2)}';
        } else if (!imageUrlOrPath.startsWith('assets/')) {
          assetPath = 'assets/$imageUrlOrPath';
        }
        imageProvider = AssetImage(assetPath);
      }

      return DecorationImage(
        image: imageProvider,
        fit: fit,
        alignment: alignment ?? Alignment.center,
        repeat: repeat ?? ImageRepeat.noRepeat,
      );
    }

    return null;
  }

  /// Parses gradient from the given classes, or null without a shape class and
  /// a `from-*` or `to-*` colour.
  ///
  /// A stop's position is a class of its own, as in Tailwind. One left out is
  /// 0, 50 or 100%; one without its colour places the default colour of that
  /// stop, except `via-*`, which needs a colour to be a stop at all.
  static Gradient? parseGradient(
    List<String> classes,
    WindThemeData themeData,
  ) {
    _GradientShape? shape;
    Color? fromColor;
    Color? viaColor;
    Color? toColor;
    double? fromPosition;
    double? viaPosition;
    double? toPosition;

    for (var i = classes.length - 1; i >= 0; i--) {
      final className = classes[i];
      final opacityData = parseColorOpacity(className);

      // 1. Check the shape (bg-gradient-to-*, bg-linear-[*], bg-radial)
      shape ??= _gradientShape(className);

      // 2. Check stop positions
      final positionMatch = _gradientPositionRegex.firstMatch(className);
      if (positionMatch != null) {
        final percent =
            positionMatch.namedGroup('percent') ??
            positionMatch.namedGroup('arbitrary')!;
        final position = double.parse(percent) / 100;
        switch (positionMatch.namedGroup('type')) {
          case 'from':
            fromPosition ??= position;
          case 'via':
            viaPosition ??= position;
          case 'to':
            toPosition ??= position;
        }
        continue;
      }

      // 3. Check stop colours
      final stopMatch = _gradientStopRegex.firstMatch(opacityData.colorPart);
      if (stopMatch != null) {
        final type = stopMatch.namedGroup('type');

        // Skip if we already have this stop
        if ((type == 'from' && fromColor != null) ||
            (type == 'via' && viaColor != null) ||
            (type == 'to' && toColor != null)) {
          continue;
        }

        Color? color;
        if (stopMatch.namedGroup('arbitrary') != null) {
          color = hexToColor(stopMatch.namedGroup('arbitrary')!);
        } else if (stopMatch.namedGroup('color') != null) {
          final colorName = stopMatch.namedGroup('color')!;
          final shadeStr = stopMatch.namedGroup('shade')!;
          final shade = shadeStr.isNotEmpty ? int.parse(shadeStr) : 500;
          if (themeData.isValidColor(colorName, shade: shade)) {
            color = themeData.getColor(colorName, shade);
          }
        }

        if (color != null) {
          if (opacityData.opacity != null) {
            color = applyOpacity(color, opacityData.opacity!);
          }

          if (type == 'from') {
            fromColor = color;
          } else if (type == 'via') {
            viaColor = color;
          } else if (type == 'to') {
            toColor = color;
          }
        }
      }
    }

    if (shape != null && (fromColor != null || toColor != null)) {
      final colors = <Color>[];
      // Tailwind logic: must have at least valid stops.

      final start = fromColor ?? Colors.transparent;
      final finish =
          toColor ??
          (fromColor != null
              ? fromColor.withValues(alpha: 0)
              : Colors.transparent);

      if (viaColor != null) {
        colors.add(start);
        colors.add(viaColor);
        colors.add(finish);
      } else {
        colors.add(start);
        colors.add(finish);
      }

      // Without a position Flutter spreads the colours evenly itself.
      if (fromPosition == null &&
          toPosition == null &&
          (viaColor == null || viaPosition == null)) {
        return shape(colors, null);
      }

      final placed = _placeStops(colors, [
        fromPosition ?? 0,
        if (viaColor != null) viaPosition ?? 0.5,
        toPosition ?? 1,
      ]);

      return shape(placed.colors, placed.stops);
    }

    return null;
  }

  /// The gradient [className] asks for, or null when it names no shape.
  static _GradientShape? _gradientShape(String className) {
    final direction = _gradientDirectionRegex.firstMatch(className);
    if (direction != null) {
      final align = _gradientAlignMap[direction.namedGroup('dir')!]!;

      return (colors, stops) => LinearGradient(
        begin: align['begin']!,
        end: align['end']!,
        colors: colors,
        stops: stops,
      );
    }

    final angle = _linearAngleRegex.firstMatch(className);
    if (angle != null) {
      final degrees = double.parse(angle.namedGroup('degrees')!);

      return (colors, stops) => LinearGradient(
        colors: colors,
        stops: stops,
        transform: _CssAngle(degrees),
      );
    }

    final radial = _radialRegex.firstMatch(className);
    if (radial != null) {
      final center = FractionalOffset(
        double.parse(radial.namedGroup('x') ?? '50') / 100,
        double.parse(radial.namedGroup('y') ?? '50') / 100,
      );

      // The gradient's own centre stays constant: a transition interpolates it
      // but switches the transform halfway, so a centre in both would drift.
      return (colors, stops) => RadialGradient(
        radius: 1,
        colors: colors,
        stops: stops,
        transform: _CssFarthestCorner(center),
      );
    }

    return null;
  }

  /// [colors] at [positions] as Flutter takes them: rising, within 0 and 1.
  ///
  /// CSS raises a position below the one before it to that one, which makes a
  /// hard edge, and lets the ramp start or end outside the box. Flutter takes
  /// no stop outside 0 and 1, so the ramp is cut there, at the colour it has
  /// reached. It also merges equal stops while it interpolates two gradients,
  /// so the stops of a hard edge are kept a step apart.
  static ({List<Color> colors, List<double> stops}) _placeStops(
    List<Color> colors,
    List<double> positions,
  ) {
    // 1. Raise what is out of order.
    final rising = <double>[];
    for (final position in positions) {
      rising.add(rising.isEmpty ? position : math.max(rising.last, position));
    }
    if (rising.first >= 0 && rising.last <= 1) {
      return (colors: colors, stops: _separateStops(rising));
    }

    // 2. Cut the ramp at both edges of the box. [next] is the stop that ends
    // the stretch reaching the edge from inside the box.
    Color colorAt(double edge, int next) {
      if (next == -1) return colors.last;
      if (next == 0) return colors.first;
      final start = rising[next - 1];

      return Color.lerp(
        colors[next - 1],
        colors[next],
        (edge - start) / (rising[next] - start),
      )!;
    }

    final inside = [
      for (var i = 0; i < rising.length; i++)
        if (rising[i] > 0 && rising[i] < 1) i,
    ];

    return (
      colors: [
        colorAt(0, rising.indexWhere((position) => position > 0)),
        for (final i in inside) colors[i],
        colorAt(1, rising.indexWhere((position) => position >= 1)),
      ],
      stops: _separateStops([0, for (final i in inside) rising[i], 1]),
    );
  }

  /// [stops], rising within 0 and 1, with equal ones moved apart by a step far
  /// below a pixel.
  static List<double> _separateStops(List<double> stops) {
    const step = 1e-5;
    final result = [...stops];
    for (var i = 1; i < result.length; i++) {
      if (result[i] <= result[i - 1]) result[i] = result[i - 1] + step;
    }

    // The steps up can leave the box at 1, so the overrun moves back down.
    var limit = 1.0;
    for (var i = result.length - 1; i >= 0 && result[i] > limit; i--) {
      result[i] = limit;
      limit -= step;
    }

    return result;
  }
}

/// Builds the gradient of a shape class from its colours and stops.
typedef _GradientShape = Gradient Function(
  List<Color> colors,
  List<double>? stops,
);

/// Turns the left-to-right line of a [LinearGradient] into the gradient line
/// CSS draws at [degrees]: 0 points up, angles run clockwise, and the line is
/// just long enough for its ends to colour the corners of the box.
///
/// A begin and end [Alignment] cannot say this: an alignment is a share of
/// each side, so its angle changes with the proportions of the box.
@immutable
class _CssAngle extends GradientTransform {
  const _CssAngle(this.degrees);

  final double degrees;

  @override
  Matrix4? transform(Rect bounds, {TextDirection? textDirection}) {
    if (bounds.isEmpty) return null;

    final angle = degrees * math.pi / 180;
    final length =
        (bounds.width * math.sin(angle)).abs() +
        (bounds.height * math.cos(angle)).abs();
    final center = bounds.center;

    return Matrix4.translationValues(center.dx, center.dy, 0)
      ..rotateZ(angle - math.pi / 2)
      ..scaleByDouble(length / bounds.width, 1, 1, 1)
      ..translateByDouble(-center.dx, -center.dy, 0, 1);
  }

  @override
  bool operator ==(Object other) =>
      other is _CssAngle && other.degrees == degrees;

  @override
  int get hashCode => degrees.hashCode;
}

/// Moves a centred [RadialGradient] of radius 1 to [center] and stretches it
/// into the ellipse CSS draws by default: in the proportions of the one
/// touching the farthest sides, and passing through the farthest corner.
@immutable
class _CssFarthestCorner extends GradientTransform {
  const _CssFarthestCorner(this.center);

  final FractionalOffset center;

  @override
  Matrix4? transform(Rect bounds, {TextDirection? textDirection}) {
    if (bounds.isEmpty) return null;

    // The distance to the farther side, times the root of 2 that takes the
    // ellipse from the sides out to the corner.
    double radius(double share, double side) =>
        math.sqrt2 * side * math.max(share.abs(), (1 - share).abs());

    final point = center.withinRect(bounds);

    return Matrix4.translationValues(point.dx, point.dy, 0)
      ..scaleByDouble(
        radius(center.dx, bounds.width) / bounds.shortestSide,
        radius(center.dy, bounds.height) / bounds.shortestSide,
        1,
        1,
      )
      ..translateByDouble(-bounds.center.dx, -bounds.center.dy, 0, 1);
  }

  @override
  bool operator ==(Object other) =>
      other is _CssFarthestCorner && other.center == center;

  @override
  int get hashCode => center.hashCode;
}

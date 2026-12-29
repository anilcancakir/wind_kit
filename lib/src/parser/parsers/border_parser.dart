import 'dart:math' as math;
import 'dart:ui' show PathMetric;

import 'package:material_ui/material_ui.dart';

import '../../theme/wind_theme_data.dart';
import '../../utils/color_utils.dart';
import '../wind_context.dart';
import '../wind_style.dart';
import 'padding_parser.dart' show bracketNumberPattern;
import 'wind_parser_interface.dart';

/// **Border & Radius Parser**
///
/// Handles border widths, colors, styles, and corner radii.
///
/// ### Supported Utility Classes:
/// - **Width (Uniform):** `border`, `border-{value}`, `border-[{value}]`
/// - **Width (Directional):** `border-{t|r|b|l}`, `border-{t|r|b|l}-{value}`
/// - **Color:** `border-{color}-{shade}`, `border-[#hex]`, `border-{color}/{opacity}`
/// - **Style:** `border-solid`, `border-none`, `border-dashed`, `border-dotted`
/// - **Radius (Uniform):** `rounded`, `rounded-{preset}`, `rounded-full`, `rounded-none`
/// - **Radius (Directional):** `rounded-{t|r|b|l|tl|tr|bl|br}`, `rounded-{t|r|b|l|tl|tr|bl|br}-{preset}`
/// - **Radius (Arbitrary):** `rounded-[6px]`, `rounded-[4.5]` and the
///   directional `rounded-t-[6px]`; pixels only, anything else is dropped
///
/// Returns a [WindStyle] with resolved `BoxDecoration` border and borderRadius.
/// A solid border is a plain [Border]; a dashed or dotted one is a
/// [BoxBorder] of its own that strokes the same sides in that pattern.
class BorderParser implements WindParserInterface {
  const BorderParser();

  /// Border style map
  static const Map<String, BorderStyle> _borderStyleMap = {
    'border-solid': BorderStyle.solid,
    'border-none': BorderStyle.none,
  };

  /// The border styles Flutter's [BorderStyle] cannot express.
  static const Map<String, _BorderPattern> _borderPatternMap = {
    'border-dashed': _BorderPattern.dashed,
    'border-dotted': _BorderPattern.dotted,
  };

  /// Regex for border width with direction: border-t-2, border-r-4, etc.
  static final _directionalBorderWidthRegex = RegExp(
    r'^border-(t|r|b|l)(?:-(\d+))?$',
  );

  /// Regex for border color: border-red-500, border-white, border-[#hex]
  static final _borderColorRegex = RegExp(
    r'^border-(?:(?<color>[a-zA-Z]+)(?:-(?<shade>\d{2,3}))?|(?:\[(?<arbitrary>#(?:[0-9a-fA-F]{3}|[0-9a-fA-F]{4}|[0-9a-fA-F]{6}|[0-9a-fA-F]{8}))\]))$',
  );

  /// The bracket form of a pixel radius, `[6px]` or `[6]`.
  static const String _bracketRadiusPattern =
      r'\[(?<px>'
      '$bracketNumberPattern'
      r')(?:px)?\]';

  /// Regex for directional radius: rounded-t, rounded-tl-lg, rounded-t-[6px]
  static final _directionalRadiusRegex = RegExp(
    r'^rounded-(?<side>t|r|b|l|tl|tr|bl|br)'
    r'(?:-(?:(?<size>sm|md|lg|xl|2xl|3xl|full|none)|'
    '$_bracketRadiusPattern'
    r'))?$',
  );

  /// Regex for uniform arbitrary radius: rounded-[6px]
  static final _arbitraryRadiusRegex = RegExp(
    r'^rounded-'
    '$_bracketRadiusPattern'
    r'$',
  );

  /// Regex for uniform border width: border-0, border-2
  static final _uniformBorderWidthRegex = RegExp(r'^border-(\d+)$');

  /// Regex for arbitrary border width: border-[3px]
  static final _arbitraryBorderWidthRegex = RegExp(
    r'^border-\[(?<value>[^\]]+)\]$',
  );

  /// Get border width from theme
  double? _getBorderWidth(String className, WindThemeData theme) {
    if (className == 'border') return theme.borderWidths['DEFAULT'];
    if (className.startsWith('border-')) {
      final suffix = className.substring(7);
      if (theme.borderWidths.containsKey(suffix)) {
        return theme.borderWidths[suffix];
      }
    }
    return null;
  }

  /// The radius a uniform `rounded*` class names: an arbitrary pixel value or
  /// a theme entry.
  double? _getBorderRadius(String className, WindThemeData theme) {
    final arbitrary = _arbitraryRadiusRegex.firstMatch(className);
    if (arbitrary != null) return double.parse(arbitrary.namedGroup('px')!);

    if (className == 'rounded') return theme.borderRadius['DEFAULT'];
    if (className == 'rounded-none') return theme.borderRadius['none'];
    if (className == 'rounded-full') return theme.borderRadius['full'];
    if (className.startsWith('rounded-')) {
      final suffix = className.substring(8);
      if (theme.borderRadius.containsKey(suffix)) {
        return theme.borderRadius[suffix];
      }
    }
    return null;
  }

  @override
  WindStyle parse(
    WindStyle styles,
    List<String>? classes,
    WindContext context,
  ) {
    if (classes == null || classes.isEmpty) return styles;

    final border = _parseBorder(classes, context.theme);
    final borderRadius = _parseBorderRadius(classes, context.theme);

    if (border == null && borderRadius == null) {
      return styles;
    }

    final decoration = styles.decoration ?? const BoxDecoration();

    return styles.copyWith(
      decoration: decoration.copyWith(
        border: border ?? decoration.border,
        borderRadius: borderRadius ?? decoration.borderRadius,
      ),
    );
  }

  @override
  bool canParse(String className) {
    return className.startsWith('border') || className.startsWith('rounded');
  }

  /// Parse border width, color, and style from classes
  BoxBorder? _parseBorder(List<String> classes, WindThemeData theme) {
    double? width;
    Color? color;
    BorderStyle style = BorderStyle.solid;
    _BorderPattern? pattern;

    // Directional widths
    double? topWidth, rightWidth, bottomWidth, leftWidth;

    // Process classes in order (last wins)
    for (final className in classes) {
      // Check for opacity syntax first
      final opacityData = parseColorOpacity(className);
      final effectiveClassName = opacityData.colorPart;
      final opacity = opacityData.opacity;

      // Check border style
      if (_borderStyleMap.containsKey(effectiveClassName)) {
        style = _borderStyleMap[effectiveClassName]!;
        pattern = null;
        continue;
      }

      if (_borderPatternMap.containsKey(effectiveClassName)) {
        style = BorderStyle.solid;
        pattern = _borderPatternMap[effectiveClassName];
        continue;
      }

      // Check uniform border width from theme
      final themeWidth = _getBorderWidth(effectiveClassName, theme);
      if (themeWidth != null) {
        width = themeWidth;
        topWidth = rightWidth = bottomWidth = leftWidth = null;
        continue;
      }

      // Check uniform border width (numeric regex)
      final uniformMatch = _uniformBorderWidthRegex.firstMatch(
        effectiveClassName,
      );
      if (uniformMatch != null) {
        width = double.parse(uniformMatch.group(1)!);
        topWidth = rightWidth = bottomWidth = leftWidth = null;
        continue;
      }

      // Check arbitrary border width
      final arbMatch = _arbitraryBorderWidthRegex.firstMatch(
        effectiveClassName,
      );
      if (arbMatch != null) {
        final val = arbMatch.namedGroup('value')!;
        // Ensure it's not a color (doesn't start with # and usually contains px/rem or is number)
        if (!val.startsWith('#')) {
          width = double.tryParse(val.replaceAll('px', '')) ?? 0.0;
          topWidth = rightWidth = bottomWidth = leftWidth = null;
          continue;
        }
      }

      // Check directional border width
      final dirMatch = _directionalBorderWidthRegex.firstMatch(
        effectiveClassName,
      );
      if (dirMatch != null) {
        final direction = dirMatch.group(1);
        final widthStr = dirMatch.group(2);
        final dirWidth = widthStr != null ? double.parse(widthStr) : 1.0;

        switch (direction) {
          case 't':
            topWidth = dirWidth;
            break;
          case 'r':
            rightWidth = dirWidth;
            break;
          case 'b':
            bottomWidth = dirWidth;
            break;
          case 'l':
            leftWidth = dirWidth;
            break;
        }
        // Reset uniform width when directional is set
        width = null;
        continue;
      }

      // Check border color
      final colorMatch = _borderColorRegex.firstMatch(effectiveClassName);
      if (colorMatch != null) {
        Color? parsedColor;
        if (colorMatch.namedGroup('arbitrary') != null) {
          parsedColor = hexToColor(colorMatch.namedGroup('arbitrary')!);
        } else {
          final colorName = colorMatch.namedGroup('color');
          final shadeStr = colorMatch.namedGroup('shade');
          if (colorName != null) {
            // Use shade if provided, otherwise default to 500 (or handle white/black)
            final shade = shadeStr != null ? int.parse(shadeStr) : 500;
            if (theme.isValidColor(colorName, shade: shade)) {
              parsedColor = theme.getColor(colorName, shade);
            }
          }
        }

        if (parsedColor != null) {
          if (opacity != null) {
            parsedColor = applyOpacity(parsedColor, opacity);
          }
          color = parsedColor;
        }
        continue;
      }
    }

    // Build border
    final defaultColor = color ?? const Color(0xFFE5E7EB); // gray-200

    // If directional widths are set, use Border with different sides
    if (topWidth != null ||
        rightWidth != null ||
        bottomWidth != null ||
        leftWidth != null) {
      return _withPattern(
        Border(
          top: topWidth != null && topWidth > 0
              ? BorderSide(width: topWidth, color: defaultColor, style: style)
              : BorderSide.none,
          right: rightWidth != null && rightWidth > 0
              ? BorderSide(width: rightWidth, color: defaultColor, style: style)
              : BorderSide.none,
          bottom: bottomWidth != null && bottomWidth > 0
              ? BorderSide(
                  width: bottomWidth,
                  color: defaultColor,
                  style: style,
                )
              : BorderSide.none,
          left: leftWidth != null && leftWidth > 0
              ? BorderSide(width: leftWidth, color: defaultColor, style: style)
              : BorderSide.none,
        ),
        pattern,
      );
    }

    // Uniform border. `border-0` draws none: Flutter paints a solid side of
    // width 0 as a hairline. The colour stays for a transition to fade from.
    if (width != null) {
      return _withPattern(
        Border.all(
          width: width,
          color: defaultColor,
          style: width > 0 ? style : BorderStyle.none,
        ),
        pattern,
      );
    }

    // Only color was specified, use default width
    if (color != null) {
      return _withPattern(
        Border.all(width: 1.0, color: color, style: style),
        pattern,
      );
    }

    return null;
  }

  /// [border] as it is when [pattern] is null (solid), else its sides drawn
  /// in [pattern].
  BoxBorder _withPattern(Border border, _BorderPattern? pattern) {
    if (pattern == null) return border;

    return _PatternedBorder(
      top: border.top,
      right: border.right,
      bottom: border.bottom,
      left: border.left,
      pattern: pattern,
    );
  }

  /// Parse border radius from classes
  BorderRadius? _parseBorderRadius(List<String> classes, WindThemeData theme) {
    double? uniformRadius;
    double? topLeft, topRight, bottomLeft, bottomRight;

    for (final className in classes) {
      // Check uniform radius
      final wholeRadius = _getBorderRadius(className, theme);
      if (wholeRadius != null) {
        uniformRadius = wholeRadius;
        topLeft = topRight = bottomLeft = bottomRight = null;
        continue;
      }

      // Check directional radius
      final match = _directionalRadiusRegex.firstMatch(className);
      if (match != null) {
        final direction = match.namedGroup('side');
        final pixels = match.namedGroup('px');
        final radius = pixels != null
            ? double.parse(pixels)
            : theme.borderRadius[match.namedGroup('size') ?? 'DEFAULT'] ??
                  theme.borderRadius['DEFAULT'] ??
                  4.0;

        switch (direction) {
          case 't':
            topLeft = radius;
            topRight = radius;
            break;
          case 'r':
            topRight = radius;
            bottomRight = radius;
            break;
          case 'b':
            bottomLeft = radius;
            bottomRight = radius;
            break;
          case 'l':
            topLeft = radius;
            bottomLeft = radius;
            break;
          case 'tl':
            topLeft = radius;
            break;
          case 'tr':
            topRight = radius;
            break;
          case 'bl':
            bottomLeft = radius;
            break;
          case 'br':
            bottomRight = radius;
            break;
        }
        continue;
      }
    }

    // A corner no directional class named keeps the uniform radius before it.
    if (topLeft != null ||
        topRight != null ||
        bottomLeft != null ||
        bottomRight != null) {
      return BorderRadius.only(
        topLeft: Radius.circular(topLeft ?? uniformRadius ?? 0),
        topRight: Radius.circular(topRight ?? uniformRadius ?? 0),
        bottomLeft: Radius.circular(bottomLeft ?? uniformRadius ?? 0),
        bottomRight: Radius.circular(bottomRight ?? uniformRadius ?? 0),
      );
    }

    // Uniform radius
    if (uniformRadius != null) {
      return BorderRadius.circular(uniformRadius);
    }

    return null;
  }
}

/// The border styles a `border-*` class draws that [BorderStyle] lacks.
enum _BorderPattern {
  /// Dashes three side widths long, with gaps as long as the dashes.
  dashed,

  /// Round dots one side width across, one width apart.
  dotted,
}

/// A border whose sides are drawn as dashes or dots (`border-dashed`,
/// `border-dotted`).
///
/// It carries the sides a solid [Border] would, so its [dimensions], and with
/// them the padding box, the `overflow-hidden` inner clip and the layout, are
/// the solid border's; only the painting differs. It extends [BoxBorder]
/// rather than [Border] because [BoxBorder.lerp] tweens any two [Border]s with
/// [Border.lerp], which would draw a `duration-*` transition between two
/// dashed borders solid.
///
/// Lengths follow the browsers, relative to the side width `w`: a dash is `3w`
/// with a `3w` gap, a dot is `w` across with a `w` gap. Both stretch slightly
/// so a closed outline ends on a whole period and an open run starts and ends
/// on a dash or a dot.
///
/// When all four sides are equal, the pattern follows the whole outline, the
/// rounded corners and a circle included. When they differ (`border-b-2`,
/// `border-t border-b-4`), each side is a straight run along its edge with its
/// own width and colour, between the adjoining corner radii, so the rounded
/// corners of such a border are not drawn.
@immutable
class _PatternedBorder extends BoxBorder {
  const _PatternedBorder({
    required this.top,
    required this.right,
    required this.bottom,
    required this.left,
    required this.pattern,
  });

  @override
  final BorderSide top;

  /// The right side.
  final BorderSide right;

  @override
  final BorderSide bottom;

  /// The left side.
  final BorderSide left;

  /// Whether the sides are dashed or dotted.
  final _BorderPattern pattern;

  @override
  EdgeInsetsGeometry get dimensions {
    return EdgeInsets.fromLTRB(
      left.strokeInset,
      top.strokeInset,
      right.strokeInset,
      bottom.strokeInset,
    );
  }

  @override
  bool get isUniform => top == right && top == bottom && top == left;

  @override
  _PatternedBorder scale(double t) {
    return _PatternedBorder(
      top: top.scale(t),
      right: right.scale(t),
      bottom: bottom.scale(t),
      left: left.scale(t),
      pattern: pattern,
    );
  }

  @override
  ShapeBorder? lerpFrom(ShapeBorder? a, double t) {
    if (a is _PatternedBorder && a.pattern == pattern) {
      return _PatternedBorder(
        top: BorderSide.lerp(a.top, top, t),
        right: BorderSide.lerp(a.right, right, t),
        bottom: BorderSide.lerp(a.bottom, bottom, t),
        left: BorderSide.lerp(a.left, left, t),
        pattern: pattern,
      );
    }

    // A null `a` scales this border in; any other border has no tween to
    // this pattern, so BoxBorder.lerp swaps the two at the midpoint.
    return super.lerpFrom(a, t);
  }

  @override
  void paint(
    Canvas canvas,
    Rect rect, {
    TextDirection? textDirection,
    BoxShape shape = BoxShape.rectangle,
    BorderRadius? borderRadius,
  }) {
    if (isUniform) {
      if (!_isVisible(top)) return;

      final double inset = _centreInset(top);
      final Path outline = switch (shape) {
        BoxShape.circle =>
          Path()..addOval(
            Rect.fromCircle(
              center: rect.center,
              radius: rect.shortestSide / 2 - inset,
            ),
          ),
        BoxShape.rectangle =>
          Path()..addRRect(
            (borderRadius ?? BorderRadius.zero).toRRect(rect).deflate(inset),
          ),
      };
      final Path marks = Path();
      for (final PathMetric contour in outline.computeMetrics()) {
        _addMarks(marks, contour, top.width, closed: true);
      }
      canvas.drawPath(marks, _paintFor(top));

      return;
    }

    // Radii larger than the box (`rounded-full` is 9999) shrink to fit, as
    // the uniform outline's RRect does, so a run never starts past its end.
    final RRect corners = (borderRadius ?? BorderRadius.zero)
        .toRRect(rect)
        .scaleRadii();
    final double topY = rect.top + _centreInset(top);
    final double rightX = rect.right - _centreInset(right);
    final double bottomY = rect.bottom - _centreInset(bottom);
    final double leftX = rect.left + _centreInset(left);

    _paintRun(
      canvas,
      top,
      Offset(rect.left + corners.tlRadiusX, topY),
      Offset(rect.right - corners.trRadiusX, topY),
    );
    _paintRun(
      canvas,
      right,
      Offset(rightX, rect.top + corners.trRadiusY),
      Offset(rightX, rect.bottom - corners.brRadiusY),
    );
    _paintRun(
      canvas,
      bottom,
      Offset(rect.left + corners.blRadiusX, bottomY),
      Offset(rect.right - corners.brRadiusX, bottomY),
    );
    _paintRun(
      canvas,
      left,
      Offset(leftX, rect.top + corners.tlRadiusY),
      Offset(leftX, rect.bottom - corners.blRadiusY),
    );
  }

  /// Draws [side] along the straight run from [start] to [end], which runs
  /// left to right or top to bottom; a run with no length draws nothing.
  void _paintRun(Canvas canvas, BorderSide side, Offset start, Offset end) {
    if (!_isVisible(side) ||
        start == end ||
        end.dx < start.dx ||
        end.dy < start.dy) {
      return;
    }

    final Path line = Path()
      ..moveTo(start.dx, start.dy)
      ..lineTo(end.dx, end.dy);
    final Path marks = Path();
    // A run below the path measure's precision has no contour at all.
    for (final PathMetric contour in line.computeMetrics()) {
      _addMarks(marks, contour, side.width, closed: false);
    }
    canvas.drawPath(marks, _paintFor(side));
  }

  /// Adds the dashes or dots of a side [width] wide along [contour] to
  /// [marks].
  ///
  /// A [closed] contour is divided into whole periods. An open one starts and
  /// ends on a mark, so the run reaches both of its corners.
  void _addMarks(
    Path marks,
    PathMetric contour,
    double width, {
    required bool closed,
  }) {
    final double length = contour.length;

    switch (pattern) {
      case _BorderPattern.dashed:
        // n dashes and as many gaps (n - 1 on an open run), all equal.
        final double nominal = width * 3;
        final int count = closed
            ? math.max(1, (length / (2 * nominal)).round())
            : math.max(1, ((length / nominal + 1) / 2).round());
        final double dash = length / (closed ? 2 * count : 2 * count - 1);
        for (int i = 0; i < count; i++) {
          final double start = i * 2 * dash;
          marks.addPath(contour.extractPath(start, start + dash), Offset.zero);
        }
      case _BorderPattern.dotted:
        // Dot centres one diameter apart; an open run keeps its end dots
        // inside the run.
        final double span = closed ? length : length - width;
        final int count = closed
            ? math.max(1, (span / (2 * width)).round())
            : (span / (2 * width)).round() + 1;
        for (int i = 0; i < count; i++) {
          final double offset = switch ((closed, count)) {
            (true, _) => i * span / count,
            (false, 1) => length / 2,
            (false, _) => width / 2 + i * span / (count - 1),
          };
          marks.addOval(
            Rect.fromCircle(
              center: contour.getTangentForOffset(offset)!.position,
              radius: width / 2,
            ),
          );
        }
    }
  }

  /// The paint for [side]'s marks: dashes are stroked, dots are filled discs.
  Paint _paintFor(BorderSide side) {
    final Paint paint = Paint()..color = side.color;
    if (pattern == _BorderPattern.dotted) return paint;

    return paint
      ..style = PaintingStyle.stroke
      ..strokeWidth = side.width
      ..strokeCap = StrokeCap.butt;
  }

  /// How far inside the box edge the centre line of [side]'s stroke runs.
  static double _centreInset(BorderSide side) {
    return (side.strokeInset - side.strokeOutset) / 2;
  }

  /// Whether [side] draws anything: a zero width has no length to dash.
  static bool _isVisible(BorderSide side) {
    return side.style != BorderStyle.none && side.width > 0;
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;

    return other is _PatternedBorder &&
        other.pattern == pattern &&
        other.top == top &&
        other.right == right &&
        other.bottom == bottom &&
        other.left == left;
  }

  @override
  int get hashCode => Object.hash(pattern, top, right, bottom, left);

  @override
  String toString() {
    return '_PatternedBorder(${pattern.name}, top: $top, right: $right, '
        'bottom: $bottom, left: $left)';
  }
}

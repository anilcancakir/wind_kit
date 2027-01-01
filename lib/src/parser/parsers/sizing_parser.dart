import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../wind_context.dart';
import '../wind_style.dart';
import 'wind_parser_interface.dart';

/// **Sizing Parser**
///
/// Handles width, height, and constraint utilities for widgets.
///
/// ### Supported Utility Classes:
/// - **Width (`w-`):** `w-4` (spacing), `w-full` (100%), `w-screen` (viewport width), `w-1/2` (factor), `w-[300px]` (arbitrary)
/// - **Height (`h-`):** `h-4`, `h-full`, `h-screen`, `h-3/4`, `h-[50%]`
/// - **Size (`size-`):** sets BOTH width and height in one token: `size-2`
///   (spacing), `size-full`, `size-1/2` (factor), `size-[20px]` / `size-[50%]`
///   (arbitrary). The Tailwind v3.4+ shorthand; useful for square boxes such as
///   a status dot, even on a childless `WDiv`.
/// - **Min Width (`min-w-`):** `min-w-0`, `min-w-full`, `min-w-screen`, `min-w-[100px]`, `min-w-[50%]`
/// - **Max Width (`max-w-`):** `max-w-md` (named), `max-w-7xl`, `max-w-full`, `max-w-prose`, `max-w-screen`,
///   `max-w-[84%]`
/// - **Min Height (`min-h-`):** `min-h-0`, `min-h-full`, `min-h-screen`, `min-h-[25%]`
/// - **Max Height (`max-h-`):** `max-h-full`, `max-h-screen`, `max-h-[50%]`
///
/// ### Features:
/// - **Theme Spacing:** Numeric values like `w-4` use `WindThemeData.getSpacing()`.
/// - **Fractions:** Supports fraction-based sizing like `w-1/2`, `h-3/5`, etc.
/// - **Named Max-Widths:** Implements Tailwind scales from `xs` (320px) to `7xl` (1280px) and `prose`.
/// - **Arbitrary Values:** Supports `[px]` and `[%]` values like `w-[500px]` or `h-[25%]`.
/// - **Responsive & State:** Supports standard prefixes (e.g., `md:w-full`, `hover:h-20`) after they
///   are resolved by the core parser.
///
/// Returns a [WindStyle] with `width`, `height`, `widthFactor`, `heightFactor`, `constraints` and the
/// limit fractions of a percentage `min-*` or `max-*`, which only the containing block can resolve.
class SizingParser implements WindParserInterface {
  const SizingParser();

  /// Regular expression to match sizing classes
  static final RegExp _sizingRegExp = RegExp(
    r'^(?<root>w|h|min-w|max-w|min-h|max-h|size)-(?<value>[a-zA-Z0-9./]+|screen)$',
  );

  /// Regular expression to match arbitrary sizing classes
  static final RegExp _arbitraryRegExp = RegExp(
    r'^(?<root>w|h|min-w|max-w|min-h|max-h|size)-\[(?<value>[0-9.]+%?(?:px)?)\]$',
  );

  /// A non-zero percentage `min-*` or `max-*` class behind any prefixes, e.g.
  /// `md:max-w-[50%]`.
  static final _percentLimitRegex = RegExp(
    r'(?:^|\s|:)(?:min|max)-[wh]-\[(?![0.]+%)[0-9.]+%\](?=\s|$)',
  );

  /// A whole percentage limit token, its prefixes and a `[0%]` included.
  static final _wholePercentLimitRegex = RegExp(
    r'(?<!\S)(?:\S*:)?(?:min|max)-[wh]-\[[0-9.]+%\](?!\S)',
  );

  /// Whether [className] names a non-zero percentage limit under any prefix,
  /// active or not. Pass it through `WindParser.expandThemeAliases` first, so
  /// an alias holding one counts.
  ///
  /// Widgets read it to decide their tree from the text, as they do for a
  /// percentage padding: deciding it from the resolved style would add or drop
  /// the `LayoutBuilder` when a `md:` or `dark:` flips.
  static bool hasPercentLimitToken(String? className) =>
      className != null && _percentLimitRegex.hasMatch(className);

  /// [className], its theme aliases already expanded, without any percentage
  /// limit class, so an earlier pixel class keeps its limit.
  static String withoutPercentLimitTokens(String className) =>
      className.replaceAll(_wholePercentLimitRegex, '');

  /// Named max-width sizes from Tailwind CSS default config
  /// https://tailwindcss.com/docs/max-width
  static const Map<String, double> _namedMaxWidths = {
    'xs': 320,
    'sm': 384,
    'md': 448,
    'lg': 512,
    'xl': 576,
    '2xl': 672,
    '3xl': 768,
    '4xl': 896,
    '5xl': 1024,
    '6xl': 1152,
    '7xl': 1280,
    // Deliberate fixed-px divergence from Tailwind's font-relative 65ch: 512px
    // matches max-w-lg and avoids font-size dependency at render time.
    'prose': 512,
  };

  /// Parses sizing related classes and returns updated WindStyle
  ///
  /// Example:
  /// ```dart
  /// final parser = SizingParser();
  /// final styles = WindStyle();
  /// final classes = ['w-100', 'h-[50%]', 'max-w-screen'];
  /// final context = WindContext(screenWidth: 400, screenHeight: 800);
  /// final updatedStyles = parser.parse(styles, classes, context);
  /// ```
  @override
  WindStyle parse(
    WindStyle styles,
    List<String>? classes,
    WindContext context,
  ) {
    if (classes == null) return styles;

    double? width;
    double? height;
    double? widthFactor;
    double? heightFactor;
    // By root (`min-w`, `max-h`): a limit is a length or a percentage.
    final Map<String, double> limits = {};
    final Map<String, double> limitFractions = {};

    // The loop runs from the last class back, so the first limit a root meets
    // wins, whichever kind it is: `max-w-[50%] max-w-sm` is 384px.
    void setLimit(String root, {double? fixed, double? factor}) {
      if (!root.startsWith('m')) return;
      if (limits.containsKey(root) || limitFractions.containsKey(root)) return;
      if (fixed != null) limits[root] = fixed;
      if (factor != null) limitFractions[root] = factor;
    }

    // The loop runs from the last class back, so the first size an axis meets
    // is the one that wins, whichever kind it is: `w-full md:w-32` is 128px.
    void setWidth({double? fixed, double? factor}) {
      if (width != null || widthFactor != null) return;
      width = fixed;
      widthFactor = factor;
    }

    void setHeight({double? fixed, double? factor}) {
      if (height != null || heightFactor != null) return;
      height = fixed;
      heightFactor = factor;
    }

    // `size-*` sets both axes.
    void setSize(String root, {double? fixed, double? factor}) {
      if (root == 'w' || root == 'size') {
        setWidth(fixed: fixed, factor: factor);
      }
      if (root == 'h' || root == 'size') {
        setHeight(fixed: fixed, factor: factor);
      }
    }

    for (var i = classes.length - 1; i >= 0; i--) {
      final className = classes[i];

      final arbitraryMatch = _arbitraryRegExp.firstMatch(className);
      if (arbitraryMatch != null) {
        final root = arbitraryMatch.namedGroup('root')!;
        final valueStr = arbitraryMatch.namedGroup('value')!;

        if (valueStr.endsWith('%')) {
          final factor =
              (double.tryParse(valueStr.replaceAll('%', '')) ?? 0.0) / 100.0;

          setSize(root, factor: factor);
          // `[0%]` is a plain zero length, as for padding.
          factor == 0
              ? setLimit(root, fixed: 0)
              : setLimit(root, factor: factor);
        } else {
          final value = double.tryParse(valueStr.replaceAll('px', '')) ?? 0.0;

          setSize(root, fixed: value);
          setLimit(root, fixed: value);
        }
        continue;
      }

      final match = _sizingRegExp.firstMatch(className);
      if (match != null) {
        final root = match.namedGroup('root')!;
        final valueKey = match.namedGroup('value')!;

        if (valueKey == 'screen') {
          if (root == 'w' || root == 'size') {
            setWidth(fixed: context.screenWidth);
          }
          if (root == 'h' || root == 'size') {
            setHeight(fixed: context.screenHeight);
          }
          setLimit(
            root,
            fixed: root.endsWith('w')
                ? context.screenWidth
                : context.screenHeight,
          );
        } else if (valueKey == 'full') {
          // Handle full for all roots
          setSize(root, factor: 1.0);
          // `min-w-full` and `min-h-full` take the screen, since a
          // `ConstrainedBox` takes no factor; a full maximum is no limit.
          setLimit(
            root,
            fixed: switch (root) {
              'min-w' => context.screenWidth,
              'min-h' => context.screenHeight,
              _ => double.infinity,
            },
          );
        } else if (root == 'max-w' && _namedMaxWidths.containsKey(valueKey)) {
          // Handle named max-widths: max-w-xs, max-w-sm, max-w-md, etc.
          setLimit(root, fixed: _namedMaxWidths[valueKey]);
        } else {
          String type = 'absolute';
          double value = 0.0;

          if (valueKey == 'auto') {
            // skip 'auto' values
            continue;
          } else {
            // Handle fractions (e.g. 1/2, 2/5)
            if (valueKey.contains('/')) {
              final parts = valueKey.split('/');
              if (parts.length == 2) {
                final numerator = double.tryParse(parts[0]);
                final denominator = double.tryParse(parts[1]);
                if (numerator != null &&
                    denominator != null &&
                    denominator != 0) {
                  type = 'factor';
                  value = numerator / denominator;
                  // Parsed successfully, proceeds to assignment below
                } else {
                  continue;
                }
              } else {
                continue;
              }
            } else {
              // Try parsing as number first to validate check
              final parsedValue = double.tryParse(valueKey);
              if (parsedValue != null) {
                type = 'absolute';
                // CRITICAL FIX: Use theme spacing scale
                value = context.theme.getSpacing(valueKey);
              } else {
                continue;
              }
            }
          }

          if (type == 'factor') {
            setSize(root, factor: value);
            if (root == 'max-w' && (value == double.infinity || value == 1.0)) {
              setLimit(root, fixed: double.infinity);
            }
            if (root == 'min-w' && value == 0.0) setLimit(root, fixed: 0);
          } else {
            setSize(root, fixed: value);
            setLimit(root, fixed: value);
          }
        }
      }
    }

    final hasLimits = limits.isNotEmpty || limitFractions.isNotEmpty;

    if (!hasLimits &&
        width == null &&
        height == null &&
        widthFactor == null &&
        heightFactor == null) {
      return styles;
    }

    if (!hasLimits) {
      return styles.copyWith(
        width: width,
        height: height,
        widthFactor: widthFactor,
        heightFactor: heightFactor,
      );
    }

    // A root claimed by a percentage leaves no pixel limit behind it, and one
    // claimed by a length no fraction. An untouched root keeps the base's.
    double? pixels(String root) =>
        limits[root] ??
        (limitFractions.containsKey(root)
            ? (root.startsWith('min') ? 0 : double.infinity)
            : null);
    double? fraction(String root, double? base) =>
        limits.containsKey(root) ? null : limitFractions[root] ?? base;

    BoxConstraints? newConstraints;
    if (styles.constraints != null || limits.isNotEmpty) {
      final merged = (styles.constraints ?? const BoxConstraints()).copyWith(
        minWidth: pixels('min-w'),
        maxWidth: pixels('max-w'),
        minHeight: pixels('min-h'),
        maxHeight: pixels('max-h'),
      );
      // A minimum above its maximum wins, as in CSS; left as it is, the box
      // would throw on non-normalized constraints. Percentages meet the same
      // rule when they are resolved.
      newConstraints = merged.copyWith(
        maxWidth: math.max(merged.minWidth, merged.maxWidth),
        maxHeight: math.max(merged.minHeight, merged.maxHeight),
      );
    }

    return styles.copyWith(
      width: width,
      height: height,
      widthFactor: widthFactor,
      heightFactor: heightFactor,
      constraints: newConstraints,
      minWidthFraction: fraction('min-w', styles.minWidthFraction),
      maxWidthFraction: fraction('max-w', styles.maxWidthFraction),
      minHeightFraction: fraction('min-h', styles.minHeightFraction),
      maxHeightFraction: fraction('max-h', styles.maxHeightFraction),
    );
  }

  /// Checks if the parser can parse the given class name
  ///
  /// Example: w-10, h-20, max-w-30, max-h-40, min-w-50, min-h-60
  @override
  bool canParse(String className) {
    return className.startsWith('w-') ||
        className.startsWith('h-') ||
        className.startsWith('size-') ||
        className.startsWith('max-w-') ||
        className.startsWith('max-h-') ||
        className.startsWith('min-w-') ||
        className.startsWith('min-h-');
  }
}

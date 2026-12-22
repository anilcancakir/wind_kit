import 'package:material_ui/material_ui.dart';

import '../wind_context.dart';
import '../wind_style.dart';
import 'wind_parser_interface.dart';

/// The one number grammar of a bracketed length or percentage: `5`, `3.55` or
/// `.5`, never `5.` or `1.2.3`. The padding and position parsers build all
/// their bracket patterns on it, so a parser and its `hasPercentToken` always
/// agree on which classes carry a percentage.
const String bracketNumberPattern = r'(?:[0-9]+(?:\.[0-9]+)?|\.[0-9]+)';

/// One side's padding: logical pixels, or a percentage when [isPercent].
typedef _Side = ({double value, bool isPercent});

/// **Padding Parser**
///
/// Handles padding utility classes. Prefixes (like `hover:`, `md:`, `dark:`) are
/// resolved by the core parser before being passed to this parser.
///
/// ### Supported Utility Classes:
/// - **All Sides:** `p-{value}`
/// - **Horizontal Axis:** `px-{value}`
/// - **Vertical Axis:** `py-{value}`
/// - **Specific Sides:** `pt-{value}` (top), `pr-{value}` (right), `pb-{value}` (bottom), `pl-{value}` (left)
///
/// ### Values:
/// - **Theme Scale:** `p-4`, `px-1.5`, `py-1/2` (resolves via `WindThemeData.getSpacing`)
/// - **Arbitrary Values:** `p-[10px]`, `pt-[5]` (supports numeric values with optional `px` suffix)
/// - **Percentages:** `p-[3.55%]`, `pl-[5%]`, a share of the width the widget
///   is offered on every side, carried in [WindStyle.paddingFraction]. That is
///   the containing block's width as in CSS, except for a flex item, which
///   measures its own share of the row; `[0%]` is a plain zero length
///
/// Returns a [WindStyle] with resolved `padding` property using "Last Class Wins" logic.
class PaddingParser implements WindParserInterface {
  const PaddingParser();

  /// Regex for theme-based padding classes
  /// e.g., p-4, pt-2, px-1/2
  static final _themePaddingRegex = RegExp(
    r'^(?<root>p|pt|pr|pb|pl|px|py)-(?<value>[a-zA-Z0-9./]+)$',
  );

  /// Regex for arbitrary padding classes
  /// e.g., p-[10px], px-[3.5], p-[3.55%]
  static final _arbitraryPaddingRegex = RegExp(
    r'^(?<root>p|pt|pr|pb|pl|px|py)-\[(?<value>' +
        bracketNumberPattern +
        r')(?<unit>px|%)?\]$',
  );

  /// A non-zero percentage padding class behind any prefixes, e.g.
  /// `md:pl-[5%]`.
  static final _percentTokenRegex = RegExp(
    r'(?:^|\s|:)(?:p|pt|pr|pb|pl|px|py)-\[(?![0.]+%)' +
        bracketNumberPattern +
        r'%\](?=\s|$)',
  );

  /// A whole percentage padding token, its prefixes and a `[0%]` included.
  static final _wholePercentTokenRegex = RegExp(
    r'(?<!\S)(?:\S*:)?(?:p|pt|pr|pb|pl|px|py)-\[' +
        bracketNumberPattern +
        r'%\](?!\S)',
  );

  /// Whether [className] names a non-zero percentage padding under any
  /// prefix, active or not. Pass it through `WindParser.expandThemeAliases`
  /// first, so an alias holding one counts.
  ///
  /// Widgets read it to decide their tree from the text: deciding it from
  /// the resolved style would add or drop the `LayoutBuilder` when a `md:`,
  /// `dark:` or `focus:` flips, which remounts everything under it.
  static bool hasPercentToken(String? className) =>
      className != null && _percentTokenRegex.hasMatch(className);

  /// [className], its theme aliases already expanded, without any percentage
  /// padding class, `[0%]` included, so an earlier pixel class keeps its side.
  static String withoutPercentTokens(String className) =>
      className.replaceAll(_wholePercentTokenRegex, '');

  /// Parses padding-related classes and returns updated WindStyle
  ///
  /// Example:
  /// ```dart
  /// final parser = PaddingParser();
  /// final styles = WindStyle();
  /// final classes = ['p-4', 'pt-8']; // 'pt-8' will win for top padding
  /// final context = WindContext.build(context);
  /// final updatedStyles = parser.parse(styles, classes, context);
  /// ```
  @override
  WindStyle parse(
    WindStyle styles,
    List<String>? classes,
    WindContext context,
  ) {
    if (classes == null) return styles;

    final theme = context.theme;

    // "Last Class Wins" (reverse iteration) requires us to track
    // which values have been set. A side is a length or a percentage, never
    // both, so each holds the side's whole value.
    _Side? pTop;
    _Side? pBottom;
    _Side? pLeft;
    _Side? pRight;

    for (var i = classes.length - 1; i >= 0; i--) {
      final className = classes[i];
      double? value;
      String? root;
      bool isPercent = false;

      // 1. Arbitrary Values (e.g., p-[10px], p-[3.55%])
      final arbitraryMatch = _arbitraryPaddingRegex.firstMatch(className);
      if (arbitraryMatch != null) {
        root = arbitraryMatch.namedGroup('root')!;
        value = double.tryParse(arbitraryMatch.namedGroup('value')!);
        // `[0%]` is 0 at any width, so it stays a length and costs no
        // LayoutBuilder; it still wins its side over an earlier `p-4`.
        isPercent = arbitraryMatch.namedGroup('unit') == '%' && value != 0;
      }

      // 2. Theme Values (e.g., p-4, px-1/2)
      final match = _themePaddingRegex.firstMatch(className);
      if (match != null) {
        root = match.namedGroup('root')!;
        final valueKey = match.namedGroup('value')!; // "4", "1/2"

        // Use `tryGetSpacing` so an unknown token (e.g. `p-primary`) is
        // dropped by the null-guard below rather than throwing at build.
        value = theme.tryGetSpacing(valueKey);
      }

      if (value == null || root == null) continue;

      final _Side side = (value: value, isPercent: isPercent);

      // Apply "Last Class Wins" logic (only set if null)
      switch (root) {
        case 'p':
          pTop ??= side;
          pBottom ??= side;
          pLeft ??= side;
          pRight ??= side;
          break;
        case 'pt':
          pTop ??= side;
          break;
        case 'pb':
          pBottom ??= side;
          break;
        case 'pl':
          pLeft ??= side;
          break;
        case 'pr':
          pRight ??= side;
          break;
        case 'px':
          pLeft ??= side;
          pRight ??= side;
          break;
        case 'py':
          pTop ??= side;
          pBottom ??= side;
          break;
      }
    }

    final bool didChange =
        pTop != null || pBottom != null || pLeft != null || pRight != null;

    if (!didChange) {
      return styles;
    }

    final bool hasPercent = [
      pTop,
      pBottom,
      pLeft,
      pRight,
    ].any((side) => side?.isPercent ?? false);

    return styles.copyWith(
      padding: EdgeInsets.only(
        top: _length(pTop),
        bottom: _length(pBottom),
        left: _length(pLeft),
        right: _length(pRight),
      ),
      paddingFraction: hasPercent
          ? EdgeInsets.only(
              top: _fraction(pTop),
              bottom: _fraction(pBottom),
              left: _fraction(pLeft),
              right: _fraction(pRight),
            )
          : null,
    );
  }

  static double _length(_Side? side) =>
      side == null || side.isPercent ? 0.0 : side.value;

  static double _fraction(_Side? side) =>
      side != null && side.isPercent ? side.value / 100 : 0.0;

  /// Checks if the parser can parse the given class name
  @override
  bool canParse(String className) {
    return className.startsWith('p-') ||
        className.startsWith('pt-') ||
        className.startsWith('pb-') ||
        className.startsWith('pl-') ||
        className.startsWith('pr-') ||
        className.startsWith('px-') ||
        className.startsWith('py-');
  }
}

import '../wind_context.dart';
import '../wind_style.dart';
import 'wind_parser_interface.dart';

/// One side's offset: logical pixels, or a percentage when [isPercent].
typedef _Offset = ({double value, bool isPercent});

/// **The Position Parser**
///
/// Handles CSS positioning utility classes. Prefixes (like `hover:`, `md:`, `dark:`)
/// are resolved by the core parser before being passed to this parser.
///
/// ### Supported Utility Classes:
/// - **Position Type:** `relative`, `absolute` (applied), `fixed`, `sticky` (claimed but ignored)
/// - **Top:** `top-{value}`, `-top-{value}`
/// - **Right:** `right-{value}`, `-right-{value}`
/// - **Bottom:** `bottom-{value}`, `-bottom-{value}`
/// - **Left:** `left-{value}`, `-left-{value}`
/// - **Inset (All Sides):** `inset-{value}`, `-inset-{value}`
/// - **Inset Horizontal:** `inset-x-{value}`, `-inset-x-{value}`
/// - **Inset Vertical:** `inset-y-{value}`, `-inset-y-{value}`
///
/// ### Values:
/// - **Theme Scale:** `top-4`, `inset-x-2` (resolves via `WindThemeData.getSpacing`)
/// - **Arbitrary Values:** `top-[24px]`, `left-[12px]`
/// - **Percentages:** `left-[50%]`, `-top-[10%]`: `top`/`bottom` of the
///   `relative` box's height, `left`/`right` of its width, as in CSS; carried
///   in the `position*Fraction` fields of [WindStyle]
///
/// Returns a [WindStyle] with resolved position properties using "Last Class Wins" logic.
class PositionParser implements WindParserInterface {
  const PositionParser();

  /// Position type keywords
  static const _positionTypes = {'relative', 'absolute', 'fixed', 'sticky'};

  /// Regex for theme-based offset classes
  /// e.g., top-4, inset-x-2, -bottom-8
  static final _themeOffsetRegex = RegExp(
    r'^-?(?<root>top|bottom|left|right|inset-x|inset-y|inset)-(?<value>[a-zA-Z0-9./]+)$',
  );

  /// The one number grammar of a bracketed value: `5`, `3.55` or `.5`, never
  /// `5.` or `1.2.3`. Both regexes below use it, so the parser and
  /// [hasPercentToken] always agree on which classes carry a percentage.
  static const String _number = r'(?:[0-9]+(?:\.[0-9]+)?|\.[0-9]+)';

  /// Regex for arbitrary offset classes
  /// e.g., top-[24px], left-[12px], -inset-[10px], left-[50%]
  static final _arbitraryOffsetRegex = RegExp(
    r'^-?(?<root>top|bottom|left|right|inset-x|inset-y|inset)-\[(?<value>' +
        _number +
        r')(?<unit>px|%)?\]$',
  );

  /// A non-zero percentage offset class behind any prefixes, e.g.
  /// `md:-left-[50%]`.
  static final _percentTokenRegex = RegExp(
    r'(?:^|\s|:)-?(?:top|bottom|left|right|inset-x|inset-y|inset)-\[(?![0.]+%)' +
        _number +
        r'%\](?=\s|$)',
  );

  /// Whether [className] names a non-zero percentage offset under any prefix,
  /// active or not, so the positioned wrapper stays the same across a prefix
  /// flip. Pass it through `WindParser.expandThemeAliases` first, so an alias
  /// holding one counts.
  static bool hasPercentToken(String? className) =>
      className != null && _percentTokenRegex.hasMatch(className);

  @override
  WindStyle parse(
    WindStyle styles,
    List<String>? classes,
    WindContext context,
  ) {
    if (classes == null) return styles;

    final theme = context.theme;

    // "Last Class Wins" (reverse iteration) requires us to track
    // which values have been set.
    WindPositionType? positionType;
    _Offset? pTop;
    _Offset? pRight;
    _Offset? pBottom;
    _Offset? pLeft;

    for (var i = classes.length - 1; i >= 0; i--) {
      final className = classes[i];

      // 1. Position type keywords
      if (_positionTypes.contains(className)) {
        if (positionType == null) {
          // Only relative and absolute produce a style change
          if (className == 'relative') {
            positionType = WindPositionType.relative;
          } else if (className == 'absolute') {
            positionType = WindPositionType.absolute;
          }
          // fixed/sticky are claimed but ignored, no style change
        }
        continue;
      }

      // Detect negative prefix
      final isNegative = className.startsWith('-');

      double? value;
      String? root;
      bool isPercent = false;

      // 2. Arbitrary Values (e.g., top-[24px], left-[50%])
      final arbitraryMatch = _arbitraryOffsetRegex.firstMatch(className);
      if (arbitraryMatch != null) {
        root = arbitraryMatch.namedGroup('root')!;
        value = double.tryParse(arbitraryMatch.namedGroup('value')!);
        // `[0%]` is 0 at any size, so it stays a plain `Positioned` length.
        isPercent = arbitraryMatch.namedGroup('unit') == '%' && value != 0;
      }

      // 3. Theme Values (e.g., top-4, inset-x-2)
      if (value == null) {
        final themeMatch = _themeOffsetRegex.firstMatch(className);
        if (themeMatch != null) {
          root = themeMatch.namedGroup('root')!;
          final valueKey = themeMatch.namedGroup('value')!;
          // Use `tryGetSpacing` so an unknown token (e.g. `top-abc`) is
          // dropped by the null-guard below rather than throwing at build.
          value = theme.tryGetSpacing(valueKey);
        }
      }

      if (value == null || root == null) continue;

      final _Offset offset = (
        value: isNegative ? -value : value,
        isPercent: isPercent,
      );

      // Apply "Last Class Wins" logic (only set if null)
      switch (root) {
        case 'top':
          pTop ??= offset;
          break;
        case 'bottom':
          pBottom ??= offset;
          break;
        case 'left':
          pLeft ??= offset;
          break;
        case 'right':
          pRight ??= offset;
          break;
        case 'inset':
          pTop ??= offset;
          pRight ??= offset;
          pBottom ??= offset;
          pLeft ??= offset;
          break;
        case 'inset-x':
          pLeft ??= offset;
          pRight ??= offset;
          break;
        case 'inset-y':
          pTop ??= offset;
          pBottom ??= offset;
          break;
      }
    }

    final bool didChange =
        positionType != null ||
        pTop != null ||
        pRight != null ||
        pBottom != null ||
        pLeft != null;

    if (!didChange) {
      return styles;
    }

    return styles.copyWith(
      positionType: positionType,
      positionTop: _length(pTop),
      positionRight: _length(pRight),
      positionBottom: _length(pBottom),
      positionLeft: _length(pLeft),
      positionTopFraction: _fraction(pTop),
      positionRightFraction: _fraction(pRight),
      positionBottomFraction: _fraction(pBottom),
      positionLeftFraction: _fraction(pLeft),
    );
  }

  static double? _length(_Offset? offset) =>
      offset == null || offset.isPercent ? null : offset.value;

  static double? _fraction(_Offset? offset) =>
      offset != null && offset.isPercent ? offset.value / 100 : null;

  @override
  bool canParse(String className) {
    if (_positionTypes.contains(className)) return true;

    return className.startsWith('top-') ||
        className.startsWith('bottom-') ||
        className.startsWith('left-') ||
        className.startsWith('right-') ||
        className.startsWith('inset-') ||
        className.startsWith('-top-') ||
        className.startsWith('-bottom-') ||
        className.startsWith('-left-') ||
        className.startsWith('-right-') ||
        className.startsWith('-inset-');
  }
}

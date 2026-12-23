import '../wind_context.dart';
import '../wind_style.dart';
import 'wind_parser_interface.dart';

/// **Grayscale Parser**
///
/// Handles how much of its colour an element is drawn without.
///
/// ### Supported Utility Classes:
/// - `grayscale` (1, grey) and `grayscale-0` (0, its own colours)
/// - **Arbitrary:** `grayscale-[{number}]`, from 0 to 1
///
/// An arbitrary value that is malformed or outside 0 to 1 is dropped, so an
/// earlier class keeps its effect. A named step (`grayscale-50`) is not
/// claimed and reaches the unknown-class warning.
///
/// Returns a [WindStyle] with a `grayscale` amount.
class GrayscaleParser implements WindParserInterface {
  const GrayscaleParser();

  static final RegExp _grayscaleRegex = RegExp(
    r'^grayscale(?:-(?:(?<none>0)|\[(?<value>[^\]]*)\]))?$',
  );

  static final RegExp _numberRegex = RegExp(
    r'^(?:[0-9]+(?:\.[0-9]+)?|\.[0-9]+)$',
  );

  static final RegExp _namedRegex = RegExp(
    r'(?<![^\s:])grayscale(?:-0|-\[[^\]]*\])?(?!\S)',
  );

  /// Whether [className], a whole className, holds a grayscale class under any
  /// prefix. A theme colour of that name (`bg-grayscale-100`) is not one.
  static bool isNamedIn(String className) => _namedRegex.hasMatch(className);

  @override
  bool canParse(String className) => _grayscaleRegex.hasMatch(className);

  @override
  WindStyle parse(
    WindStyle styles,
    List<String>? classes,
    WindContext context,
  ) {
    if (classes == null) return styles;

    // Reverse iteration for "last class wins"
    for (final String className in classes.reversed) {
      final double? amount = _amountOf(className);
      if (amount != null) return styles.copyWith(grayscale: amount);
    }

    return styles;
  }

  static double? _amountOf(String className) {
    final RegExpMatch? match = _grayscaleRegex.firstMatch(className);
    if (match == null) return null;
    if (match.namedGroup('none') != null) return 0;

    final String? value = match.namedGroup('value');
    if (value == null) return 1;
    if (!_numberRegex.hasMatch(value)) return null;

    final double amount = double.parse(value);

    return amount <= 1 ? amount : null;
  }
}

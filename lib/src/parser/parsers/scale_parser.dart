import '../wind_context.dart';
import '../wind_style.dart';
import 'wind_parser_interface.dart';

/// **Scale Parser**
///
/// Handles the uniform scale a box is painted at.
///
/// ### Supported Utility Classes:
/// - **Presets:** `scale-{0|50|75|90|95|100|105|110|125|150}`
/// - **Arbitrary:** `scale-[{number}]`, a factor and not a percentage
///
/// The per-axis `scale-x-*` and `scale-y-*` are not claimed, so they reach the
/// unknown-class warning instead of being dropped without one.
///
/// Returns a [WindStyle] with a `scale` factor.
class ScaleParser implements WindParserInterface {
  const ScaleParser();

  static final RegExp _scaleRegex = RegExp(r'^scale-(?![xyz]-)(?<value>.+)$');

  static final RegExp _arbitraryRegex = RegExp(
    r'^\[(?<number>[0-9]+(?:\.[0-9]+)?|\.[0-9]+)\]$',
  );

  @override
  bool canParse(String className) => _scaleRegex.hasMatch(className);

  @override
  WindStyle parse(
    WindStyle styles,
    List<String>? classes,
    WindContext context,
  ) {
    if (classes == null) return styles;

    // Reverse iteration for "last class wins"
    for (final String className in classes.reversed) {
      final String? value = _scaleRegex
          .firstMatch(className)
          ?.namedGroup('value');
      if (value == null) continue;

      final String? number = _arbitraryRegex
          .firstMatch(value)
          ?.namedGroup('number');
      final double? scale = number == null
          ? context.theme.scales[value]
          : double.parse(number);
      if (scale != null) return styles.copyWith(scale: scale);
    }

    return styles;
  }
}

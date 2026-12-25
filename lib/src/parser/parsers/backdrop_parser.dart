import '../wind_context.dart';
import '../wind_style.dart';
import 'wind_parser_interface.dart';

/// **Backdrop Parser**
///
/// Handles the filter applied to what is painted behind an element.
///
/// ### Supported Utility Classes:
/// - `backdrop-blur` and `backdrop-blur-{step}`, a step of
///   `WindThemeData.blurs` (`none`, `xs`, `sm`, `md`, `lg`, `xl`, `2xl`, `3xl`)
/// - **Arbitrary:** `backdrop-blur-[14px]`, the `px` optional
/// - `backdrop-saturate-{percent}`, such as `backdrop-saturate-150`
/// - **Arbitrary:** `backdrop-saturate-[1.9]`, a factor
///
/// An unknown step or a malformed arbitrary value is dropped, so an earlier
/// class keeps its effect.
///
/// Returns a [WindStyle] with `backdropBlur` and `backdropSaturate`.
class BackdropParser implements WindParserInterface {
  const BackdropParser();

  static final RegExp _blurRegex = RegExp(
    r'^backdrop-blur(?:-(?<step>[a-zA-Z0-9]+)|-\[(?<value>[^\]]*)\])?$',
  );

  static final RegExp _saturateRegex = RegExp(
    r'^backdrop-saturate-(?:(?<percent>[0-9]+)|\[(?<value>[^\]]*)\])$',
  );

  static final RegExp _pixelRegex = RegExp(
    r'^(?<number>[0-9]+(?:\.[0-9]+)?|\.[0-9]+)(?:px)?$',
  );

  static final RegExp _factorRegex = RegExp(
    r'^(?:[0-9]+(?:\.[0-9]+)?|\.[0-9]+)$',
  );

  static final RegExp _namedRegex = RegExp(
    r'(?<![^\s:])backdrop-(?:blur|saturate)(?:-[^\s:]*)?(?!\S)',
  );

  /// Whether [className], a whole className, holds a backdrop filter class
  /// under any prefix.
  static bool isNamedIn(String className) => _namedRegex.hasMatch(className);

  @override
  bool canParse(String className) =>
      _blurRegex.hasMatch(className) || _saturateRegex.hasMatch(className);

  @override
  WindStyle parse(
    WindStyle styles,
    List<String>? classes,
    WindContext context,
  ) {
    if (classes == null) return styles;

    double? blur;
    double? saturate;

    // Reverse iteration for "last class wins"
    for (final String className in classes.reversed) {
      blur ??= _blurOf(className, context);
      saturate ??= _saturateOf(className);
    }

    return styles.copyWith(backdropBlur: blur, backdropSaturate: saturate);
  }

  static double? _blurOf(String className, WindContext context) {
    final RegExpMatch? match = _blurRegex.firstMatch(className);
    if (match == null) return null;

    final String? value = match.namedGroup('value');
    if (value == null) {
      return context.theme.blurs[match.namedGroup('step') ?? 'DEFAULT'];
    }

    final String? number = _pixelRegex.firstMatch(value)?.namedGroup('number');

    return number == null ? null : double.parse(number);
  }

  static double? _saturateOf(String className) {
    final RegExpMatch? match = _saturateRegex.firstMatch(className);
    if (match == null) return null;

    final String? percent = match.namedGroup('percent');
    if (percent != null) return int.parse(percent) / 100;

    final String value = match.namedGroup('value')!;

    return _factorRegex.hasMatch(value) ? double.parse(value) : null;
  }
}

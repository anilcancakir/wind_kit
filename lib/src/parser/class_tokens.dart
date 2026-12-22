/// The classes of [className], split on any run of the whitespace `\s` matches.
///
/// Written out because every className passes through here on its first build,
/// and a regular expression split of the same text costs several times more.
List<String> classTokens(String className) {
  final List<String> tokens = <String>[];
  int start = -1;
  for (int i = 0; i < className.length; i++) {
    if (_isWhitespace(className.codeUnitAt(i))) {
      if (start != -1) tokens.add(className.substring(start, i));
      start = -1;
    } else if (start == -1) {
      start = i;
    }
  }
  if (start != -1) tokens.add(className.substring(start));

  return tokens;
}

bool _isWhitespace(int unit) {
  if (unit <= 0x20) return unit == 0x20 || (unit >= 0x09 && unit <= 0x0D);
  if (unit < 0xA0) return false;

  return unit == 0xA0 ||
      unit == 0x1680 ||
      (unit >= 0x2000 && unit <= 0x200A) ||
      unit == 0x2028 ||
      unit == 0x2029 ||
      unit == 0x202F ||
      unit == 0x205F ||
      unit == 0x3000 ||
      unit == 0xFEFF;
}

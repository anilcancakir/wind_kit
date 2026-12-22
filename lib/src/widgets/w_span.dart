import 'package:flutter/foundation.dart';

/// **One Styled Part of a Paragraph**
///
/// A piece of the text `WText.rich` draws, with a className of its own. It is
/// a value and not a widget: it has no box, so it flows and wraps with the
/// words around it.
///
/// ### Supported Features:
/// - **Typography:** the `text-*` colour and size, `font-*`, `italic`,
///   decoration, `tracking-*`, `leading-*`, numeric variants and case
///   transforms, each over the style of the paragraph
/// - **Background:** a solid `bg-*` behind the words
/// - **Wrapping:** `whitespace-nowrap` keeps the words of the span together
/// - **Visibility:** `hidden` drops the span, from the semantics as well
///
/// Classes that need a box (padding, margin, size, flex, alignment, borders,
/// `truncate`, `line-clamp-*`) are ignored here and belong on the `WText`.
///
/// ### Example Usage:
///
/// ```dart
/// WText.rich(
///   [
///     WSpan('Stir for '),
///     WSpan('6 minutes', className: 'font-bold whitespace-nowrap'),
///     WSpan(' over low heat.'),
///   ],
///   className: 'text-lg text-gray-800 dark:text-gray-100',
/// )
/// ```
@immutable
final class WSpan {
  /// The text of this part, the spaces to its neighbours included.
  final String text;

  /// The utility classes merged over the style of the paragraph; null draws
  /// the span in that style.
  final String? className;

  const WSpan(this.text, {this.className});

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is WSpan && text == other.text && className == other.className;

  @override
  int get hashCode => Object.hash(text, className);

  @override
  String toString() => "WSpan('$text', className: $className)";
}

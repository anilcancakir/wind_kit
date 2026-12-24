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
/// - **Links:** [onTap] makes the words a link with a click cursor, announced
///   as one; `hover:` and `active:` then follow the pointer on these words
///
/// Classes that need a box (padding, margin, size, flex, alignment, borders,
/// `truncate`, `line-clamp-*`) are ignored here and belong on the `WText`.
///
/// **A link here cannot take keyboard focus**, so Tab passes it and `focus:`
/// does not follow it: Flutter gives focus to widgets, never to a part of a
/// text. Offer the same target as a control as well (a `WButton`, a tappable
/// `WAnchor`) where it has to be reachable by keyboard.
///
/// ### Example Usage:
///
/// ```dart
/// WText.rich(
///   [
///     WSpan('Stir for '),
///     WSpan('6 minutes', className: 'font-bold whitespace-nowrap'),
///     WSpan(' over low heat. '),
///     WSpan('Why?', className: 'underline', onTap: openTip),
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

  /// Called when the words of this part are tapped; it makes them a link.
  ///
  /// When the list of spans changes during a press, the link is found again by
  /// [text] and [semanticsLabel]: links that read the same need labels of their
  /// own to be told apart. While the number of spans stays the same, a link
  /// whose words change in place keeps the press, so a countdown stays
  /// tappable.
  final VoidCallback? onTap;

  /// Spoken by a screen reader in place of [text], as written here: a case
  /// transform does not touch it.
  final String? semanticsLabel;

  const WSpan(this.text, {this.className, this.onTap, this.semanticsLabel});

  /// The callback counts, so a closure written in `build` makes a new value
  /// each time: two parts that do different things are not equal. `WText` does
  /// not compare spans, so a new closure alone costs neither a recognizer nor a
  /// press.
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is WSpan &&
          text == other.text &&
          className == other.className &&
          onTap == other.onTap &&
          semanticsLabel == other.semanticsLabel;

  @override
  int get hashCode => Object.hash(text, className, onTap, semanticsLabel);

  @override
  String toString() => "WSpan('$text', className: $className)";
}

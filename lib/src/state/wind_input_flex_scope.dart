import 'package:flutter/widgets.dart';

/// Tells a `WInput` or a `WCodeInput` how its row shrinks its children, in
/// place of the `Flexible` the row puts around any other child.
///
/// An input picks its flex from classes that come and go with a breakpoint, a
/// state or its own focus. A second `Flexible` around the input's own throws,
/// and one the row put on only while the input has none would mount the input,
/// and what was typed into it, again. So the input does the wrapping for both.
class WindInputFlexScope extends InheritedWidget {
  const WindInputFlexScope({
    super.key,
    required this.shrinks,
    required this.input,
    required super.child,
  });

  /// The input this scope is about, which [child] is or holds.
  final Widget input;

  /// Whether the input takes a loose share while its own flex class is off: the
  /// row shrinks its children now, or a `WCodeInput` fills it with `w-full`.
  /// False while a sibling takes the free space, and in a column: the input
  /// holds its `Flexible` then, with a zero flex.
  final bool shrinks;

  /// The [shrinks] of the scope about [input] itself, not one about an ancestor
  /// of it, or null without one.
  static bool? shrinksOf(BuildContext context, Widget input) {
    final WindInputFlexScope? scope = context
        .dependOnInheritedWidgetOfExactType<WindInputFlexScope>();

    return identical(scope?.input, input) ? scope?.shrinks : null;
  }

  /// A new [child] rebuilds anyway.
  @override
  bool updateShouldNotify(WindInputFlexScope oldWidget) =>
      oldWidget.shrinks != shrinks;
}

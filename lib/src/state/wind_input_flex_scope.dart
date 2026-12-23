import 'package:flutter/widgets.dart';

/// Tells a `WInput` that its row shrinks its children, in place of the
/// `Flexible` the row puts around any other child.
///
/// An input picks its flex from classes that come and go with a breakpoint, a
/// state or its own focus. The row cannot know which are active, and a second
/// `Flexible` around the input's own throws, so the input does the wrapping
/// for both.
class WindInputFlexScope extends InheritedWidget {
  const WindInputFlexScope({super.key, required super.child});

  /// Whether [input] itself, not an ancestor of it, is the child of a scope.
  static bool covers(BuildContext context, Widget input) => identical(
    context.dependOnInheritedWidgetOfExactType<WindInputFlexScope>()?.child,
    input,
  );

  /// The answer changes only with [child], and a new child rebuilds anyway.
  @override
  bool updateShouldNotify(WindInputFlexScope oldWidget) => false;
}

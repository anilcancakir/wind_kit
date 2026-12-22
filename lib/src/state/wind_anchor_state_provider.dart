import 'package:flutter/foundation.dart' show internal;
import 'package:material_ui/material_ui.dart';

import 'wind_anchor_state.dart';

/// What a descendant reads when it does not follow the whole state.
enum WindAnchorAspect {
  /// Everything but the press.
  resting,
}

/// **The State Propagator**
///
/// `WindAnchorStateProvider` is an [InheritedModel] that bubbles up the current
/// [WindAnchorState] to all its descendants.
///
/// This allows widgets deep in the tree to know if they are being hovered or focused
/// without explicitly passing `isHovering` parameters down every level.
///
/// ### How it works:
///
/// 1.  `WAnchor` detects a hover/focus event.
/// 2.  It wraps its children in a `WindAnchorStateProvider` with new state.
/// 3.  Descendants call `WindAnchorStateProvider.of(context)` to read the state.
class WindAnchorStateProvider extends InheritedModel<WindAnchorAspect> {
  /// The current pressable state being provided to descendants.
  final WindAnchorState state;

  /// Creates a `WindStateProvider` to hold the given [state].
  ///
  /// The [state] and [child] arguments are required.
  const WindAnchorStateProvider({
    super.key,
    required this.state,
    required super.child,
  });

  /// Retrieves the nearest `WindPressableState` from an ancestor `WindStateProvider`.
  ///
  /// This method subscribes the calling `BuildContext` to changes in the
  /// `WindStateProvider`. When the state changes, the dependent widget will be
  /// rebuilt.
  ///
  /// If no `WindStateProvider` is found in the ancestry, it returns `null`.
  ///
  /// ### Example
  /// ```dart
  /// final pressableState = WindStateProvider.of(context);
  /// final isHovering = pressableState?.isHovering ?? false;
  /// ```
  static WindAnchorState? of(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<WindAnchorStateProvider>()
        ?.state;
  }

  /// [of] for a descendant that shows no press: it is not rebuilt when one
  /// starts or ends, and the state it gets never reports one.
  ///
  /// A press comes with every tap and every scroll that starts on the anchor,
  /// so without this each of them rebuilt all the styled widgets inside.
  @internal
  static WindAnchorState? restingOf(BuildContext context) {
    // By hand rather than `InheritedModel.inheritFrom`, which builds a list on
    // every call: each styled widget comes through here on every build.
    final InheritedElement? provider = context
        .getElementForInheritedWidgetOfExactType<WindAnchorStateProvider>();
    if (provider == null) return null;

    final InheritedWidget widget = context.dependOnInheritedElement(
      provider,
      aspect: WindAnchorAspect.resting,
    );

    return (widget as WindAnchorStateProvider).state.resting;
  }

  /// Determines whether the framework should notify widgets that inherit from this widget.
  ///
  /// This method is called when the `WindStateProvider` is rebuilt. It compares
  /// the old state with the new state. If they are different, it returns `true`,
  /// triggering a rebuild of dependent widgets.
  @override
  bool updateShouldNotify(WindAnchorStateProvider oldWidget) {
    return oldWidget.state != state;
  }

  @override
  bool updateShouldNotifyDependent(
    WindAnchorStateProvider oldWidget,
    Set<WindAnchorAspect> dependencies,
  ) {
    return oldWidget.state.resting != state.resting;
  }
}

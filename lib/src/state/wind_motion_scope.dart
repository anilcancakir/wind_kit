import 'package:flutter/widgets.dart';

/// Whether the user asked for less motion, through Android's animator setting
/// ([MediaQueryData.disableAnimations], a subtree override included) or iOS
/// Reduce Motion.
///
/// Read it where a widget builds, never in a parser: a parsed style is cached
/// under a key that does not carry these settings. [context] rebuilds when
/// either changes; for Reduce Motion that needs a `WindTheme` above it, and
/// without one the setting is read only when this is called.
///
/// `MediaQueryData.reduceMotion` first shipped in Flutter 3.50.0 and Wind
/// supports 3.47, where a change of the iOS setting does not even rebuild the
/// [MediaQuery]. The platform feature is read instead, so on 3.50 and later a
/// `MediaQuery` that overrides `reduceMotion` for a subtree is not seen.
bool wReducesMotion(BuildContext context) {
  if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) return true;

  return context.dependOnInheritedWidgetOfExactType<_ReduceMotion>()?.enabled ??
      _platformReducesMotion;
}

/// [requested] for a transition that moves, resizes or scales: zero when it
/// is null or when [wReducesMotion]. A fade keeps its own duration (which
/// Flutter itself shortens under Android's setting), because it is the accepted
/// replacement for movement. `WImage` asks here for its fade-in all the same,
/// so that an arriving image cuts in.
Duration wMotionDuration(BuildContext context, Duration? requested) {
  if (requested == null || requested == Duration.zero) return Duration.zero;

  return wReducesMotion(context) ? Duration.zero : requested;
}

bool get _platformReducesMotion => WidgetsBinding
    .instance
    .platformDispatcher
    .accessibilityFeatures
    .reduceMotion;

/// Publishes the platform's Reduce Motion setting to [wReducesMotion] and
/// rebuilds its readers when the user changes it. `WindTheme` installs one.
class WindMotionScope extends StatefulWidget {
  const WindMotionScope({super.key, required this.child});

  /// The subtree that reads the setting.
  final Widget child;

  @override
  State<WindMotionScope> createState() => _WindMotionScopeState();
}

class _WindMotionScopeState extends State<WindMotionScope>
    with WidgetsBindingObserver {
  bool _enabled = _platformReducesMotion;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAccessibilityFeatures() {
    if (_enabled == _platformReducesMotion) return;
    setState(() => _enabled = _platformReducesMotion);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _ReduceMotion(enabled: _enabled, child: widget.child);
}

class _ReduceMotion extends InheritedWidget {
  const _ReduceMotion({required this.enabled, required super.child});

  final bool enabled;

  @override
  bool updateShouldNotify(_ReduceMotion oldWidget) =>
      enabled != oldWidget.enabled;
}

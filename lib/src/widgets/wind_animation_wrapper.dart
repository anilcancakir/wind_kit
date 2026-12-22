import 'package:material_ui/material_ui.dart';

import '../parser/wind_style.dart';
import '../state/wind_motion_scope.dart';

/// Wraps a widget in the appropriate animation based on [WindAnimationType].
///
/// **Supported Animations:**
/// - `spin` → Infinite rotation (loading indicators)
/// - `ping` → Scaling ripple effect (notifications)
/// - `pulse` → Opacity fading (skeleton loaders)
/// - `bounce` → Vertical jumping (attention grabbers)
///
/// When the user asks for less motion (Android's animator setting or iOS
/// Reduce Motion), `ping` and `bounce` are movement and show the child still;
/// `spin` and `pulse` report progress and keep running.
///
/// This widget is typically controlled via `animate-*` utility classes.
class WindAnimationWrapper extends StatefulWidget {
  final Widget child;
  final WindAnimationType animationType;
  final Duration duration;
  final Curve curve;

  const WindAnimationWrapper({
    super.key,
    required this.child,
    required this.animationType,
    this.duration = const Duration(milliseconds: 1000),
    this.curve = Curves.linear,
  });

  @override
  State<WindAnimationWrapper> createState() => _WindAnimationWrapperState();
}

class _WindAnimationWrapperState extends State<WindAnimationWrapper>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  /// Whether a movement is held still; null before the first resolution.
  bool? _atRest;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(duration: widget.duration, vsync: this);
  }

  /// Starts the animation on mount and stops or resumes it when the
  /// reduced-motion setting changes; another dependency change leaves it alone.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final bool atRest = _resolveAtRest();
    if (atRest == _atRest) return;
    _atRest = atRest;
    _setupAnimation();
  }

  bool _resolveAtRest() => switch (widget.animationType) {
    WindAnimationType.ping ||
    WindAnimationType.bounce => wReducesMotion(context),
    WindAnimationType.spin ||
    WindAnimationType.pulse ||
    WindAnimationType.none => false,
  };

  void _setupAnimation() {
    if (_atRest!) {
      _controller.stop();
      _animation = const AlwaysStoppedAnimation<double>(0);
      return;
    }

    switch (widget.animationType) {
      case WindAnimationType.spin:
        _animation = Tween<double>(begin: 0.0, end: 1.0).animate(_controller);
        _controller.repeat();
        break;
      case WindAnimationType.ping:
        _animation = Tween<double>(
          begin: 1.0,
          end: 1.5,
        ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOut));
        _controller.repeat();
        break;
      case WindAnimationType.pulse:
        _animation = Tween<double>(begin: 1.0, end: 0.5).animate(
          CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
        );
        _controller.repeat(reverse: true);
        break;
      case WindAnimationType.bounce:
        _animation = Tween<double>(begin: 0.0, end: -0.25).animate(
          CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
        );
        _controller.repeat(reverse: true);
        break;
      case WindAnimationType.none:
        // No animation
        break;
    }
  }

  @override
  void didUpdateWidget(WindAnimationWrapper oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animationType != widget.animationType ||
        oldWidget.duration != widget.duration) {
      _controller.stop();
      _controller.duration = widget.duration;
      _atRest = _resolveAtRest();
      _setupAnimation();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    switch (widget.animationType) {
      case WindAnimationType.spin:
        return RotationTransition(turns: _animation, child: widget.child);
      case WindAnimationType.ping:
        return AnimatedBuilder(
          animation: _animation,
          builder: (context, child) {
            // At rest it is the plain child, not the first frame, which is
            // already half faded.
            return Opacity(
              opacity: _atRest!
                  ? 1.0
                  : (1.5 - _animation.value).clamp(0.0, 1.0),
              child: Transform.scale(
                scale: _atRest! ? 1.0 : _animation.value,
                child: child,
              ),
            );
          },
          child: widget.child,
        );
      case WindAnimationType.pulse:
        return FadeTransition(opacity: _animation, child: widget.child);
      case WindAnimationType.bounce:
        return AnimatedBuilder(
          animation: _animation,
          builder: (context, child) {
            return Transform.translate(
              offset: Offset(0, _animation.value * 20),
              child: child,
            );
          },
          child: widget.child,
        );
      case WindAnimationType.none:
        return widget.child;
    }
  }
}

/// Helper function to wrap a widget with animation if animationType is set.
Widget wrapWithAnimation({
  required Widget child,
  WindAnimationType? animationType,
  Duration? duration,
  Curve? curve,
}) {
  if (animationType == null || animationType == WindAnimationType.none) {
    return child;
  }

  return WindAnimationWrapper(
    animationType: animationType,
    duration: duration ?? const Duration(milliseconds: 1000),
    curve: curve ?? Curves.linear,
    child: child,
  );
}

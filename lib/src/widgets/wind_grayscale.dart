import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../parser/wind_style.dart';
import '../utils/wind_perf_counters.dart';

/// [child] without the colour [styles] takes away (`grayscale`), or [child]
/// itself when its className names no grayscale class.
///
/// The amount runs over the `duration-*` of [styles], under a reduced-motion
/// setting too: a colour that fades moves nothing.
Widget wrapWithGrayscale({required Widget child, required WindStyle styles}) {
  final double? amount = styles.grayscale;
  if (amount == null) return child;

  WindPerfCounters.recordWrapperEmission('WindGrayscale');

  return WindGrayscale(
    amount: amount,
    duration: styles.transitionDuration ?? Duration.zero,
    curve: styles.transitionCurve ?? Curves.linear,
    child: child,
  );
}

/// Draws [child] with [amount] of its colour taken away, animating a change.
///
/// Flutter's `ColorFiltered` pushes a layer whatever its filter, and adding or
/// removing it remounts the child. This one stays in the tree and pushes its
/// one layer only while [amount] is above zero.
class WindGrayscale extends ImplicitlyAnimatedWidget {
  /// Creates a [WindGrayscale].
  const WindGrayscale({
    super.key,
    required this.amount,
    required super.duration,
    super.curve,
    required this.child,
  });

  /// From 0 (the child's own colours) to 1 (grey).
  final double amount;

  /// The widget to draw, shadow and all.
  final Widget child;

  @override
  AnimatedWidgetBaseState<WindGrayscale> createState() => _WindGrayscaleState();
}

class _WindGrayscaleState extends AnimatedWidgetBaseState<WindGrayscale> {
  Tween<double>? _amount;

  @override
  void forEachTween(TweenVisitor<dynamic> visitor) {
    _amount = visitor(
      _amount,
      widget.amount,
      (dynamic value) => Tween<double>(begin: value as double),
    ) as Tween<double>?;
  }

  @override
  Widget build(BuildContext context) => _GrayscaleFilter(
    // A curve of the theme may overshoot.
    amount: _amount!.evaluate(animation).clamp(0.0, 1.0),
    child: widget.child,
  );
}

/// The filter layer of a [WindGrayscale].
///
/// An [OffsetLayer], which Flutter's `ColorFilterLayer` is not, so that a new
/// amount updates the layer without painting the children again.
class WindGrayscaleLayer extends OffsetLayer {
  /// From 0 (the children's own colours) to 1 (grey).
  double get amount => _amount;
  double _amount = 1;
  set amount(double value) {
    if (value == _amount) return;
    _amount = value;
    markNeedsAddToScene();
  }

  @override
  void addToScene(ui.SceneBuilder builder) {
    engineLayer = builder.pushColorFilter(
      ColorFilter.matrix(_matrix(_amount)),
      oldLayer: engineLayer as ui.ColorFilterEngineLayer?,
    );
    builder.pushOffset(offset.dx, offset.dy);
    addChildrenToScene(builder);
    builder.pop();
    builder.pop();
  }

  /// The Rec. 709 luminance matrix of the CSS `grayscale()` filter, mixed with
  /// the identity by [amount]. The alpha stays, so a fade composes with it.
  static List<double> _matrix(double amount) {
    const double red = 0.2126;
    const double green = 0.7152;
    const double blue = 0.0722;
    final double kept = 1 - amount;
    final double r = red * amount;
    final double g = green * amount;
    final double b = blue * amount;

    return <double>[
      ...[r + kept, g, b, 0, 0],
      ...[r, g + kept, b, 0, 0],
      ...[r, g, b + kept, 0, 0],
      ...[0, 0, 0, 1, 0],
    ];
  }
}

class _GrayscaleFilter extends SingleChildRenderObjectWidget {
  const _GrayscaleFilter({required this.amount, super.child});

  final double amount;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderGrayscale(amount);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderGrayscale renderObject,
  ) => renderObject.amount = amount;
}

class _RenderGrayscale extends RenderProxyBox {
  _RenderGrayscale(this._amount);

  double _amount;
  set amount(double value) {
    if (value == _amount) return;
    final bool filtered = alwaysNeedsCompositing;
    _amount = value;
    if (alwaysNeedsCompositing != filtered) markNeedsCompositingBitsUpdate();
    markNeedsCompositedLayerUpdate();
  }

  @override
  bool get alwaysNeedsCompositing => child != null && _amount > 0;

  @override
  bool get isRepaintBoundary => alwaysNeedsCompositing;

  @override
  OffsetLayer updateCompositedLayer({
    required covariant WindGrayscaleLayer? oldLayer,
  }) => (oldLayer ?? WindGrayscaleLayer())..amount = _amount;
}

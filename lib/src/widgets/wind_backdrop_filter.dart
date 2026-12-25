import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../parser/wind_style.dart';
import '../utils/wind_perf_counters.dart';

/// [child], the painted box, over what [styles] filters behind it
/// (`backdrop-blur-*`, `backdrop-saturate-*`), or [child] itself when its
/// className names no such class.
///
/// The filter is clipped to [borderRadius], the radius of [styles] when null.
/// The clip covers the filter alone, so the shadow and the ring of the box are
/// painted outside it, over the filtered backdrop. A box with a shadow also
/// takes [backdropDecoration], which keeps the shadow out of the box.
///
/// The wrapper stays in the tree while a prefix is off and under high contrast,
/// when no filter is built, so neither change remounts the child.
Widget wrapWithBackdropFilter({
  required Widget child,
  required WindStyle styles,
  BorderRadiusGeometry? borderRadius,
}) {
  if (!_hasBackdrop(styles)) return child;

  WindPerfCounters.recordWrapperEmission('WindBackdropFilter');

  return _WindBackdropFilter(
    blur: styles.backdropBlur ?? 0,
    saturate: styles.backdropSaturate ?? 1,
    borderRadius:
        borderRadius ?? styles.decoration?.borderRadius ?? BorderRadius.zero,
    child: child,
  );
}

/// [decoration], the decoration of a box [wrapWithBackdropFilter] wraps: with a
/// backdrop class its shadow is painted outside the box only, as CSS paints an
/// outer `box-shadow`, so a translucent background shows none of it through.
/// Any other box keeps [decoration] itself.
BoxDecoration? backdropDecoration(BoxDecoration? decoration, WindStyle styles) {
  if (decoration == null || !_hasBackdrop(styles)) return decoration;

  return _OutsideShadowDecoration.of(decoration);
}

/// Whether the className names a backdrop class, one whose prefix is off now
/// included.
bool _hasBackdrop(WindStyle styles) =>
    styles.backdropBlur != null || styles.backdropSaturate != null;

/// A [BoxDecoration] whose shadows stop at the edge of the box, on its own
/// shape. Flutter paints a [BoxShadow] over the whole box, under the background.
class _OutsideShadowDecoration extends BoxDecoration {
  _OutsideShadowDecoration.of(BoxDecoration decoration)
    : _source = decoration is _OutsideShadowDecoration
          ? decoration._source
          : decoration,
      super(
        color: decoration.color,
        image: decoration.image,
        border: decoration.border,
        borderRadius: decoration.borderRadius,
        boxShadow: decoration.boxShadow,
        gradient: decoration.gradient,
        backgroundBlendMode: decoration.backgroundBlendMode,
        shape: decoration.shape,
      );

  final BoxDecoration _source;

  // The idle decoration of a box whose state is off takes no pointer.
  @override
  bool hitTest(Size size, Offset position, {TextDirection? textDirection}) =>
      _source.hitTest(size, position, textDirection: textDirection);

  // A `duration-*` tween from or to this box stays one, so the cut holds while
  // the shadow animates.
  @override
  BoxDecoration? lerpFrom(Decoration? a, double t) =>
      _cut(super.lerpFrom(a, t));

  @override
  BoxDecoration? lerpTo(Decoration? b, double t) => _cut(super.lerpTo(b, t));

  static BoxDecoration? _cut(BoxDecoration? lerped) =>
      lerped == null ? null : _OutsideShadowDecoration.of(lerped);

  @override
  BoxPainter createBoxPainter([VoidCallback? onChanged]) =>
      _OutsideShadowPainter(this, onChanged);
}

/// Paints the shadows clipped to outside the box, then the box without them.
class _OutsideShadowPainter extends BoxPainter {
  _OutsideShadowPainter(this.decoration, VoidCallback? onChanged)
    : _shadow = BoxDecoration(
        borderRadius: decoration.borderRadius,
        boxShadow: decoration.boxShadow,
        shape: decoration.shape,
      ).createBoxPainter(),
      _surface = BoxDecoration(
        color: decoration.color,
        image: decoration.image,
        border: decoration.border,
        borderRadius: decoration.borderRadius,
        gradient: decoration.gradient,
        backgroundBlendMode: decoration.backgroundBlendMode,
        shape: decoration.shape,
      ).createBoxPainter(onChanged),
      super(onChanged);

  final BoxDecoration decoration;
  final BoxPainter _shadow;
  final BoxPainter _surface;

  @override
  void paint(Canvas canvas, Offset offset, ImageConfiguration configuration) {
    final List<BoxShadow> shadows = decoration.boxShadow ?? const [];
    if (shadows.isNotEmpty) {
      final Rect box = offset & configuration.size!;
      // As far as any shadow paints.
      final double reach = shadows
          .map(
            (s) => s.offset.distance + s.spreadRadius.abs() + s.blurSigma * 3,
          )
          .reduce(math.max);
      final Path outside = Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(box.inflate(reach))
        ..addPath(
          decoration.getClipPath(
            box,
            configuration.textDirection ?? TextDirection.ltr,
          ),
          Offset.zero,
        );

      canvas.save();
      canvas.clipPath(outside);
      _shadow.paint(canvas, offset, configuration);
      canvas.restore();
    }

    _surface.paint(canvas, offset, configuration);
  }

  @override
  void dispose() {
    _shadow.dispose();
    _surface.dispose();
    super.dispose();
  }
}

class _WindBackdropFilter extends StatelessWidget {
  const _WindBackdropFilter({
    required this.blur,
    required this.saturate,
    required this.borderRadius,
    required this.child,
  });

  /// The Gaussian standard deviation, 0 for no blur.
  final double blur;

  /// The CSS `saturate()` factor, 1 for the colours as they are.
  final double saturate;

  final BorderRadiusGeometry borderRadius;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final ui.ImageFilter? filter =
        (MediaQuery.maybeHighContrastOf(context) ?? false) ? null : _filter();

    return Stack(
      // Passes the constraints through, so the box lays out as without it.
      fit: StackFit.passthrough,
      // Top left needs no `Directionality`, and only one child is unpositioned.
      alignment: Alignment.topLeft,
      children: [
        Positioned.fill(
          child: filter == null
              ? const SizedBox.shrink()
              : ClipRRect(
                  borderRadius: borderRadius,
                  // As `overflow-hidden` clips: a square box stays hard-edged.
                  clipBehavior: borderRadius == BorderRadius.zero
                      ? Clip.hardEdge
                      : Clip.antiAlias,
                  child: BackdropFilter(
                    filter: filter,
                    child: const SizedBox.expand(),
                  ),
                ),
        ),
        child,
      ],
    );
  }

  /// Blur first, then saturation, the order CSS applies them in.
  ui.ImageFilter? _filter() {
    final ui.ImageFilter? blurred = blur > 0
        ? ui.ImageFilter.blur(
            sigmaX: blur,
            sigmaY: blur,
            // What the engine picks for a lone backdrop blur; named, so the
            // edge of the screen is sampled alike under a saturation.
            tileMode: TileMode.mirror,
          )
        : null;
    if (saturate == 1) return blurred;

    final ui.ColorFilter saturated = ui.ColorFilter.matrix(_matrix(saturate));
    if (blurred == null) return saturated;

    return ui.ImageFilter.compose(outer: saturated, inner: blurred);
  }

  /// The matrix of the CSS `saturate()` filter.
  static List<double> _matrix(double amount) => <double>[
    ...[0.213 + 0.787 * amount, 0.715 - 0.715 * amount],
    ...[0.072 - 0.072 * amount, 0, 0],
    ...[0.213 - 0.213 * amount, 0.715 + 0.285 * amount],
    ...[0.072 - 0.072 * amount, 0, 0],
    ...[0.213 - 0.213 * amount, 0.715 - 0.715 * amount],
    ...[0.072 + 0.928 * amount, 0, 0],
    ...[0, 0, 0, 1, 0],
  ];
}

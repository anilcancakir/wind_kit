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
/// painted outside it, over the filtered backdrop.
///
/// The wrapper stays in the tree while a prefix is off and under high contrast,
/// when no filter is built, so neither change remounts the child.
Widget wrapWithBackdropFilter({
  required Widget child,
  required WindStyle styles,
  BorderRadiusGeometry? borderRadius,
}) {
  if (styles.backdropBlur == null && styles.backdropSaturate == null) {
    return child;
  }

  WindPerfCounters.recordWrapperEmission('WindBackdropFilter');

  return _WindBackdropFilter(
    blur: styles.backdropBlur ?? 0,
    saturate: styles.backdropSaturate ?? 1,
    borderRadius:
        borderRadius ?? styles.decoration?.borderRadius ?? BorderRadius.zero,
    child: child,
  );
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
        ? ui.ImageFilter.blur(sigmaX: blur, sigmaY: blur)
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

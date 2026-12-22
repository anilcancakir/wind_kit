import 'package:flutter/widgets.dart';

/// Measures [trigger] against the [Overlay] that lays out its menu: the
/// trigger's top left from the overlay's, its size and the overlay's size, all
/// in the trigger's own units, which are also the units a
/// [CompositedTransformFollower] is laid out and offset in.
///
/// Window coordinates and `MediaQuery.sizeOf` agree with those units only when
/// nothing scales the app and the overlay starts at the window's origin and
/// ends at its far edges (#412).
({Offset position, Size size, Size bounds}) measureInOverlay(
  BuildContext context,
  RenderBox trigger,
) {
  final RenderBox overlay =
      Overlay.of(context).context.findRenderObject()! as RenderBox;
  final Matrix4 transform = trigger.getTransformTo(overlay);

  // The length of an axis column is the scale on that axis. It is exactly 1
  // under translation alone, so an unscaled app gets no rounding error that
  // could nudge a menu sitting flush with an edge.
  final double scaleX = transform.getColumn(0).length;
  final double scaleY = transform.getColumn(1).length;
  final Offset origin = MatrixUtils.transformPoint(transform, Offset.zero);

  return (
    position: Offset(origin.dx / scaleX, origin.dy / scaleY),
    size: trigger.size,
    bounds: Size(overlay.size.width / scaleX, overlay.size.height / scaleY),
  );
}

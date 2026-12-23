import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// A trigger's top left and size and the size of the [Overlay] around it, all
/// in the trigger's own units.
typedef WindOverlaySpace = ({Offset position, Size size, Size bounds});

/// What the place of a trigger decides about its menu: the offset of the
/// [CompositedTransformFollower], with the correction that keeps the menu
/// inside the overlay, and the height it may take.
typedef WindMenuPlacement = ({Offset offset, double maxHeight});

/// Measures [trigger] against the [Overlay] that lays out its menu: the
/// trigger's top left from the overlay's, its size and the overlay's size, all
/// in the trigger's own units, which are also the units a
/// [CompositedTransformFollower] is laid out and offset in.
///
/// Window coordinates and `MediaQuery.sizeOf` agree with those units only when
/// nothing scales the app and the overlay starts at the window's origin and
/// ends at its far edges (#412).
///
/// While the route of [context] is in a transition, or under another page, the
/// place is the one the trigger has with the route at rest. The menu moves with
/// the page, so a correction for a place halfway through a slide would pull it
/// off its trigger and stay there after the slide (#416).
WindOverlaySpace measureInOverlay(BuildContext context, RenderBox trigger) {
  final RenderBox overlay =
      Overlay.of(context).context.findRenderObject()! as RenderBox;
  Matrix4 transform = trigger.getTransformTo(overlay);

  final RenderBox? page = _movingPage(context, overlay);
  if (page != null) {
    final Matrix4 fromPage = page.getTransformTo(overlay);
    // A page scaled to nothing has no inverse, and no menu to see on it.
    if (fromPage.invert() != 0) transform = fromPage..multiply(transform);
  }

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

/// The page of [context]'s route while a transition holds it away from its
/// place in [overlay], or null when it is at rest.
///
/// Null as well for a page that does not fill the overlay, whose place at rest
/// is unknown, and for an overlay inside the page, which moves with it.
RenderBox? _movingPage(BuildContext context, RenderBox overlay) {
  final ModalRoute<Object?>? route = ModalRoute.of(context);
  if (route == null) return null;

  final bool atRest =
      (route.animation?.value ?? 1) == 1 &&
      (route.secondaryAnimation?.value ?? 0) == 0;
  if (atRest) return null;

  final RenderObject? page = route.subtreeContext?.findRenderObject();
  if (page is! RenderBox || !page.hasSize) return null;

  return page.depth > overlay.depth && page.size == overlay.size ? page : null;
}

/// Watches an open menu for a trigger that moved without rebuilding it.
///
/// The link between the two moves the menu along, but the correction that keeps
/// it inside the overlay is worked out in the menu's build, and a scroll, a
/// slide or an outer menu that settles after a resize moves the trigger without
/// one. The check runs at the end of the frames that are drawn anyway and asks
/// for none itself, so an open menu at rest costs nothing (#416).
///
/// It watches for a trigger that is no longer painted too: the menu is hidden
/// with it, and its build leaves the semantics tree by [isTriggerPainted].
class WindMenuPlacementWatch {
  /// Creates a watch over the menu that follows [link], which calls [onChanged]
  /// when what the menu was built with no longer holds.
  WindMenuPlacementWatch({required this.link, required this.onChanged});

  /// The link between the trigger and its menu.
  final LayerLink link;

  /// Rebuilds the menu, which then calls [follow] with its new placement.
  final VoidCallback onChanged;

  /// How far apart two placements are before the menu is rebuilt, in logical
  /// pixels: above the noise of a transform, below what an eye can see.
  static const double _tolerance = 0.01;

  BuildContext? _menu;
  WindMenuPlacement? _placement;
  WindMenuPlacement? Function()? _measure;
  bool _wasTriggerPainted = false;
  bool _isScheduled = false;

  /// Whether the last drawn frame painted the trigger.
  bool get isTriggerPainted => link.leader != null;

  /// Watches the menu built in [menu] at [placement]. [measure] works it out
  /// again, or returns null when there is nothing to compare with.
  void follow(
    BuildContext menu,
    WindMenuPlacement placement,
    WindMenuPlacement? Function() measure,
  ) {
    _menu = menu;
    _placement = placement;
    _measure = measure;
    _wasTriggerPainted = isTriggerPainted;
    _schedule();
  }

  void _schedule() {
    if (_isScheduled) return;
    _isScheduled = true;
    SchedulerBinding.instance.addPostFrameCallback(
      (_) => _check(),
      debugLabel: 'WindMenuPlacementWatch',
    );
  }

  void _check() {
    _isScheduled = false;
    final BuildContext? menu = _menu;
    if (menu == null || !menu.mounted) {
      _menu = null;
      _placement = null;
      _measure = null;

      return;
    }

    _schedule();

    // A page that covers the menu's stops its tickers and its painting, so the
    // place of a menu inside another one is out of date until it is back.
    if (!TickerMode.getValuesNotifier(menu).value.enabled) return;

    final WindMenuPlacement? now = _measure!();
    if (isTriggerPainted != _wasTriggerPainted ||
        (now != null && !_isSame(now, _placement!))) {
      onChanged();
    }
  }

  // A menu without a height cap has an infinite one, and the difference of two
  // of those is NaN.
  static bool _isSame(WindMenuPlacement a, WindMenuPlacement b) =>
      (a.offset - b.offset).distance <= _tolerance &&
      (a.maxHeight == b.maxHeight ||
          (a.maxHeight - b.maxHeight).abs() <= _tolerance);
}

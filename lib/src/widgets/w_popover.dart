import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../parser/wind_parser.dart';
import '../state/wind_anchor_state.dart';
import '../state/wind_anchor_state_provider.dart';
import '../utils/wind_logger.dart';
import '../utils/wind_overlay_space.dart';
import '../utils/wind_perf_counters.dart';
import 'w_div.dart';
import 'wind_percent_padding.dart';

/// **Popover Alignment Options**
///
/// Determines where the popover content is positioned relative to the trigger.
enum PopoverAlignment {
  /// Below trigger, aligned to left edge
  bottomLeft,

  /// Below trigger, aligned to right edge
  bottomRight,

  /// Below trigger, centered
  bottomCenter,

  /// Above trigger, aligned to left edge
  topLeft,

  /// Above trigger, aligned to right edge
  topRight,

  /// Above trigger, centered
  topCenter,
}

/// Builder for the trigger widget.
///
/// - [isOpen]: Whether the popover is currently open
/// - [isHovering]: Whether the mouse is hovering over the trigger
typedef PopoverTriggerBuilder = Widget Function(
  BuildContext context,
  bool isOpen,
  bool isHovering,
);

/// Builder for the popover content.
///
/// - [close]: Callback to programmatically close the popover
typedef PopoverContentBuilder = Widget Function(
  BuildContext context,
  VoidCallback close,
);

/// Computes effective alignment by flipping when overflow would occur.
///
/// Returns [requested] alignment if it fits, or a flipped variant if
/// overflow detected.
PopoverAlignment computeEffectiveAlignment({
  required PopoverAlignment requested,
  required Offset triggerPosition,
  required Size triggerSize,
  required Size popoverSize,
  required Size screenSize,
  required Offset offset,
}) {
  return _WPopoverState.computeEffectiveAlignment(
    requested: requested,
    triggerPosition: triggerPosition,
    triggerSize: triggerSize,
    popoverSize: popoverSize,
    screenSize: screenSize,
    offset: offset,
  );
}

/// Computes a horizontal correction (dx) that pulls the overlay back inside the
/// viewport when the resolved [alignment] would still place part of it off-screen
/// after [computeEffectiveAlignment] has already swapped the anchored side.
///
/// Returns 0 when the popover is already fully within the viewport.
double computeHorizontalClamp({
  required PopoverAlignment alignment,
  required Offset triggerPosition,
  required Size triggerSize,
  required double popoverWidth,
  required Size screenSize,
  required Offset offset,
  double margin = 8,
}) {
  return _WPopoverState.computeHorizontalClamp(
    alignment: alignment,
    triggerPosition: triggerPosition,
    triggerSize: triggerSize,
    popoverWidth: popoverWidth,
    screenSize: screenSize,
    offset: offset,
    margin: margin,
  );
}

/// The height left for the overlay on the side [alignment] opens toward: below
/// the trigger for a bottom alignment, above it for a top one, less [margin]
/// from the viewport edge. Never negative.
///
/// [computeEffectiveAlignment] picks the side with more room but cannot make a
/// popover taller than both sides fit, so the overlay is capped at this height
/// and its content scrolls rather than running off the window.
double computeAvailableHeight({
  required PopoverAlignment alignment,
  required Offset triggerPosition,
  required Size triggerSize,
  required Size screenSize,
  required Offset offset,
  double margin = 8,
}) {
  final bool isTop =
      alignment == PopoverAlignment.topLeft ||
      alignment == PopoverAlignment.topCenter ||
      alignment == PopoverAlignment.topRight;
  final double available = isTop
      ? triggerPosition.dy - offset.dy - margin
      : screenSize.height -
            triggerPosition.dy -
            triggerSize.height -
            offset.dy -
            margin;

  return available < 0 ? 0 : available;
}

/// Controller for programmatic popover control
class PopoverController extends ChangeNotifier {
  bool _isOpen = false;

  bool get isOpen => _isOpen;

  void show() {
    if (!_isOpen) {
      _isOpen = true;
      notifyListeners();
    }
  }

  void hide() {
    if (_isOpen) {
      _isOpen = false;
      notifyListeners();
    }
  }

  void toggle() {
    _isOpen = !_isOpen;
    notifyListeners();
  }
}

/// **WPopover - Flexible Popover Component**
///
/// A utility-first popover component for creating dropdown menus,
/// notification panels, user menus, tooltips, and similar overlay patterns.
///
/// Uses Wind UI `className` for styling - supports all Wind utility classes.
/// If no width specified in `className`, uses trigger width as minimum.
///
/// ### Example Usage:
///
/// ```dart
/// WPopover(
///   alignment: PopoverAlignment.bottomRight,
///   className: 'w-80 bg-white dark:bg-gray-800 rounded-xl shadow-xl',
///   triggerBuilder: (context, isOpen, isHovering) => WButton(
///     onTap: null, // Popover handles tap
///     child: Text('Open Menu'),
///   ),
///   contentBuilder: (context, close) => Column(
///     children: [
///       ListTile(title: Text('Option 1'), onTap: close),
///       ListTile(title: Text('Option 2'), onTap: close),
///     ],
///   ),
/// )
/// ```
class WPopover extends StatefulWidget {
  /// Builder for the trigger widget that opens/closes the popover.
  ///
  /// Receives:
  /// - [isOpen]: Current open state
  /// - [isHovering]: Mouse hover state (for styling)
  ///
  /// The trigger also sits under a `WindAnchorStateProvider`, so `hover:`,
  /// `focus:` and `disabled:` classes on a plain `WDiv` trigger follow the
  /// popover. The trigger is a Tab stop; give it a `focus:` class or keyboard
  /// focus on it is invisible.
  final PopoverTriggerBuilder triggerBuilder;

  /// Builder for the popover content.
  ///
  /// Receives a [close] callback to programmatically close the popover.
  final PopoverContentBuilder contentBuilder;

  /// Optional controller for programmatic control.
  final PopoverController? controller;

  /// Whether tapping the trigger toggles the popover.
  ///
  /// Default: `true`. Set to `false` for manual control (e.g. text inputs). The
  /// popover is then no Tab or arrow-key stop of its own: the trigger's control
  /// is.
  ///
  /// When `true` and the trigger is an interactive widget that owns its own
  /// `onTap` (a `WButton` or `WAnchor`), the trigger's callback and the popover
  /// toggle both fire on the same tap. Use a non-interactive trigger (a plain
  /// `WDiv`) or a null/empty `onTap` for a pure popover trigger.
  final bool enableTriggerOnTap;

  /// Accessible name of the trigger, for a trigger with no visible text such
  /// as an icon-only bell or avatar.
  ///
  /// Names the trigger's button node when [enableTriggerOnTap] is `true`. With
  /// `false` the popover adds no node of its own, so the caller labels its own
  /// trigger and this value is ignored.
  final String? semanticLabel;

  /// Where to position the popover relative to the trigger.
  ///
  /// Default: [PopoverAlignment.bottomLeft]
  final PopoverAlignment alignment;

  /// Wind utility classes for popover container styling.
  ///
  /// Supports:
  /// - **Sizing:** `w-80`, `w-64`, `max-w-sm`
  /// - **Background:** `bg-white`, `dark:bg-gray-800`
  /// - **Border:** `border`, `rounded-xl`
  /// - **Shadow:** `shadow-xl`
  /// - **Padding:** `p-2`, `p-4`
  ///
  /// If no width specified, uses trigger width as minimum.
  final String? className;

  /// Gap between trigger and popover.
  ///
  /// Default: `Offset(0, 4)` (4px gap below trigger)
  final Offset offset;

  /// Maximum height for the popover content.
  ///
  /// Caps the overlay height. Content taller than this does not scroll on its
  /// own: give the popover [className] `overflow-y-auto` for that.
  /// Default: `400`
  final double maxHeight;

  /// Fixed width for the popover overlay.
  ///
  /// When set, the overlay is pinned to exactly this width (like [WSelect]'s
  /// `menuWidth`). Takes precedence over a `w-*` token in [className]. When
  /// null, the overlay sizes between the trigger width (its minimum) and
  /// [maxWidth].
  final double? width;

  /// Upper bound for the popover overlay width.
  ///
  /// Without this, the overlay could stretch to the full screen width and
  /// overflow a narrow content column. Falls back to a `max-w-*` token in
  /// [className], then to the width of the [Overlay] (the `MediaQuery` width
  /// with [autoFlip] off) so the overlay never overflows the viewport. Ignored
  /// when [width] (or a `w-*` token) pins a fixed width.
  final double? maxWidth;

  /// Whether the popover is disabled.
  ///
  /// When true, the trigger will not respond to taps.
  final bool disabled;

  /// Whether tapping inside the content closes the popover.
  ///
  /// Default: `false`
  /// Set to `true` for simple menus where any tap should close.
  final bool closeOnContentTap;

  /// Whether a tap outside the panel closes the popover.
  ///
  /// Default: `true`. With `false` the panel stays open on an outside tap and
  /// still closes through the [controller], the trigger, Escape and the
  /// `close` callback of [contentBuilder].
  final bool closeOnOutsideTap;

  /// Whether the outside tap that closes the popover is kept from the widget
  /// below it.
  ///
  /// Default: `false`, so the tap that closes the panel also reaches whatever
  /// it lands on (a bottom navigation item, a list row). With `true` the
  /// pointer is claimed in the gesture arena, so no `GestureDetector` below
  /// sees it, a drag that starts there included; a raw `Listener` still gets
  /// the pointer down, and a screen reader's activation is not stopped
  /// (`TapRegion` cannot consume a semantics action). A tap on a dialog or
  /// page above the popover's route is not an outside tap. No effect while
  /// [closeOnOutsideTap] is `false`.
  final bool consumeOutsideTap;

  /// Callback when popover opens
  final VoidCallback? onOpen;

  /// Callback when popover closes
  final VoidCallback? onClose;

  /// Whether to automatically flip alignment when overflow would occur.
  ///
  /// When true, WPopover estimates the side from [maxHeight] before opening the
  /// overlay and settles it on the measured panel height before the first
  /// paint, so the popover never appears off-screen or on the wrong side.
  ///
  /// Default: `true`
  final bool autoFlip;

  /// Creates a new [WPopover] instance.
  const WPopover({
    super.key,
    required this.triggerBuilder,
    required this.contentBuilder,
    this.controller,
    this.enableTriggerOnTap = true,
    this.semanticLabel,
    this.alignment = PopoverAlignment.bottomLeft,
    this.className,
    this.offset = const Offset(0, 4),
    this.maxHeight = 400,
    this.width,
    this.maxWidth,
    this.disabled = false,
    this.closeOnContentTap = false,
    this.closeOnOutsideTap = true,
    this.consumeOutsideTap = false,
    this.onOpen,
    this.onClose,
    this.autoFlip = true,
  });

  @override
  State<WPopover> createState() => _WPopoverState();
}

class _WPopoverState extends State<WPopover> {
  final LayerLink _layerLink = LayerLink();
  final OverlayPortalController _overlayController = OverlayPortalController();

  /// Focus node for the trigger. Deliberately NOT wired to a focus-loss
  /// auto-close: on web the trigger transiently loses focus ~150ms after the
  /// opening click, so a focus-loss close dismissed the popover on the same
  /// gesture that opened it (and unmounted the overlay before a menu item's tap
  /// could resolve). Dismissal is driven solely by an outside tap
  /// ([_handleTapOutside]) and programmatic [close], mirroring the same fix
  /// already applied to `WSelect`.
  final FocusNode _focusNode = FocusNode();
  final GlobalKey _triggerKey = GlobalKey();

  /// Whether [_focusNode] holds focus, published to the trigger so its
  /// `focus:` classes light. Tracked rather than read in build, because a
  /// focus change does not rebuild this widget on its own.
  bool _hasFocus = false;

  /// Whether [_focusNode] is itself the focus rather than an ancestor of it.
  bool _hasPrimaryFocus = false;

  /// Whether the trigger's focus came from a pointer open and no key has
  /// reached the popover since.
  ///
  /// A pointer open moves focus to the trigger so Escape reaches the popover,
  /// but a ring there would answer a click, so the `focus:` state goes down
  /// only once a key shows keyboard use. Lowered by the next key down and
  /// whenever focus leaves the popover, the way `WSelect` holds its ring.
  bool _hasPointerFocus = false;

  /// Armed by a keyboard or a pointer open, spent on the first focus change
  /// after it.
  ///
  /// Escape depends on it as well: the Escape handler sits on the focus tree,
  /// so it hears the key only while focus is on the trigger or in the panel.
  ///
  /// A web build drops the trigger's focus as the panel mounts: the browser
  /// loses the focused element and the framework falls back to the page's
  /// scope, so the ring went dark and the next Tab started over from the top
  /// (measured in a host app's walk, on both widths). When the first change
  /// after a keyboard open lands on a scope rather than a control, focus is
  /// handed back to the trigger. Only once, and only then: a viewer who moves
  /// focus anywhere real, or a later drop, is left alone.
  bool _reclaimFocusOnce = false;

  /// The keyboard and remote-control half of a tap on the trigger.
  ///
  /// `WidgetsApp` binds `enter`, `numpadEnter`, `space`, `gameButtonA` and
  /// `select` (the Android TV D-pad centre) to [ActivateIntent], so answering
  /// the intent answers every one of them, exactly as `WAnchor` does. Built
  /// once: a map rebuilt every frame hands `Actions` a new [Action] each time.
  late final Map<Type, Action<Intent>> _activateActions =
      <Type, Action<Intent>>{
        ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: _activate),
        ButtonActivateIntent: CallbackAction<ButtonActivateIntent>(
          onInvoke: _activate,
        ),
      };

  /// Rebuilds the open panel when its trigger moved without rebuilding it.
  late final WindMenuPlacementWatch _placementWatch = WindMenuPlacementWatch(
    link: _layerLink,
    onChanged: () => setState(() {}),
  );

  /// Unique group ID for TapRegion to link trigger and overlay
  late final Object _tapRegionGroupId = Object();

  bool _isOpen = false;
  bool _isHovering = false;

  /// Suppresses the first outside-tap dismiss after the popover opens.
  ///
  /// The opening tap is a single physical gesture: the pointer-down toggles
  /// the popover open (via [Listener]), the overlay mounts and registers its
  /// [TapRegion] mid-gesture, then the matching pointer-up is reported to that
  /// freshly mounted region as an "outside" tap and would dismiss the popover
  /// on the very frame it opened. This flag swallows exactly that one event.
  /// It is armed on [open] and disarmed one frame later, so a genuine,
  /// separate outside tap on a later frame still closes the popover.
  bool _suppressNextTapOutside = false;

  /// The side the panel opens on: estimated from [WPopover.maxHeight] before
  /// opening, settled on the measured panel height before the first paint.
  PopoverAlignment? _effectiveAlignment;

  /// Bumped by every [open], so a reveal scheduled by an earlier open (closed
  /// and re-opened before its callback ran) is ignored instead of revealing
  /// the new panel before it is measured.
  int _openGeneration = 0;

  /// Whether the open panel is in its invisible measuring frame.
  ///
  /// The flip needs the panel's real height, which exists only after layout.
  /// With [WPopover.autoFlip] on, [open] lays the panel out once unpainted,
  /// unhittable and out of the semantics tree, and [_revealMeasured] then
  /// settles the side on the measured height and shows it.
  bool _measuring = false;

  /// Keys the overlay's [ConstrainedBox], whose size is the panel's.
  final GlobalKey _panelKey = GlobalKey();

  /// The panel's width in the measuring frame of the current open; null before
  /// that frame and with [WPopover.autoFlip] off.
  double? _measuredWidth;

  /// Computes effective alignment by flipping when overflow would occur.
  ///
  /// Returns [requested] alignment if it fits, or a flipped variant if
  /// overflow detected.
  static PopoverAlignment computeEffectiveAlignment({
    required PopoverAlignment requested,
    required Offset triggerPosition,
    required Size triggerSize,
    required Size popoverSize,
    required Size screenSize,
    required Offset offset,
  }) {
    PopoverAlignment effective = requested;

    final bool isRight =
        effective == PopoverAlignment.bottomRight ||
        effective == PopoverAlignment.topRight;
    final bool isLeft =
        effective == PopoverAlignment.bottomLeft ||
        effective == PopoverAlignment.topLeft;

    if (isRight) {
      final double leftEdge =
          triggerPosition.dx +
          triggerSize.width -
          popoverSize.width +
          offset.dx;
      if (leftEdge < 0) {
        effective = effective == PopoverAlignment.bottomRight
            ? PopoverAlignment.bottomLeft
            : PopoverAlignment.topLeft;
      }
    } else if (isLeft) {
      final double rightEdge =
          triggerPosition.dx + popoverSize.width + offset.dx;
      if (rightEdge > screenSize.width) {
        effective = effective == PopoverAlignment.bottomLeft
            ? PopoverAlignment.bottomRight
            : PopoverAlignment.topRight;
      }
    }

    final bool isBottom =
        effective == PopoverAlignment.bottomLeft ||
        effective == PopoverAlignment.bottomCenter ||
        effective == PopoverAlignment.bottomRight;
    final bool isTop =
        effective == PopoverAlignment.topLeft ||
        effective == PopoverAlignment.topCenter ||
        effective == PopoverAlignment.topRight;

    // Calculate available space in both directions
    final double spaceBelow =
        screenSize.height - triggerPosition.dy - triggerSize.height - offset.dy;
    final double spaceAbove = triggerPosition.dy - offset.dy;

    if (isBottom) {
      final double bottomEdge =
          triggerPosition.dy +
          triggerSize.height +
          offset.dy +
          popoverSize.height;
      // Only flip to top if bottom overflows AND top has more space
      if (bottomEdge > screenSize.height && spaceAbove > spaceBelow) {
        effective = switch (effective) {
          PopoverAlignment.bottomLeft => PopoverAlignment.topLeft,
          PopoverAlignment.bottomCenter => PopoverAlignment.topCenter,
          PopoverAlignment.bottomRight => PopoverAlignment.topRight,
          _ => effective,
        };
      }
    } else if (isTop) {
      final double topEdge =
          triggerPosition.dy - offset.dy - popoverSize.height;
      // Only flip to bottom if top overflows AND bottom has more space
      if (topEdge < 0 && spaceBelow > spaceAbove) {
        effective = switch (effective) {
          PopoverAlignment.topLeft => PopoverAlignment.bottomLeft,
          PopoverAlignment.topCenter => PopoverAlignment.bottomCenter,
          PopoverAlignment.topRight => PopoverAlignment.bottomRight,
          _ => effective,
        };
      }
    }

    return effective;
  }

  /// Computes a horizontal correction (dx) that pulls the overlay back inside
  /// the viewport when the resolved [alignment] would still place part of it
  /// off-screen.
  ///
  /// [computeEffectiveAlignment] only swaps the anchored side (left <-> right),
  /// so a popover wider than the space on BOTH sides (a wide panel next to a
  /// near-centered trigger on a narrow screen) still spills off-screen after the
  /// flip. This returns the dx to fold into the follower offset so the panel
  /// stays within [screenSize] width minus [margin] on each edge. When the
  /// popover is wider than the available viewport it is pinned to the left
  /// margin (its start stays visible) rather than centered off both edges.
  static double computeHorizontalClamp({
    required PopoverAlignment alignment,
    required Offset triggerPosition,
    required Size triggerSize,
    required double popoverWidth,
    required Size screenSize,
    required Offset offset,
    double margin = 8,
  }) {
    final bool isRight =
        alignment == PopoverAlignment.bottomRight ||
        alignment == PopoverAlignment.topRight;
    final bool isCenter =
        alignment == PopoverAlignment.bottomCenter ||
        alignment == PopoverAlignment.topCenter;

    final double followerLeft = isRight
        ? triggerPosition.dx + triggerSize.width - popoverWidth + offset.dx
        : isCenter
        ? triggerPosition.dx +
              (triggerSize.width - popoverWidth) / 2 +
              offset.dx
        : triggerPosition.dx + offset.dx;
    final double followerRight = followerLeft + popoverWidth;

    // Only intervene on genuine off-screen overflow; a popover already fully
    // within [0, screenWidth] is left untouched (no forced inset that would nudge
    // an edge-anchored popover away from its trigger). When pulling an overflowing
    // popover in, seat it [margin] px from the edge for breathing room. A
    // rounding error is not overflow: a panel flush with an edge stays there
    // when its trigger is measured through a moving page.
    double correction = 0;
    if (followerRight > screenSize.width + precisionErrorTolerance) {
      correction = (screenSize.width - margin) - followerRight;
    }
    // Re-check the left edge after any right-edge pull. When the panel is too wide
    // to honor both [margin]s (popoverWidth > screenWidth - margin), seating the
    // left edge at [margin] would shove the right edge back off-screen, so cap the
    // left inset at the point that keeps the right edge flush to the viewport
    // (giving up the tighter margin rather than re-overflowing). A panel wider than
    // the viewport itself keeps its start (top-left) on-screen.
    if (followerLeft + correction < -precisionErrorTolerance) {
      final double leftSeat = margin - followerLeft;
      if (popoverWidth <= screenSize.width) {
        final double minShift = -followerLeft; // left edge flush at 0
        final double maxShift =
            screenSize.width - followerRight; // right edge flush at screenWidth
        correction = leftSeat.clamp(minShift, maxShift);
      } else {
        correction = leftSeat;
      }
    }
    return correction;
  }

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_handleFocusChange);
    widget.controller?.addListener(_handleControllerChange);
  }

  @override
  void didUpdateWidget(WPopover oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.controller != oldWidget.controller) {
      oldWidget.controller?.removeListener(_handleControllerChange);
      widget.controller?.addListener(_handleControllerChange);
    }
  }

  @override
  void dispose() {
    _focusNode.removeListener(_handleFocusChange);
    _focusNode.dispose();
    widget.controller?.removeListener(_handleControllerChange);
    super.dispose();
  }

  void _handleFocusChange() {
    if (_reclaimFocusOnce && !_focusNode.hasFocus) {
      _reclaimFocusOnce = false;
      if (_isOpen && _focusFellToAScope) {
        _focusNode.requestFocus();

        return;
      }
    }

    if (!_focusNode.hasFocus) _hasPointerFocus = false;

    if (_focusNode.hasFocus == _hasFocus &&
        _focusNode.hasPrimaryFocus == _hasPrimaryFocus) {
      return;
    }
    setState(() {
      _hasFocus = _focusNode.hasFocus;
      _hasPrimaryFocus = _focusNode.hasPrimaryFocus;
    });
  }

  /// Whether nothing a viewer can act on holds focus: it fell back to a scope
  /// around the trigger, or is nowhere at all.
  ///
  /// A scope elsewhere is not a drop: a page a panel item pushed takes focus
  /// into its own route's scope, and pulling it back would hand that page's
  /// Escape to the hidden trigger below.
  bool get _focusFellToAScope {
    final FocusNode? primary = FocusManager.instance.primaryFocus;
    if (primary == null) return true;

    return primary is FocusScopeNode && _focusNode.ancestors.contains(primary);
  }

  Object? _activate(Intent intent) {
    final bool opening = !_isOpen;
    toggle();
    _reclaimFocusOnce = opening && _isOpen;

    return null;
  }

  /// Toggles from a primary pointer press and, on an open, moves focus to the
  /// trigger so Escape closes the popover whatever the trigger widget is.
  ///
  /// A plain `WDiv` trigger takes no focus of its own, so before this a
  /// pointer open left focus wherever it was and Escape went nowhere (#347).
  /// Focus already inside the trigger (a Tab stop) is left where it is, and so
  /// is a touch outside the browser: a phone keeps a text field's focus and
  /// its keyboard through a touch elsewhere (`EditableText` unfocuses on touch
  /// only on the web), and has no Escape key to pay for taking them.
  void _toggleFromPointer(PointerDownEvent event) {
    final bool opening = !_isOpen;
    toggle();
    if (!opening || !_isOpen || _focusNode.hasFocus) return;
    if (event.kind == PointerDeviceKind.touch && !kIsWeb) return;

    _hasPointerFocus = true;
    _reclaimFocusOnce = true;
    _focusNode.requestFocus();
  }

  /// Closes an open popover on Escape, from the trigger or from anything
  /// focused inside the panel, consumes the key, and hands focus back to the
  /// trigger.
  ///
  /// On the focus tree, above the portal, so the key stops here: one press
  /// closes the popover and not also the dialog or sheet around it, and a
  /// page pushed over an open popover keeps its own Escape. A
  /// [HardwareKeyboard] handler was tried and rejected, because returning true
  /// from one does not stop the key reaching the focus tree afterwards.
  ///
  /// Not a [DismissIntent] action either: the key has to travel on while the
  /// popover is closed, and `ShortcutManager` asks only the NEAREST action
  /// for an intent, so a disabled one would swallow Escape and a dialog
  /// holding a closed popover would stop closing on it.
  KeyEventResult _handleKey(FocusNode node, KeyEvent event) {
    // A key is keyboard use, so a ring a pointer open held back shows now.
    if (_hasPointerFocus && event is KeyDownEvent) {
      setState(() => _hasPointerFocus = false);
    }

    if (!_isOpen ||
        event is! KeyDownEvent ||
        event.logicalKey != LogicalKeyboardKey.escape) {
      return KeyEventResult.ignored;
    }

    close();
    _focusNode.requestFocus();

    return KeyEventResult.handled;
  }

  void _handleControllerChange() {
    if (widget.controller == null) return;
    if (widget.controller!.isOpen != _isOpen) {
      if (widget.controller!.isOpen) {
        open();
      } else {
        close();
      }
    }
  }

  /// Toggle the popover open/closed state.
  void toggle() {
    if (widget.disabled) return;
    if (_isOpen) {
      close();
    } else {
      open();
    }
  }

  void open() {
    if (_isOpen || widget.disabled) return;

    // Arm the dismiss guard so the opening gesture's own pointer-up cannot
    // immediately dismiss the popover via the freshly mounted overlay's
    // onTapOutside. Disarm one frame later so a later, separate outside tap
    // still closes the popover.
    _suppressNextTapOutside = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _suppressNextTapOutside = false;
    });

    // Estimate the side from maxHeight and the trigger's width for the measuring
    // frame; the measured size settles it one frame later, before anything is
    // painted.
    _measuredWidth = null;
    if (widget.autoFlip) {
      _calculateEffectiveAlignment();
      final int generation = ++_openGeneration;
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _revealMeasured(generation),
      );
    } else {
      _effectiveAlignment = widget.alignment;
    }

    setState(() {
      _isOpen = true;
      _measuring = widget.autoFlip;
      _overlayController.show();
      widget.onOpen?.call();
      // Sync controller if exists and not already synced
      if (widget.controller != null && !widget.controller!.isOpen) {
        widget.controller!.show();
      }
    });
  }

  /// Settles the side on the panel size laid out in the measuring frame and
  /// paints the panel there.
  void _revealMeasured(int generation) {
    if (!mounted || generation != _openGeneration || !_measuring) return;

    final RenderBox? panelBox =
        _panelKey.currentContext?.findRenderObject() as RenderBox?;
    setState(() {
      if (panelBox != null && panelBox.hasSize) {
        // A panel no wider than its trigger keeps following the live trigger.
        final RenderBox? triggerBox =
            _triggerKey.currentContext?.findRenderObject() as RenderBox?;
        final double width = panelBox.size.width;
        _measuredWidth = width > (triggerBox?.size.width ?? 0) ? width : null;
        _calculateEffectiveAlignment(popoverHeight: panelBox.size.height);
      }
      _measuring = false;
    });
  }

  /// Calculate effective alignment based on available space, for a panel
  /// [popoverHeight] tall (the [WPopover.maxHeight] estimate when unknown).
  void _calculateEffectiveAlignment({double? popoverHeight}) {
    final RenderBox? triggerBox =
        _triggerKey.currentContext?.findRenderObject() as RenderBox?;
    if (triggerBox != null && triggerBox.hasSize) {
      final space = measureInOverlay(context, triggerBox);

      // Size the overlay the way it renders, so the flip decision matches the
      // box. The upper bound is the `maxWidth` prop, a `max-w-*` token, else the
      // overlay width.
      double? fixedWidth = widget.width;
      double? classMaxWidth;
      if (widget.className != null) {
        final styles = WindParser.parse(
          wWithoutPercentLimits(context, widget.className!),
          context,
        );
        fixedWidth ??= styles.width;
        final cmw = styles.constraints?.maxWidth;
        if (cmw != null && cmw.isFinite) classMaxWidth = cmw;
      }
      final double effectiveMaxWidth =
          widget.maxWidth ?? classMaxWidth ?? space.bounds.width;
      final double popoverWidth =
          fixedWidth ??
          _unpinnedWidth(triggerBox.size.width, effectiveMaxWidth);

      _effectiveAlignment = computeEffectiveAlignment(
        requested: widget.alignment,
        triggerPosition: space.position,
        triggerSize: space.size,
        popoverSize: Size(popoverWidth, popoverHeight ?? widget.maxHeight),
        screenSize: space.bounds,
        offset: widget.offset,
      );
    } else {
      _effectiveAlignment = widget.alignment;
    }
  }

  /// The width of a panel nothing pins: the measured one, or [triggerWidth]
  /// before the measuring frame and for a panel no wider than that, never past [maxWidth] (which a resize since
  /// the measurement may have lowered).
  double _unpinnedWidth(double triggerWidth, double maxWidth) {
    final double width = _measuredWidth ?? triggerWidth;

    return width > maxWidth ? maxWidth : width;
  }

  /// Handles an outside tap reported by the overlay's [TapRegion].
  ///
  /// Swallows the first event after opening (the opening gesture's own
  /// pointer-up); any later outside tap dismisses the popover normally.
  void _handleTapOutside() {
    if (_suppressNextTapOutside) {
      // Fires only in the live engine, where the opening pointer reaches the
      // freshly mounted overlay within the same frame. flutter_test mounts the
      // overlay and runs the post-frame disarm in one pump, leaving no window
      // where the overlay is mounted and this flag is still armed, so this
      // branch is unreachable from the test binding (the disarm and close
      // paths are covered).
      _suppressNextTapOutside = false; // coverage:ignore-line
      return;
    }
    close();
  }

  /// Close the popover.
  void close() {
    if (!_isOpen) return;
    _suppressNextTapOutside = false;
    _reclaimFocusOnce = false;
    setState(() {
      _isOpen = false;
      _measuring = false;
      _overlayController.hide();
      widget.onClose?.call();
      // Sync controller if exists and not already synced
      if (widget.controller != null && widget.controller!.isOpen) {
        widget.controller!.hide();
      }
    });
  }

  Alignment _targetAnchorFor(PopoverAlignment alignment) {
    return switch (alignment) {
      PopoverAlignment.bottomLeft => Alignment.bottomLeft,
      PopoverAlignment.bottomRight => Alignment.bottomRight,
      PopoverAlignment.bottomCenter => Alignment.bottomCenter,
      PopoverAlignment.topLeft => Alignment.topLeft,
      PopoverAlignment.topRight => Alignment.topRight,
      PopoverAlignment.topCenter => Alignment.topCenter,
    };
  }

  Alignment _followerAnchorFor(PopoverAlignment alignment) {
    return switch (alignment) {
      PopoverAlignment.bottomLeft => Alignment.topLeft,
      PopoverAlignment.bottomRight => Alignment.topRight,
      PopoverAlignment.bottomCenter => Alignment.topCenter,
      PopoverAlignment.topLeft => Alignment.bottomLeft,
      PopoverAlignment.topRight => Alignment.bottomRight,
      PopoverAlignment.topCenter => Alignment.bottomCenter,
    };
  }

  Alignment _overlayAlignmentFor(PopoverAlignment alignment) {
    return switch (alignment) {
      PopoverAlignment.bottomLeft => Alignment.topLeft,
      PopoverAlignment.bottomRight => Alignment.topRight,
      PopoverAlignment.bottomCenter => Alignment.topCenter,
      PopoverAlignment.topLeft => Alignment.bottomLeft,
      PopoverAlignment.topRight => Alignment.bottomRight,
      PopoverAlignment.topCenter => Alignment.bottomCenter,
    };
  }

  @override
  Widget build(BuildContext context) {
    WindPerfCounters.recordWidgetBuild('WPopover');

    // The trigger's interaction state goes down the way `WAnchor` sends its
    // own, so a `focus:` class on the trigger lights while the popover holds
    // focus. Before this the node took focus and nothing could show it. A
    // trigger div with a `focus:` class also stops being a second Tab stop:
    // its own styling wrapper now inherits this focus instead of competing
    // for one, so the control costs one press of the key or the remote.
    Widget trigger = Focus(
      focusNode: _focusNode,
      canRequestFocus: !widget.disabled,
      // Without the tap this node answers no key, so the keyboard and the
      // remote pass it by and stop at the trigger's own control. It still
      // takes the focus a close hands back.
      skipTraversal: !widget.enableTriggerOnTap,
      child: TapRegion(
        groupId: _tapRegionGroupId,
        child: KeyedSubtree(
          key: _triggerKey,
          child: WindAnchorStateProvider(
            state: WindAnchorState(
              isHovering: _isHovering,
              isFocused: _hasFocus && !_hasPointerFocus,
              hasPrimaryFocus: _hasPrimaryFocus && !_hasPointerFocus,
              isDisabled: widget.disabled,
            ),
            child: _buildTrigger(context),
          ),
        ),
      ),
    );

    // Only where a tap would toggle. A `CallbackAction` is always enabled, so
    // installing it on a disabled or manually controlled popover would answer
    // the activation key for a row around it and do nothing.
    if (widget.enableTriggerOnTap && !widget.disabled) {
      trigger = Actions(actions: _activateActions, child: trigger);
    }

    // One traversal group for the trigger and the panel, so Tab goes from the
    // trigger straight into the open panel and out of it again. The overlay
    // child is placed in the overlay but is this widget's descendant in the
    // element tree, so the group covers it. Without the group, reading order
    // ranked every control on the page by position: anything beside the
    // trigger came before the panel below it, and in a host app's phone shell
    // Tab never reached the panel at all.
    //
    // Widget order inside the group, not reading order: a panel flipped above
    // its trigger (a bell at the foot of a rail) would otherwise rank before
    // the trigger, and Tab from the trigger would leave the group. The
    // trigger's node joins the tree first and the panel's when it opens, so
    // widget order is trigger, then the panel top to bottom as it was built.
    return FocusTraversalGroup(
      policy: WidgetOrderTraversalPolicy(),
      // Above the portal, so Escape reaches it from inside the panel too.
      child: Focus(
        canRequestFocus: false,
        skipTraversal: true,
        onKeyEvent: _handleKey,
        child: OverlayPortal(
          controller: _overlayController,
          // Built during layout: in the build phase the overlay still has the
          // size from before a resize or rotation, and one mounted in the same
          // frame has none.
          overlayChildBuilder: (_) => LayoutBuilder(
            builder: (BuildContext context, BoxConstraints _) =>
                _buildOverlay(context),
          ),
          child: CompositedTransformTarget(link: _layerLink, child: trigger),
        ),
      ),
    );
  }

  Widget _buildTrigger(BuildContext context) {
    final trigger = MouseRegion(
      onEnter: (_) {
        // Defer setState to avoid conflicts with mouse tracker updates
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && !_isHovering) {
            setState(() => _isHovering = true);
          }
        });
      },
      onExit: (_) {
        // Defer setState to avoid conflicts with mouse tracker updates
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _isHovering) {
            setState(() => _isHovering = false);
          }
        });
      },
      cursor: widget.disabled
          ? SystemMouseCursors.forbidden
          : SystemMouseCursors.click,
      child: widget.triggerBuilder(context, _isOpen, _isHovering),
    );

    if (widget.enableTriggerOnTap) {
      // Toggle through a Listener (pointer events) rather than a
      // GestureDetector (tap arena). An interactive trigger such as
      // WButton/WAnchor owns its own GestureDetector and wins the tap arena,
      // so an outer onTap would never fire and the popover would never open.
      // Pointer events bypass the arena entirely, so opening works regardless
      // of the trigger's interactivity. Filter to the primary button so a
      // secondary (right) click does not toggle. `toggle` already guards
      // `disabled`.
      //
      // A Listener is pointer-only and invisible to assistive technologies, so
      // wrap it in Semantics with a tap action: screen readers and keyboard
      // activation reach `toggle` through the semantic action while pointer
      // input reaches it through the Listener.
      //
      // MergeSemantics makes this the ONE node for the trigger: a callback-less
      // WButton trigger (the documented `onTap: null` pattern) publishes its
      // own disabled button node, which would otherwise sit nameless-inside-
      // named as a second button.
      return MergeSemantics(
        child: Semantics(
          button: true,
          enabled: !widget.disabled,
          label: widget.semanticLabel,
          expanded: _isOpen,
          onTap: widget.disabled ? null : toggle,
          child: Listener(
            onPointerDown: (event) {
              if (event.buttons == kPrimaryButton) _toggleFromPointer(event);
            },
            child: trigger,
          ),
        ),
      );
    }

    return trigger;
  }

  /// The trigger's place in the overlay, or null when it has none: before it is
  /// laid out, scaled to nothing, or kept alive off the screen, where Flutter
  /// gives it an all-zero transform.
  WindOverlaySpace? _measureTrigger(BuildContext context) {
    final RenderBox? trigger =
        _triggerKey.currentContext?.findRenderObject() as RenderBox?;

    if (trigger == null || !trigger.hasSize) return null;

    final WindOverlaySpace space = measureInOverlay(context, trigger);

    return space.position.isFinite && space.bounds.isFinite ? space : null;
  }

  Widget _buildOverlay(BuildContext context) {
    // Get trigger width for fallback - safely check if hasSize
    final RenderBox? triggerBox =
        _triggerKey.currentContext?.findRenderObject() as RenderBox?;
    final double triggerWidth = (triggerBox != null && triggerBox.hasSize)
        ? triggerBox.size.width
        : 200;

    // Default className if none provided. The popover resolves no percentage
    // limit, so one never takes a limit from a pixel class, on the panel too.
    final String effectiveClassName = widget.className != null
        ? wWithoutPercentLimits(context, widget.className!)
        : '''
        bg-white dark:bg-gray-800
        border border-gray-200 dark:border-gray-700
        rounded-xl shadow-xl
      ''';

    // Parse styles for width detection
    final styles = WindParser.parse(effectiveClassName, context);

    // Logger integration
    final WindLogger? logger = styles.debug
        ? WindLogger(debug: true, widgetName: "WPopover (Overlay)")
        : null;

    if (styles.debug) {
      logger?.logStep("ClassName", "'$effectiveClassName'");
      logger?.setCoreWidget("OverlayPortal -> WDiv -> Content");
      logger?.printFinalCode();
    }

    // Width resolution (parity with WSelect, which always pins a width):
    // an explicit `width` prop or a `w-*` token fixes the overlay width;
    // otherwise the overlay sizes between the trigger width and an upper bound
    // (`maxWidth` prop, a `max-w-*` token, or the overlay width) so a menu can
    // never stretch off-screen the way an unbounded overlay does.
    // Sanitize incoming widths: only a finite, positive value is a usable
    // constraint. A negative / NaN / infinite `width` or `maxWidth` would assert
    // (or produce an invalid box) when fed to BoxConstraints, so drop it.
    final double? rawFixedWidth = widget.width ?? styles.width;
    final double? fixedWidth =
        (rawFixedWidth != null && rawFixedWidth.isFinite && rawFixedWidth > 0)
        ? rawFixedWidth
        : null;
    // Null without autoFlip, which positions by nothing and keeps the
    // `MediaQuery` width as its cap.
    final WindOverlaySpace? space = widget.autoFlip
        ? _measureTrigger(context)
        : null;
    final double overlayWidth =
        space?.bounds.width ?? MediaQuery.sizeOf(context).width;
    // A `max-w-*` token surfaces as a finite constraints.maxWidth; an absent one
    // is either null or infinity, both of which fall back to the overlay width.
    final double? classMaxWidth =
        (styles.constraints?.maxWidth.isFinite ?? false)
        ? styles.constraints!.maxWidth
        : null;
    final double? propMaxWidth =
        (widget.maxWidth != null &&
            widget.maxWidth!.isFinite &&
            widget.maxWidth! > 0)
        ? widget.maxWidth
        : null;
    final double effectiveMaxWidth =
        propMaxWidth ?? classMaxWidth ?? overlayWidth;

    // `open` sets the side before it shows the overlay.
    final PopoverAlignment effectiveAlignment =
        _effectiveAlignment ?? widget.alignment;

    // For top alignments, invert the Y offset
    final bool isTopAlignment =
        effectiveAlignment == PopoverAlignment.topLeft ||
        effectiveAlignment == PopoverAlignment.topCenter ||
        effectiveAlignment == PopoverAlignment.topRight;
    final Offset baseOffset = isTopAlignment
        ? Offset(widget.offset.dx, -widget.offset.dy)
        : widget.offset;

    final bool isMeasuring = _measuring;
    WindMenuPlacement placeIn(WindOverlaySpace space) {
      // Horizontal viewport clamp: autoFlip only swaps the anchored side, so a
      // panel wider than the space on both sides still spills off-screen after
      // the flip (a wide popover next to a near-centered trigger on a narrow
      // phone). Pull it back inside the viewport by the width the overlay
      // renders. Gated on autoFlip: that flag already promises "keep me on
      // screen". The overlay lays the panel out no wider than itself, also
      // after a window narrowed under an open one.
      final double dxCorrection = computeHorizontalClamp(
        alignment: effectiveAlignment,
        triggerPosition: space.position,
        triggerSize: space.size,
        popoverWidth: math.min(
          fixedWidth ?? _unpinnedWidth(triggerWidth, effectiveMaxWidth),
          space.bounds.width,
        ),
        screenSize: space.bounds,
        offset: baseOffset,
      );

      // Vertical viewport clamp: the flip picks the roomier side, but a popover
      // taller than both sides still ran off the window (a 480px menu under a
      // control band at y=256 of a 600px desktop window). Cap the overlay at
      // the room on its side so the content scrolls. Gated on autoFlip, like
      // the horizontal clamp. The measuring frame skips the cap, so the
      // measured height is the panel's own up to maxHeight, not the room on a
      // guessed side.
      final double available = computeAvailableHeight(
        alignment: effectiveAlignment,
        triggerPosition: space.position,
        triggerSize: space.size,
        screenSize: space.bounds,
        offset: widget.offset,
      );

      return (
        offset: baseOffset + Offset(dxCorrection, 0),
        maxHeight: isMeasuring
            ? widget.maxHeight
            : math.min(widget.maxHeight, available),
      );
    }

    final WindMenuPlacement placement = space == null
        ? (offset: baseOffset, maxHeight: widget.maxHeight)
        : placeIn(space);
    _placementWatch.follow(context, placement, () {
      final WindOverlaySpace? now = widget.autoFlip
          ? _measureTrigger(context)
          : null;

      return now == null ? null : placeIn(now);
    });
    final double effectiveMaxHeight = placement.maxHeight;

    return CompositedTransformFollower(
      link: _layerLink,
      // An unpainted trigger has no place to follow, and the overlay's corner
      // is not one.
      showWhenUnlinked: false,
      targetAnchor: _targetAnchorFor(effectiveAlignment),
      followerAnchor: _followerAnchorFor(effectiveAlignment),
      offset: placement.offset,
      child: Align(
        alignment: _overlayAlignmentFor(effectiveAlignment),
        widthFactor: 1,
        heightFactor: 1,
        // The measuring frame lays the panel out without painting, hit testing
        // or announcing it. The wrappers stay in the tree when it is revealed,
        // so the content keeps its state.
        child: Opacity(
          opacity: _measuring ? 0 : 1,
          child: ExcludeSemantics(
            excluding: _measuring || !_placementWatch.isTriggerPainted,
            child: TapRegion(
              groupId: _tapRegionGroupId,
              onTapOutside: widget.closeOnOutsideTap
                  ? (_) => _handleTapOutside()
                  : null,
              // Mounted only while open, so a closed popover claims nothing.
              consumeOutsideTaps:
                  widget.closeOnOutsideTap && widget.consumeOutsideTap,
              child: IgnorePointer(
                ignoring: _measuring,
                child: _buildPanel(
                  context,
                  className: effectiveClassName,
                  constraints: fixedWidth != null
                      // Fixed width: pin the overlay exactly (WSelect parity).
                      ? BoxConstraints(
                          maxHeight: effectiveMaxHeight,
                          minWidth: fixedWidth,
                          maxWidth: fixedWidth,
                        )
                      // Flexible width: at least the trigger width (clamped so
                      // it never exceeds the bound), at most effectiveMaxWidth.
                      : BoxConstraints(
                          maxHeight: effectiveMaxHeight,
                          minWidth: triggerWidth > effectiveMaxWidth
                              ? effectiveMaxWidth
                              : triggerWidth,
                          maxWidth: effectiveMaxWidth,
                        ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPanel(
    BuildContext context, {
    required String className,
    required BoxConstraints constraints,
  }) {
    return GestureDetector(
      onTap: widget.closeOnContentTap ? close : null,
      behavior: HitTestBehavior.translucent,
      child: Material(
        elevation: 0,
        color: Colors.transparent,
        child: ConstrainedBox(
          key: _panelKey,
          constraints: constraints,
          child: WDiv(
            className: className,
            child: widget.contentBuilder(context, close),
          ),
        ),
      ),
    );
  }
}

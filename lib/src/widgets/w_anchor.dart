import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/widgets.dart';

import '../parser/wind_style.dart';
import '../state/wind_anchor_state.dart';
import '../state/wind_anchor_state_provider.dart';
import '../state/wind_control_node.dart';
import '../state/wind_tooltip_semantics.dart';
import '../utils/wind_perf_counters.dart';
import 'w_div.dart';
import 'w_text.dart';
import 'wind_flex_child.dart';

/// **The Foundational State Wrapper**
///
/// `WAnchor` acts as the "Brain" for interaction state management in Wind.
/// It detects user gestures (Hover, Focus, Press) and propagates that state
/// down to all descendant widgets via `WindAnchorStateProvider`.
///
/// Use `WAnchor` when you want to enable `hover:`, `focus:`, `active:` or
/// `disabled:` styling on a `WDiv` or any custom widget.
///
/// ### Supported Features:
/// - **Hover Detection:** Activates `hover:` class prefix
/// - **Focus Management:** Activates `focus:` class prefix; pass `focusNode`
///   to drive focus from outside (the caller owns and disposes it) and
///   `autofocus` to take focus when nothing in scope has it
/// - **Press Detection:** Activates `active:` class prefix while an anchor
///   with `onTap` or `onLongPress` is held. Where another gesture could still
///   win (a scroll, an `onLongPress` or `onDoubleTap` beside the `onTap`) it
///   starts after a wait of 100 ms, so a quicker tap may show none
/// - **Gestures:** `onTap`, `onLongPress`, `onDoubleTap`
/// - **Disabling:** `isDisabled` prop prevents all interactions
///
/// ### Example Usage:
///
/// ```dart
/// WAnchor(
///   onTap: () => print('Pressed'),
///   child: WDiv(
///     // Reacts to hover state provided by WAnchor
///     className: 'p-4 bg-white hover:bg-gray-100 transition-colors',
///     child: WText('Hover Me'),
///   ),
/// )
/// ```
@immutable
class WAnchor extends StatefulWidget {
  /// The widget that will receive the hover, focus, and gesture states.
  /// This is the interactive area of the `WAnchor`.
  final Widget child;

  /// An optional callback that is triggered when the widget is tapped.
  ///
  /// This callback is ignored if `isDisabled` is `true`.
  final VoidCallback? onTap;

  /// An optional callback that is triggered when the widget is long-pressed.
  ///
  /// This callback is ignored if `isDisabled` is `true`.
  final VoidCallback? onLongPress;

  /// An optional callback that is triggered when the widget is double-tapped.
  ///
  /// This callback is ignored if `isDisabled` is `true`.
  final VoidCallback? onDoubleTap;

  /// Determines whether the widget is interactive.
  ///
  /// When `true`:
  /// - All gestures (`onTap`, etc.) are ignored.
  /// - Hover and focus states are suppressed.
  /// - The `disabled:` prefix becomes active for descendants.
  final bool isDisabled;

  /// Custom states for dynamic styling.
  ///
  /// These states are propagated to descendants and allow for custom class prefixes.
  ///
  /// Example:
  /// - If `states` contains `'error'`, then `error:border-red-500` will activate.
  /// - If `states` contains `'active'`, then `active:bg-blue-600` stays on, as
  ///   it does while the anchor is held.
  final Set<String>? states;

  /// The cursor to use when the mouse pointer is over the widget.
  ///
  /// If not provided, it defaults to `SystemMouseCursors.basic` when the
  /// widget is disabled, `SystemMouseCursors.click` when it has gestures, and
  /// `MouseCursor.defer` when it has none, so an anchor that only styles
  /// leaves the cursor to whatever sits around it (the basic cursor when
  /// nothing does).
  final MouseCursor? mouseCursor;

  /// An explicit accessible label for the button Semantics node.
  ///
  /// When the child carries no readable `Text` for `MergeSemantics` to absorb
  /// (an icon-only anchor, for example), set this so screen readers and
  /// Playwright `getByRole('button', { name: ... })` can resolve the control.
  /// When null, the label falls back to the merged descendant text.
  ///
  /// Setting this excludes the entire descendant subtree from semantics
  /// (`excludeSemantics: true`), so the label overrides any child text rather
  /// than concatenating with it. Do not set it on an anchor that wraps its own
  /// interactive descendant (a nested field or sub-button): that descendant's
  /// Semantics node would be suppressed.
  final String? semanticLabel;

  /// Whether assistive technology reads the control as selected: a tab, a
  /// chip, the current page. Null says nothing about it.
  ///
  /// This and [toggled], [checked] and [expanded] go on the control's own node
  /// and leave the look alone: a `selected:` class still needs `'selected'` in
  /// [states]. Any of them makes a button node of an anchor with no gesture.
  final bool? selected;

  /// Whether the control reads as switched on (a favourite, mute). Not with
  /// [checked]: a control is a switch or a tick, never both.
  final bool? toggled;

  /// Whether the control reads as ticked (a checkbox, a radio). Not with
  /// [toggled].
  final bool? checked;

  /// Whether the control reads as expanded (a disclosure, a menu button).
  final bool? expanded;

  /// Whether a gestureless anchor installs a [Focus] node.
  ///
  /// `WDiv` passes `false` when its className carries no `focus:` class. A
  /// styling wrapper that cannot show focus gains nothing from a node, and the
  /// node it had was a Tab and D-pad stop that lit nothing. Hover, press and
  /// the state published to descendants are unaffected.
  ///
  /// Ignored when the anchor has a gesture: a tappable anchor is a keyboard
  /// and remote target, so it always keeps its node.
  final bool trackFocus;

  /// A node the caller owns, to request, move or read focus from outside.
  ///
  /// The anchor attaches to it and never disposes it: the caller creates it
  /// and disposes it. When null the anchor creates a node of its own and
  /// disposes that one with itself. Swapping the node on a rebuild moves the
  /// anchor's listener to the new one and never disposes the old node.
  ///
  /// While the node is attached, the anchor's [Focus] drives its
  /// `canRequestFocus`, which is false whenever the anchor is disabled, and
  /// that value stays on the node after the anchor lets go of it.
  ///
  /// Giving a node installs a `Focus` even on a gestureless anchor with
  /// `trackFocus` off, because a caller that holds a node means to focus it.
  final FocusNode? focusNode;

  /// Whether the anchor takes focus when it first builds.
  ///
  /// Applies only when nothing in the current focus scope is focused, as with
  /// [Focus.autofocus]. A disabled anchor cannot take focus, so it ignores this,
  /// and it does not ask again once enabled: the request belongs to the mount.
  final bool autofocus;

  /// Creates a `WAnchor` widget.
  ///
  /// The [child] argument is required and represents the interactive area.
  /// By default, the widget is enabled ([isDisabled] is `false`).
  const WAnchor({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.onDoubleTap,
    this.isDisabled = false,
    this.states,
    this.mouseCursor,
    this.semanticLabel,
    this.selected,
    this.toggled,
    this.checked,
    this.expanded,
    this.trackFocus = true,
    this.focusNode,
    this.autofocus = false,
  }) : assert(
         toggled == null || checked == null,
         'A control is a switch (toggled) or a tick (checked), not both.',
       );

  @override
  State<WAnchor> createState() => _WAnchorState();
}

/// The state for the [WAnchor] widget.
///
/// This class manages the internal state for `isHovering` and `isFocused`,
/// and handles the logic for updating these states based on user interaction.
class _WAnchorState extends State<WAnchor> {
  bool _isHovering = false;
  bool _isPressed = false;
  bool _isFocused = false;
  bool _hasPrimaryFocus = false;

  /// The node's effective `canRequestFocus` the last build drew its semantics
  /// from, so [_onFocusChange] can tell when it moved.
  bool _drewCanRequestFocus = true;

  /// The node this state created, which is the only one it may dispose.
  ///
  /// Non-null only while [WAnchor.focusNode] is null; a node the caller passes
  /// in never lands here.
  FocusNode? _ownedNode;

  /// The node that drives the flags: the caller's, else the owned one, created
  /// on first use.
  FocusNode get _focusNode => widget.focusNode ?? (_ownedNode ??= FocusNode());

  /// Whether [WAnchor.autofocus] still reaches the [Focus] this state builds.
  ///
  /// [Focus] files its autofocus request once per `Focus` state, but enabling
  /// the anchor inserts `Actions` above it and so mounts a new one, which
  /// asked again. Spent on the first parent rebuild, so the request belongs to
  /// the mount, as the `autofocus` contract says.
  bool _autofocusPending = true;

  /// The keyboard and remote-control half of [WAnchor.onTap].
  ///
  /// `WidgetsApp` binds `enter`, `numpadEnter`, `space`, `gameButtonA` and
  /// `select` to [ActivateIntent], and `select` is the D-pad centre key on
  /// Android TV, so answering the intent answers every one of those keys at
  /// once. Nothing here reads a [LogicalKeyboardKey]: a `WAnchor` that matched
  /// keys itself would have to be taught each new one, and would diverge from
  /// whatever the platform decides activation means.
  ///
  /// Built once and reused, which is what [ButtonStyleButton] does through
  /// `InkWell` (`material/ink_well.dart`). A map rebuilt every frame gives
  /// `Actions` a new [Action] instance each time and defeats its own caching.
  late final Map<Type, Action<Intent>> _actions = <Type, Action<Intent>>{
    ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: _activate),
    ButtonActivateIntent: CallbackAction<ButtonActivateIntent>(
      onInvoke: _activate,
    ),
  };

  /// Runs the primary action, which is [WAnchor.onTap] and only that.
  ///
  /// `onLongPress` and `onDoubleTap` get no binding. [ActivateIntent] means
  /// "the primary action" and there is no second key for a secondary one;
  /// inventing one would diverge from every button Flutter ships.
  ///
  /// No disabled check here, and its absence is deliberate: the map is not
  /// installed at all unless there is an enabled `onTap`. An early return would
  /// have looked equivalent and is not, because the action would still report
  /// itself enabled and the key would stop here instead of travelling on.
  Object? _activate(Intent intent) {
    widget.onTap!.call();

    return null;
  }

  /// Initializes the state and adds a listener to the `FocusNode` to track focus changes.
  ///
  /// The flags are read from the node rather than assumed false, because a
  /// caller's node may already hold focus and must style the first frame.
  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_onFocusChange);
    _readFocusFlags();

    // The first build reads `canRequestFocus` off a node its `Focus` has not
    // attached yet, so an ancestor's `descendantsAreFocusable: false` is not
    // in the value, and attaching tells no listener. Look again once attached.
    // Only a labelled anchor publishes that value, so only it pays the frame.
    if (widget.semanticLabel != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _onFocusChange();
      });
    }
  }

  /// Drops every interaction flag the moment the widget turns disabled, and
  /// follows a change of [WAnchor.focusNode].
  ///
  /// Focus has to be cleared here, not left to the listener. Turning disabled
  /// sets `canRequestFocus` to false, which makes `FocusNode` unfocus itself,
  /// but [_onFocusChange] returns early for a disabled widget and the flags
  /// would keep the values they held on the last enabled frame. A gestureless
  /// wrapper inherits `hasPrimaryFocus`, so a stale one is not a private
  /// detail: it draws `focus:ring-*` around a control that is disabled.
  @override
  void didUpdateWidget(covariant WAnchor oldWidget) {
    super.didUpdateWidget(oldWidget);
    _autofocusPending = false;
    if (widget.focusNode != oldWidget.focusNode) {
      _swapFocusNode(oldWidget.focusNode);
    }
    if (widget.isDisabled && !oldWidget.isDisabled) {
      _isHovering = false;
      _isFocused = false;
      _hasPrimaryFocus = false;
    }
    // A recognizer this rebuild drops reports no end of the press it began.
    if (widget.isDisabled ||
        (widget.onTap == null && oldWidget.onTap != null) ||
        (widget.onLongPress == null && oldWidget.onLongPress != null)) {
      _isPressed = false;
    }
  }

  /// Cleans up the owned `FocusNode` and the listener to prevent memory leaks.
  ///
  /// A node the caller passed in only loses the listener.
  @override
  void dispose() {
    _focusNode.removeListener(_onFocusChange);
    _ownedNode?.dispose();
    super.dispose();
  }

  /// Copies the focus flags off the effective node.
  ///
  /// No `setState`: callers run inside `initState` or `didUpdateWidget`, and a
  /// build follows. A disabled anchor reports no focus, as [_onFocusChange] does.
  void _readFocusFlags() {
    _isFocused = !widget.isDisabled && _focusNode.hasFocus;
    _hasPrimaryFocus = !widget.isDisabled && _focusNode.hasPrimaryFocus;
  }

  /// Moves the listener from the previous node to the current one.
  ///
  /// [previous] is the old widget's node, and null means the owned node was
  /// in use. That one is disposed only when a caller's node replaces it, and a
  /// new owned node is created lazily when the caller's node goes away.
  void _swapFocusNode(FocusNode? previous) {
    // 1. Detach from whichever node was driving the flags.
    (previous ?? _ownedNode)?.removeListener(_onFocusChange);

    // 2. A caller's node replaces the owned one, which has no more use.
    if (widget.focusNode != null) {
      _ownedNode?.dispose();
      _ownedNode = null;
    }

    // 3. Attach to the new node and take its flags rather than the old node's.
    _focusNode.addListener(_onFocusChange);
    _readFocusFlags();
  }

  /// Called when the focus state of the `FocusNode` changes.
  ///
  /// Updates the `_isFocused` state via `setState` if the widget is not disabled,
  /// which triggers a rebuild to propagate the new state.
  void _onFocusChange() {
    if (widget.isDisabled) return;

    // Two signals, not one. `hasFocus` is focus-WITHIN and is what draws a ring
    // around a text field's container; `hasPrimaryFocus` is this node itself
    // and is the only one a styling wrapper may inherit. Conflating them lit
    // the ring on a sibling of the field the user was typing in.
    //
    // A third one for the labelled node's semantics: whether the node can take
    // focus at all, which an ancestor's `descendantsAreFocusable` also decides.
    // Flutter notifies this node only on its own focus events, not when an
    // ancestor flips that flag, so the value refreshes on the next event, the
    // same as `Focus` publishes its own semantics.
    if (_focusNode.hasFocus != _isFocused ||
        _focusNode.hasPrimaryFocus != _hasPrimaryFocus ||
        (widget.semanticLabel != null &&
            _focusNode.canRequestFocus != _drewCanRequestFocus)) {
      setState(() {
        _isFocused = _focusNode.hasFocus;
        _hasPrimaryFocus = _focusNode.hasPrimaryFocus;
      });
    }
  }

  /// Called when the mouse pointer enters or exits the `MouseRegion`.
  ///
  /// Updates the `_isHovering` state via `setState` if the widget is not disabled,
  /// which triggers a rebuild to propagate the new state.
  void _onHover(bool isHovering) {
    if (widget.isDisabled) return;
    if (isHovering != _isHovering) {
      if (mounted) {
        setState(() {
          _isHovering = isHovering;
        });
      }
    }
  }

  void _setPressed(bool isPressed) {
    if (isPressed == _isPressed) return;

    setState(() => _isPressed = isPressed);
  }

  /// Whether any gesture callback is set, which is what makes this anchor a
  /// control rather than a styling wrapper.
  bool get _hasGestures =>
      widget.onTap != null ||
      widget.onLongPress != null ||
      widget.onDoubleTap != null;

  @override
  Widget build(BuildContext context) {
    final Widget control = _buildControl(context);

    // A `flex-*` child wraps itself in `Expanded` or `Flexible`, which has to
    // go outside everything this anchor puts around it.
    final (String?, WindStyle?, Set<String>?)? box = switch (widget.child) {
      final WDiv div => (
        div.className,
        div.style,
        {...?div.states, ...?widget.states},
      ),
      final WText text => (text.className, text.style, text.states),
      _ => null,
    };
    if (box == null) return control;
    final (String? className, WindStyle? style, Set<String>? states) = box;

    return wFlexOutside(
      context,
      owner: widget.child,
      className: className,
      style: style,
      states: () => {
        ...?states,
        if (widget.isDisabled ||
            (!_hasGestures &&
                (WindAnchorStateProvider.restingOf(context)?.isDisabled ??
                    false)))
          'disabled',
      },
      child: control,
    );
  }

  /// Builds the anchor itself around [WAnchor.child].
  ///
  /// This method constructs a `WindPressableState` from the current internal
  /// state (`_isHovering`, `_isFocused`, `widget.isDisabled`) and provides it
  /// to the widget's descendants using `WindStateProvider`.
  ///
  /// It wraps the `child` in a `MouseRegion` for hover detection and a
  /// `GestureDetector` for tap events, disabling them if `widget.isDisabled` is true.
  Widget _buildControl(BuildContext context) {
    WindPerfCounters.recordWidgetBuild('WAnchor');

    final bool hasGestures = _hasGestures;

    // A gestureless anchor is a styling wrapper, so it inherits the interaction
    // it cannot originate rather than competing for it.
    //
    // `WDiv` auto-wraps itself in one of these whenever its className carries
    // `hover:`, `focus:` or `active:` (see `w_div.dart`'s `isInteractive`
    // branch), and `WDiv` reads its state from the NEAREST provider. So before
    // this inheritance, the wrapper published `isFocused: false` over a focused
    // ancestor and `isDisabled: false` over a disabled one, and the element
    // carrying `focus:ring-2` was the one element that could not see the focus.
    //
    // Only the ancestor's PRIMARY focus is inherited, never its focus-within.
    // A tappable card containing a text field reports focus-within while the
    // user types, so inheriting that lit the ring on every styling wrapper
    // under the card, including one sitting beside the field. The wrapper's own
    // `_isFocused` already covers the case that matters in the other direction:
    // a ring-styled div CONTAINING the focused input lights through its own
    // node, because `hasFocus` covers descendants.
    //
    // Hover is not inherited at all. It is a pointer position, and two siblings
    // inside one anchor legitimately highlight independently. A press is: what
    // is held is the control, so everything that decorates it answers; a
    // disabled control inside a held card does not.
    final WindAnchorState? inherited = hasGestures
        ? null
        : WindAnchorStateProvider.of(context);

    // `hasPrimaryFocus` is republished with the inherited value ORed in, so the
    // signal passes THROUGH a wrapper rather than stopping at it. A wrapper's
    // own node never holds primary focus (it cannot request focus at all), so
    // publishing only `_hasPrimaryFocus` killed the chain after one hop and a
    // ring two wrappers deep stayed dark. Any `hover:` or `active:` class on an
    // intermediate div is enough to create that second wrapper.
    //
    // Chaining does not reopen the sibling leak, because what chains is the
    // ancestor's PRIMARY focus: a wrapper only ever inherits from a wrapper
    // that is itself decoration of the primary-focused node.
    final currentState = WindAnchorState(
      isHovering: _isHovering,
      isFocused: _isFocused || (inherited?.hasPrimaryFocus ?? false),
      hasPrimaryFocus:
          _hasPrimaryFocus || (inherited?.hasPrimaryFocus ?? false),
      isPressed:
          !widget.isDisabled && (_isPressed || (inherited?.isPressed ?? false)),
      isDisabled: widget.isDisabled || (inherited?.isDisabled ?? false),
      customStates: widget.states,
    );

    // Focus is present wherever something can show it: every gesture anchor,
    // and every styling wrapper whose div carries a `focus:` class.
    //
    // A gestureless wrapper keeps the node but stops competing for it. It is
    // not a traversal stop, because one control has to cost one press of the
    // remote: before this, `WAnchor(onTap:) > WDiv('focus:ring-2')` cost two,
    // and the ring was on the second one while the gesture was on the first.
    // The node itself stays, because `FocusNode.hasFocus` covers descendants
    // and that is what draws the ring around a `WInput` inside a styled div.
    //
    // A wrapper without `focus:` drops the node altogether. `Focus` builds a
    // node attachment and a `Semantics(focusable:)` on every build, which a
    // consumer measured on nearly half of its anchors, all of them hover-only
    // rows that could never draw focus. Chained primary focus still passes
    // through such a wrapper, because that travels in the provider below,
    // not in the node.
    //
    // A node or `autofocus` from the caller is a request to be focusable, so
    // either one installs the node and lets it take focus even when gestureless
    // and inheriting.
    Widget innerChild = widget.child;
    final bool focusRequested = widget.focusNode != null || widget.autofocus;
    final bool installsFocus =
        hasGestures || widget.trackFocus || focusRequested;
    final bool canRequestFocus =
        !widget.isDisabled &&
        (hasGestures || inherited == null || focusRequested);
    if (installsFocus) {
      WindPerfCounters.recordWrapperEmission('Focus');
      innerChild = Focus(
        focusNode: _focusNode,
        autofocus: widget.autofocus && _autofocusPending,
        canRequestFocus: canRequestFocus,
        child: innerChild,
      );
    }

    // The action map goes on only where there is a primary action to run, and
    // that is narrower than `hasGestures` on purpose.
    //
    // A `CallbackAction` is always enabled, and `ShortcutManager` reports a key
    // HANDLED for any enabled action whether or not the callback did anything.
    // So an anchor carrying only `onLongPress`, or one that is disabled, used to
    // swallow the activation key belonging to the tappable row around it. On
    // web it swallowed a scroll too: `Space` maps to
    // `PrioritizedIntents([ActivateIntent, ScrollIntent])`, and an
    // always-enabled action wins that race.
    //
    // A disabled anchor keeps the widget with an empty map, which lets the key
    // past, so disabling it does not remount the child.
    if (widget.onTap != null) {
      WindPerfCounters.recordWrapperEmission('Actions');
      innerChild = Actions(
        actions: widget.isDisabled ? const {} : _actions,
        child: innerChild,
      );
    }

    // Only wrap with GestureDetector if there are actual gesture callbacks
    if (hasGestures) {
      // A tap recognizer only beside an `onTap`: one added for the press alone
      // would win the tap that belongs to the row around a long-press anchor.
      // A long press rejects the tap, which ends its press, and then starts:
      // the start puts the press back within the same frame.
      final bool taps = widget.onTap != null && !widget.isDisabled;
      final bool longPresses = widget.onLongPress != null && !widget.isDisabled;
      WindPerfCounters.recordWrapperEmission('GestureDetector');
      innerChild = GestureDetector(
        // Translucent so the whole anchor bounds are tappable, not only the
        // opaque descendants. The GestureDetector defaults to
        // `HitTestBehavior.deferToChild`, which only receives a pointer when a
        // painted child sits under it; an anchor wrapping transparent content
        // (a settings row with text on one side, a link, an icon row) then
        // ignored taps that landed on its empty regions. Real users tapping the
        // blank part of a row, and every centre-of-element tap from a driver
        // (tapir / Playwright), silently did nothing. Translucent matches the
        // whole-box tap target WInput and WPopover already use.
        behavior: HitTestBehavior.translucent,
        onTap: widget.isDisabled ? null : widget.onTap,
        onTapDown: taps ? (_) => _setPressed(true) : null,
        onTapUp: taps ? (_) => _setPressed(false) : null,
        onTapCancel: taps ? () => _setPressed(false) : null,
        onLongPress: widget.isDisabled ? null : widget.onLongPress,
        onLongPressDown: longPresses && !taps ? (_) => _setPressed(true) : null,
        onLongPressStart: longPresses ? (_) => _setPressed(true) : null,
        onLongPressEnd: longPresses ? (_) => _setPressed(false) : null,
        onLongPressCancel: longPresses ? () => _setPressed(false) : null,
        onDoubleTap: widget.isDisabled ? null : widget.onDoubleTap,
        child: innerChild,
      );
    }

    // Accessibility: surface this anchor as a `button` in the Flutter
    // Semantics tree so Playwright `getByRole('button', { name: ... })`
    // resolves on the Flutter web build. We rely on `MergeSemantics` to
    // collapse descendant Text/WText nodes into this single Semantics node so
    // the merged label exposes the caller-supplied child text. This avoids
    // the structural problem of WAnchor not knowing its eventual textual
    // content when callers (e.g. WButton) interpose a Builder between
    // WAnchor and its leaf widgets.
    WindPerfCounters.recordWrapperEmission('WindAnchorStateProvider');
    WindPerfCounters.recordWrapperEmission('MouseRegion');
    Widget result = WindAnchorStateProvider(
      state: currentState,
      child: MouseRegion(
        // Disabled reads as not clickable whatever it carries: `WSwitch`,
        // `WCheckbox` and `WTabs` drop `onTap` while disabled. Otherwise a
        // gestureless anchor defers: it is the styling wrapper `WDiv` adds
        // for `hover:` / `focus:`, deeper than the control around it, so a
        // cursor of its own would outrank that control's click cursor.
        cursor:
            widget.mouseCursor ??
            (widget.isDisabled
                ? SystemMouseCursors.basic
                : hasGestures
                ? SystemMouseCursors.click
                : MouseCursor.defer),
        onEnter: widget.isDisabled ? null : (_) => _onHover(true),
        onExit: widget.isDisabled ? null : (_) => _onHover(false),
        child: innerChild,
      ),
    );

    // Accessibility branch selection.
    //
    // 1. Explicit label: emit the label on the Semantics node and exclude the
    //    descendant subtree so the child Text does not merge in and double the
    //    name ("Save\nSave"). Because `excludeSemantics: true` drops the
    //    descendant GestureDetector's tap SemanticsAction, the activation
    //    actions are lifted onto this same node so assistive technology can
    //    still trigger them. `onDoubleTap` has no SemanticsAction equivalent
    //    and is intentionally not exposed here.
    //
    //    The exclusion also drops the descendant `Focus` semantics, so the
    //    focus flags and the focus action are lifted too, the way `Focus`
    //    publishes them for itself. Without them the node is not focusable and
    //    Flutter web gives it no `tabindex`, which makes the browser's Tab skip
    //    a labelled control. A node with no `Focus` here, or one that cannot
    //    take focus (disabled), stays not focusable as before. The iOS gate is
    //    the framework's own for `Focus` (flutter/flutter#150030).
    //
    //    [WindControlNode] keeps the text beside the control off its node.
    if (widget.semanticLabel != null) {
      WindPerfCounters.recordWrapperEmission('Semantics');
      // The node's own value joins the widget-level one because it also covers
      // the ancestors (`descendantsAreFocusable: false` above the anchor), the
      // way `Focus` publishes its semantics. The widget-level value stays in
      // the mix for the frame in which `Focus` has not yet written a change
      // of `isDisabled` to the node.
      _drewCanRequestFocus = _focusNode.canRequestFocus;
      final bool focusable =
          installsFocus && canRequestFocus && _drewCanRequestFocus;
      return WindControlNode(
        child: WindTooltipTarget.wrap(
          context,
          Semantics(
            button: true,
            enabled: !widget.isDisabled,
            label: widget.semanticLabel,
            selected: widget.selected,
            toggled: widget.toggled,
            checked: widget.checked,
            expanded: widget.expanded,
            focusable: focusable,
            focused: focusable ? _hasPrimaryFocus : null,
            onFocus: focusable && defaultTargetPlatform != TargetPlatform.iOS
                ? _focusNode.requestFocus
                : null,
            onTap: widget.isDisabled ? null : widget.onTap,
            onLongPress: widget.isDisabled ? null : widget.onLongPress,
            excludeSemantics: true,
            child: result,
          ),
        ),
      );
    }

    // 2. No gestures and no explicit label: publish nothing of our own and let
    //    the child's descendants speak for themselves.
    //
    //    `WDiv` auto-wraps itself in a gestureless `WAnchor` whenever its
    //    className carries `hover:`, `focus:` or `active:`, purely to get the
    //    hover and focus state this widget tracks (see `w_div.dart`'s
    //    `isInteractive` branch). Announcing that as a button made a claim the
    //    widget cannot keep: `WDiv(className: 'hover:bg-slate-100', child:
    //    WText('Latency'))` published a button node labelled "Latency" whose
    //    action set was `focus` alone, with no `tap`, so a screen reader offered
    //    a control that does nothing when activated. The real tap surface still
    //    reaches this method with its gestures and keeps its single button node.
    //
    //    Note for anyone re-measuring: the nesting `WAnchor(onTap:) >
    //    WDiv(hover:...)` did NOT announce twice, though it did put two button
    //    nodes in the widget tree. The inner one carried `isMergedIntoParent`,
    //    so it was folded into the real tap surface and never sent to the
    //    platform. Count platform nodes, not tree nodes.
    //
    //    `MergeSemantics` goes with the role, and the measurement is why. Keeping
    //    it made a gestureless wrapper ABSORB a descendant control's role and
    //    actions: a locked region tile in a consumer app, whose own anchor has no
    //    gesture, swallowed the display-only `WCheckbox` inside it and published
    //    itself as "US West, button" with the checkbox's tap. That is the same
    //    bogus claim in a new place. A styling-only wrapper publishes nothing and
    //    lets each descendant speak for itself. A stated `selected`, `toggled`,
    //    `checked` or `expanded` is a caller saying this is a control.
    final bool statesControl =
        widget.selected != null ||
        widget.toggled != null ||
        widget.checked != null ||
        widget.expanded != null;
    if (!hasGestures && !statesControl) {
      return result;
    }

    // 3. A control with no explicit label: keep the MergeSemantics path so the
    //    descendant Text/WText nodes collapse into this node and supply the
    //    name.
    WindPerfCounters.recordWrapperEmission('MergeSemantics');
    WindPerfCounters.recordWrapperEmission('Semantics');
    return MergeSemantics(
      child: WindTooltipTarget.wrap(
        context,
        Semantics(
          button: true,
          enabled: !widget.isDisabled,
          selected: widget.selected,
          toggled: widget.toggled,
          checked: widget.checked,
          expanded: widget.expanded,
          child: result,
        ),
      ),
    );
  }
}

import 'dart:math' as math;

import 'package:flutter/foundation.dart' show internal;
import 'package:flutter/widgets.dart';

import '../parser/wind_class_facts.dart';
import '../parser/wind_parser.dart';
import '../parser/wind_state_shape.dart';
import '../parser/wind_style.dart';
import '../state/wind_anchor_state.dart';
import '../state/wind_anchor_state_provider.dart';
import '../state/wind_flex_overflow_scope.dart';
import '../state/wind_input_flex_scope.dart';
import '../state/wind_min_width_scroll_scope.dart';
import '../state/wind_motion_scope.dart';
import '../theme/wind_theme.dart';
import '../theme/wind_theme_data.dart';
import '../utils/missing_getters.dart';
import '../utils/wind_helpers.dart';
import '../utils/wind_logger.dart';
import '../utils/wind_perf_counters.dart';
import 'w_anchor.dart';
import 'w_badge.dart';
import 'w_button.dart';
import 'w_card.dart';
import 'w_checkbox.dart';
import 'w_code_input.dart';
import 'w_icon.dart';
import 'w_image.dart';
import 'w_input.dart';
import 'w_radio.dart';
import 'w_spacer.dart';
import 'w_svg.dart';
import 'w_switch.dart';
import 'w_text.dart';
import 'w_wheel_picker.dart';
import 'wind_animation_wrapper.dart';
import 'wind_backdrop_filter.dart';
import 'wind_equal_height_row.dart';
import 'wind_flex_child.dart';
import 'wind_fraction_width.dart';
import 'wind_full_height.dart';
import 'wind_grayscale.dart';
import 'wind_kept_children.dart';
import 'wind_min_width_scroll.dart';
import 'wind_overlap_flex.dart';
import 'wind_paint_order.dart';
import 'wind_percent_padding.dart';
import 'wind_self_placement.dart';
import 'wind_single_child_row.dart';
import 'wind_tight_row.dart';

/// A child of a flex before it is built: [slot] is what a flex of wrappers alone
/// would match it by, the type of the outermost widget, and [build] the widget.
typedef _Placed = ({Object slot, Widget Function() build});

/// **The Fundamental Building Block of Wind**
///
/// `WDiv` acts as the primary container for the Wind UI framework. It embodies
/// the "Intelligent Composition" philosophy, dynamically constructing the
/// most efficient widget tree based on the provided utility classes.
///
/// Instead of blindly wrapping content in a `Container`, `WDiv` inspects
/// the [className] and selectively applies specialized widgets like `Padding`,
/// `Align`, `Row`, or a `Wrap` inside a `LayoutBuilder` (for grids and a
/// percentage padding or limit) only when necessary.
///
/// ### Supported Features:
/// - **Flexbox:** `flex`, `flex-row`, `items-center`, `justify-between`
/// - **Grid:** `grid`, `grid-cols-3`, `gap-4`
/// - **Spacing:** `p-4`, `m-2`, `space-x-4`
/// - **Sizing:** `w-full`, `h-12`, `min-h-screen`, `aspect-video`
/// - **Backgrounds:** `bg-red-500`, `bg-gradient-to-r`
/// - **Borders:** `border`, `border-red-500`, `rounded-lg`
/// - **Effects:** `shadow-lg`, `opacity-50`, `scale-95`, `grayscale`,
///   `backdrop-blur-md`, `backdrop-saturate-150`
/// - **Text:** `text-red-500`, `text-center`, `text-2xl`
/// - **Animation:** `animate-pulse`, `animate-bounce`, `animate-spin`
/// - **States:** `hover:bg-red-600`, `dark:bg-slate-900`
/// - **Transitions:** `transition-all`, `duration-300`, `ease-in-out`
///
/// ### Example Usage:
///
/// ```dart
/// // A responsive flex container with padding and gap
/// WDiv(
///   className: "flex flex-col md:flex-row gap-4 p-4 bg-gray-100 rounded-lg",
///   children: [
///     Text("Item 1"),
///     Text("Item 2"),
///   ],
/// )
/// ```
///
/// See also:
///
///  * [WText], which renders typography inside a `WDiv` container.
///  * [WAnchor], which `WDiv` auto-wraps into when `hover:` or `focus:` classes are present.
///  * [WindParser], which resolves the [className] string into a [WindStyle] at runtime.
class WDiv extends StatelessWidget {
  /// The utility class string defining the style and layout.
  ///
  /// Supports:
  /// - **Layout:** `flex`, `grid`, `block`, `hidden`
  /// - **Spacing:** `p-4`, `m-2`, `gap-x-4`
  /// - **Sizing:** `w-full`, `h-12`, `min-h-screen`, `aspect-video`
  /// - **Styling:** `bg-red-500`, `text-white`, `rounded-xl`, `shadow-lg`
  /// - **States:** `hover:bg-red-600`, `dark:bg-slate-900`
  ///
  /// Example:
  /// ```dart
  /// className: "flex flex-col gap-4 p-6 bg-white shadow-sm"
  /// ```
  final String? className;

  /// The single child widget. Used for `block` layouts or simple wrappers.
  ///
  /// **Usage Rules:**
  /// - Use this when `className` does NOT contain `flex` or `grid`.
  /// - *Exclusive:* Cannot be used simultaneously with [children].
  final Widget? child;

  /// The list of children widgets. Used for `flex`, `grid`, or `wrap` layouts.
  ///
  /// **Usage Rules:**
  /// - Use this when `className` contains `flex`, `grid`, or `wrap`.
  /// - *Exclusive:* Cannot be used simultaneously with [child].
  final List<Widget>? children;

  /// An optional explicit style object.
  ///
  /// If provided, this serves as the "base" style, which [className]
  /// will override. Useful for creating reusable component widgets.
  final WindStyle? style;

  /// Custom states for dynamic state styling (e.g., 'loading', 'selected').
  ///
  /// When provided, these states activate their corresponding prefix classes.
  /// Example: `states: ['loading']` activates `loading:bg-blue-500`.
  final Set<String>? states;

  /// Whether this scroll view is the primary scroll view associated with
  /// the parent [PrimaryScrollController].
  ///
  /// When true, the scroll view is scrollable even if it doesn't have
  /// sufficient content to scroll. This also enables iOS status bar
  /// tap-to-scroll-top and desktop scrollbar integration.
  ///
  /// Only applies when [className] includes `overflow-y-auto`, `overflow-y-scroll`,
  /// `overflow-x-auto`, `overflow-x-scroll`, or `overflow-scroll`.
  ///
  /// Defaults to `false`.
  final bool scrollPrimary;

  /// Inline background color for **runtime-dynamic** values (e.g. a color
  /// picker, a brand color saved per tenant).
  ///
  /// Use `className: 'bg-*'` for static design tokens. Reach for this prop
  /// only when the color is a runtime value that would otherwise bloat the
  /// parser cache via `bg-[#\$hex]` interpolation.
  ///
  /// When non-null, this overrides any `bg-*` / `dark:bg-*` resolved from
  /// [className]. Does NOT participate in the parser cache key.
  final Color? backgroundColor;

  /// The text a screen reader speaks for this container instead of whatever
  /// its descendants would announce, for a status chip or a value whose
  /// visible text reads badly aloud.
  ///
  /// Publishes one non-interactive node: unlike `WAnchor.semanticLabel` it
  /// carries no button role, so a `hover:` or `focus:` auto-wrap does not turn
  /// a display-only container into a control. A hidden `WDiv` publishes
  /// nothing. Cannot be combined with [excludeSemantics].
  final String? semanticLabel;

  /// Whether the descendants are dropped from the semantics tree and nothing
  /// replaces them, for purely decorative content.
  ///
  /// Use [semanticLabel] to speak a replacement instead. Cannot be combined
  /// with [semanticLabel].
  ///
  /// Defaults to `false`.
  final bool excludeSemantics;

  /// Where an `absolute` box stands across its `relative` parent, as a fraction
  /// of the parent's width: `left-[15%]` is 0.15. Wins over a `left-*` class.
  ///
  /// For a value computed at run time: a class per value stays in the parser
  /// cache for good.
  final double? leftFraction;

  /// [leftFraction] down the parent's height, winning over a `top-*` class.
  ///
  /// Give either one in every build: a change between null and a value mounts
  /// the child again where no class places it.
  final double? topFraction;

  /// Creates a new [WDiv] instance.
  const WDiv({
    super.key,
    this.className,
    this.child,
    this.children,
    this.style,
    this.states,
    this.scrollPrimary = false,
    this.backgroundColor,
    this.semanticLabel,
    this.excludeSemantics = false,
    this.leftFraction,
    this.topFraction,
  }) : assert(
         child == null || children == null,
         'WDiv Violation: You cannot provide both `child` and `children`. Please select one strategy.',
       ),
       assert(
         semanticLabel == null || !excludeSemantics,
         'WDiv Violation: You cannot provide both `semanticLabel` and `excludeSemantics`. '
         'The label already replaces the descendants; use `excludeSemantics` alone to silence them.',
       );

  @override
  Widget build(BuildContext context) {
    // Check if we need to wrap with WAnchor for interactive states
    final String? live = _liveClassName(context);
    final WindClassFacts? facts = live == null ? null : WindClassFacts.of(live);
    final WindPlaceBox? place = WindPaintPlace.of(
      context,
      owner: this,
      className: className,
      style: style,
    );

    if (facts != null && _isInteractive(facts)) {
      final Widget anchor = WAnchor(
        isDisabled: false,
        trackFocus: facts.mentionsFocus,
        child: Builder(
          builder: (innerContext) =>
              _buildImpl(innerContext, reportsPlace: place != null),
        ),
      );

      return _flexOutsideAnchor(
        context,
        place == null ? anchor : place(anchor),
      );
    }

    // A `tv:focus:` live only through an enclosing anchor's `tv` state would
    // read that anchor's `isFocused`, which is focus-WITHIN: the ring and the
    // lift would light while a sibling input is typed in. Wrapping the div in
    // a gestureless anchor that republishes the enclosing custom states makes
    // it follow the enclosing PRIMARY focus, as any `focus:` div does, and its
    // own node lights it for an input inside it. Under an enclosing anchor that
    // node cannot take focus, so the div stays no Tab stop here.
    //
    // The wrapper goes on whenever a `tv` state could make the class live, not
    // only while one does: the enclosing states change at run time, and adding
    // or removing the wrapper then would rebuild every unkeyed descendant.
    // Under a `focusScale` other than 1.0 the lift still follows the live
    // classes, as it does for the div's own `states`, so there a change of the
    // enclosing `tv` state adds or drops the lift and rebuilds the subtree; on
    // the television `tv:` is always live and nothing changes.
    final enclosing = WindAnchorStateProvider.restingOf(context);
    if (enclosing != null && _mentionsTvFocus) {
      final Widget anchor = WAnchor(
        isDisabled: false,
        trackFocus: true,
        states: enclosing.customStates,
        child: Builder(
          builder: (innerContext) =>
              _buildImpl(innerContext, reportsPlace: place != null),
        ),
      );

      return _flexOutsideAnchor(
        context,
        place == null ? anchor : place(anchor),
      );
    }

    return _buildImpl(context, place: place);
  }

  /// Whether this div draws its own anchor for [_isInteractive] classes. That
  /// anchor's provider hides the custom states of any anchor around the div.
  @internal
  bool anchorsItself(BuildContext context) {
    final String? live = _liveClassName(context);

    return live != null && _isInteractive(WindClassFacts.of(live));
  }

  static bool _isInteractive(WindClassFacts facts) =>
      facts.mentionsHover || facts.mentionsFocus || facts.mentionsActive;

  /// Whether an enclosing anchor's `tv` state can light a `tv:focus:` class
  /// here, for which the div draws an anchor that republishes that state.
  bool get _mentionsTvFocus {
    final String? classes = className;
    if (classes == null) return false;
    final WindClassFacts facts = WindClassFacts.of(classes);

    return facts.mentionsTv && facts.mentionsFocus;
  }

  /// The states the flex class of this div follows while the div draws its
  /// own anchor, or null when it draws none and follows all of them.
  @internal
  Set<String> Function()? anchoredFlexStates(BuildContext context) {
    final WindAnchorState? enclosing = WindAnchorStateProvider.restingOf(
      context,
    );
    final bool hidesEnclosing = anchorsItself(context);
    if (!hidesEnclosing && (enclosing == null || !_mentionsTvFocus)) {
      return null;
    }

    return () => {
      ...?states,
      if (!hidesEnclosing) ...?enclosing?.customStates,
      if (enclosing?.isDisabled ?? false) 'disabled',
    };
  }

  /// [anchored], the anchor this div draws for itself, inside the div's flex
  /// wrapper.
  Widget _flexOutsideAnchor(BuildContext context, Widget anchored) {
    return wFlexOutside(
      context,
      owner: this,
      className: className,
      style: style,
      states: anchoredFlexStates(context)!,
      child: anchored,
    );
  }

  /// The [className] without the classes a `tv:` prefix switches off here.
  ///
  /// Whether the div is wrapped in a [WAnchor], and so whether it is a
  /// traversal stop, is decided from the raw text, which cannot tell a live
  /// `tv:focus:` from a dead one: off the television it made a div that draws
  /// nothing a Tab stop. `tv:` is live on a television, under a `tv` state and
  /// where the theme names a `tv` breakpoint, the things
  /// [WindParser.resolveClasses] counts; a `tv` breakpoint keeps its classes
  /// whether or not it is reached, which is what the raw text did before the
  /// flag existed. [activeStates] is the merged set a [_buildImpl] pass resolves
  /// with, so a `tv` state inherited from an enclosing anchor counts; it
  /// defaults to this div's own [states]. The theme is read only for a
  /// className that names `tv:`, so every other div takes no new inherited
  /// dependency.
  String? _liveClassName(BuildContext context, {Set<String>? activeStates}) {
    final String? classes = className;
    if (classes == null) return null;
    final WindClassFacts facts = WindClassFacts.of(classes);
    if (!facts.mentionsTv) return classes;
    final WindThemeData? theme = WindTheme.maybeDataOf(context);
    if (((activeStates ?? states)?.contains('tv') ?? false) ||
        (theme?.television ?? false) ||
        (theme?.screens.containsKey('tv') ?? false)) {
      return classes;
    }

    return facts.withoutTv;
  }

  /// Builds the div below any anchor it draws for itself.
  ///
  /// [place] puts the box in the paint order of a `relative` parent. An
  /// anchored div has that wrapper around its anchor already, and only reports
  /// its live style to it ([reportsPlace]).
  Widget _buildImpl(
    BuildContext context, {
    WindPlaceBox? place,
    bool reportsPlace = false,
  }) {
    // Counted here rather than in build(): the interactive path returns a
    // WAnchor whose Builder calls this method, so this is the one place every
    // WDiv style resolution passes through exactly once.
    WindPerfCounters.recordWDivBuild();
    WindPerfCounters.recordWidgetBuild('WDiv');

    // 1. RESOLVE STYLES (The Logic Layer)
    // Fetch state from WindAnchorStateProvider (if present)
    final anchorState = WindParser.readsPress(className, context)
        ? WindAnchorStateProvider.of(context)
        : WindAnchorStateProvider.restingOf(context);
    final Set<String> activeStates = {
      ...?states,
      ...?anchorState?.customStates,
      if (anchorState?.isHovering ?? false) 'hover',
      if (anchorState?.isFocused ?? false) 'focus',
      if (anchorState?.isPressed ?? false) 'active',
      if (anchorState?.isDisabled ?? false) 'disabled',
    };

    // We delegate parsing to the WindParser "Orchestrator".
    // It handles caching, precedence, and state resolution internally. The
    // shape names the wrappers some state of the className emits, held at
    // every state so a state change never remounts the children (#389); null
    // without a state variant, which keeps the elided tree.
    final ({WindStyle style, WindStateShape? shape}) parsed = className != null
        ? WindParser.parseWithShape(
            className!,
            context,
            baseStyle: style,
            states: activeStates,
          )
        : (style: style ?? const WindStyle(), shape: null);
    final WindStyle styles = parsed.style;
    final WindStateShape? shape = parsed.shape;
    if (reportsPlace) WindPaintPlace.report(context, styles);

    // 2. DEBUGGING (The Developer Experience)
    // If debug mode is active via the `debug` utility class,
    // we spin up the logger to trace the composition process.
    final WindLogger? logger = styles.debug
        ? WindLogger(debug: true, widgetName: runtimeType.toString())
        : null;

    if (styles.debug) {
      logger?.logStep("ClassName", "'$className'");
      logger?.setFinalStyles(styles);
    }

    // 3. GUARD CLAUSE (Visibility)
    // If the element is hidden (e.g., `hidden` or `md:hidden`),
    // we short-circuit immediately to save resources.
    if (styles.isHidden) {
      logger?.logStep("Visibility", "Hidden (returning SizedBox.shrink)");
      logger?.printFinalCode();
      return const SizedBox.shrink();
    }

    // 4. BUILD CONTENT (The View Layer)
    // We construct the core structural widget (Row, Column, Grid) based
    // on the resolved display type.
    final Widget? core = _buildCoreStructure(
      styles: styles,
      logger: logger,
      context: context,
    );
    final Widget? structure = core == null
        ? null
        : _selfPlacementScope(styles: styles, context: context, child: core);
    final ({bool claims, double? scale}) lift = _focusLift(
      context,
      isFocused: anchorState?.isFocused ?? false,
      styles: styles,
      activeStates: activeStates,
    );
    final double? focusLift = lift.scale;

    // A claiming div holds the lift for everything under it, so a focused
    // control styled by nested `focus:` divs lifts once and not compounded.
    final Widget? coreContent = lift.claims && structure != null
        ? _FocusLiftClaim(child: structure)
        : structure;

    // 5. COMPOSE DECORATORS (The Decorator Layer)
    // We wrap the core structure with styling widgets (Padding, Container)
    // in a specific order (from inside out) to achieve the desired effect.
    final bool skipFlexWrap =
        WindFlexOverflowScope.maybeOf(context)?.skipExpanded ?? false;

    Widget finalWidget = _buildCompositionPipeline(
      styles: styles,
      content: coreContent,
      logger: logger,
      context: context,
      focusLift: focusLift,
      shape: shape,
    );

    /// 6. TEXT STYLES (If applicable)
    /// If text-specific styles are defined, we wrap the final widget
    /// in a `DefaultTextStyle.merge` to apply them.
    /// An em `tracking-*` resolves here, at this element's font size, and
    /// descendants inherit the resulting pixels, as CSS computes it.
    /// Numeric font features compose with the ancestor's, since
    /// `DefaultTextStyle.merge` would replace the whole list.
    final TextStyle textStyle = styles.toTextStyle(
      inheritedFontSize: styles.needsInheritedFontSize
          ? wInheritedFontSize(context)
          : null,
      inheritedFontFeatures: styles.needsInheritedFontFeatures
          ? wInheritedFontFeatures(context)
          : null,
    );
    final bool hasTextStyle = textStyle != const TextStyle(); // Check if empty
    final bool hasTextAlign = styles.textAlign != null;
    final bool hasSoftWrap = styles.softWrap != null;
    final bool hasTextOverflow = styles.textOverflow != null;
    final bool hasMaxLines = styles.maxLines != null;

    if (hasTextStyle ||
        hasTextAlign ||
        hasSoftWrap ||
        hasTextOverflow ||
        hasMaxLines ||
        (shape?.text ?? false)) {
      logger?.wrapWith("DefaultTextStyle.merge", "style: $textStyle");
      WindPerfCounters.recordWrapperEmission('DefaultTextStyle');

      finalWidget = DefaultTextStyle.merge(
        style: textStyle,
        textAlign: styles.textAlign,
        softWrap: styles.softWrap,
        overflow: styles.textOverflow,
        maxLines: styles.maxLines,
        child: finalWidget,
      );
    }

    // 7. ASPECT RATIO
    // Wrap with AspectRatio widget if aspectRatio is set.
    if (styles.aspectRatio != null) {
      logger?.wrapWith("AspectRatio", "aspectRatio: ${styles.aspectRatio}");
      WindPerfCounters.recordWrapperEmission('AspectRatio');
      finalWidget = AspectRatio(
        aspectRatio: styles.aspectRatio!,
        child: finalWidget,
      );
    }

    // 8. OPACITY (Effects Layer)
    // Wrap with AnimatedOpacity if transition duration is set, else static Opacity.
    // Held at full opacity while a state that fades the div is off.
    final double? opacity =
        styles.opacity ?? ((shape?.opacity ?? false) ? 1.0 : null);
    final Duration? transition = _heldTransition(styles, shape);
    if (opacity != null) {
      if (transition != null) {
        logger?.wrapWith("AnimatedOpacity", "opacity: $opacity");
        WindPerfCounters.recordWrapperEmission('AnimatedOpacity');
        finalWidget = AnimatedOpacity(
          duration: transition,
          curve: styles.transitionCurve ?? Curves.linear,
          opacity: opacity,
          child: finalWidget,
        );
      } else {
        logger?.wrapWith("Opacity", "opacity: $opacity");
        WindPerfCounters.recordWrapperEmission('Opacity');
        finalWidget = Opacity(opacity: opacity, child: finalWidget);
      }
    }

    // 8.5 CURSOR (Interaction Layer)
    // Wrap with a MouseRegion when a cursor-* utility is set so a plain
    // container shows the requested cursor on web/desktop. When the WDiv also
    // carries hover:/focus:/active: it is already wrapped in WAnchor (whose
    // MouseRegion uses click when the anchor has gesture callbacks, basic when
    // it is disabled, and defers otherwise); either way this inner cursor
    // MouseRegion is deeper in the tree,
    // so its cursor wins for the area it covers. While a state that sets the
    // cursor is off, the region defers and lets the pointer through to the
    // regions behind it, as if it were absent.
    if (styles.mouseCursor != null || (shape?.cursor ?? false)) {
      logger?.wrapWith("MouseRegion", "cursor: ${styles.mouseCursor}");
      WindPerfCounters.recordWrapperEmission('MouseRegion');
      finalWidget = MouseRegion(
        cursor: styles.mouseCursor ?? MouseCursor.defer,
        opaque: styles.mouseCursor != null,
        child: finalWidget,
      );
    }

    // 9. ANIMATION (animate-spin, animate-pulse, etc.)
    // Wrap with animation if animationType is set.
    if (styles.animationType != null &&
        styles.animationType != WindAnimationType.none) {
      logger?.wrapWith("Animation", "type: ${styles.animationType}");
      WindPerfCounters.recordWrapperEmission('WindAnimationWrapper');
      finalWidget = wrapWithAnimation(
        child: finalWidget,
        animationType: styles.animationType,
        duration: styles.transitionDuration,
        curve: styles.transitionCurve,
      );
    }

    // 10. PAINT ORDER (inside a `relative` parent)
    if (place != null) {
      logger?.wrapWith("WindPaintPlace", "zIndex: ${styles.zIndex}");
      finalWidget = place(finalWidget, styles: styles);
    }

    // 11. FLEX (`flex-*`), outermost: an `Expanded` or a `Flexible` has to
    // reach its flex with no box in between. Skipped on a scrollable main axis,
    // where either one asserts, and where it is already further out: around
    // the anchor, or put on by the flex.
    if (!skipFlexWrap &&
        (styles.flex != null || styles.flexFit != null) &&
        !WindFlexTakenScope.covers(context, this)) {
      finalWidget = wFlexWrap(styles, finalWidget, logger: logger);
    }

    // Final: Print debug log if enabled
    logger?.printFinalCode();
    return finalWidget;
  }

  /// The duration the animated wrappers run at, or null for the static ones.
  ///
  /// A className whose `duration-*` lives in a state holds the animated
  /// wrappers at every state, at [Duration.zero] while that state is off, so
  /// switching the state never swaps `Opacity` for `AnimatedOpacity` or the
  /// box for `AnimatedContainer` (#389). Entering the state animates at its
  /// duration; leaving it lands at once, as CSS does when the duration goes.
  static Duration? _heldTransition(WindStyle styles, WindStateShape? shape) =>
      styles.transitionDuration ??
      ((shape?.transition ?? false) ? Duration.zero : null);

  /// [_heldTransition] for the wrappers that move or resize the box, which
  /// apply at once under a reduced-motion setting. The wrapper itself stays,
  /// so changing the setting never remounts the children.
  static Duration? _motionTransition(
    BuildContext context,
    WindStyle styles,
    WindStateShape? shape,
  ) {
    final Duration? held = _heldTransition(styles, shape);
    return held == null ? null : wMotionDuration(context, held);
  }

  /// What this div does under `WindThemeData.focusScale`: whether it claims
  /// the lift for the divs under it, and the scale it is drawn at (null when
  /// it draws no lift itself).
  ///
  /// Only a div that styles its focus (a `focus:` class) claims, and a lifting
  /// one keeps the wrapper while unfocused, at 1.0: adding and removing it on
  /// every focus change would remount the subtree. The theme is read only for
  /// such a div, so the rest take no new inherited dependency. A div under
  /// another claiming div takes nothing: the outermost one carries the lift. A
  /// div whose ring is inset (`ring-inset`) keeps its paint inside its box,
  /// which a lift would break, so it claims and draws no lift: a full-width
  /// row in a clipped card, whose nested `focus:` divs must not lift either.
  ({bool claims, double? scale}) _focusLift(
    BuildContext context, {
    required bool isFocused,
    required WindStyle styles,
    required Set<String> activeStates,
  }) {
    const ({bool claims, double? scale}) none = (claims: false, scale: null);
    final String? classes = className;
    if (classes == null) return none;
    final String live = _liveClassName(context, activeStates: activeStates)!;
    if (!WindClassFacts.of(live).mentionsFocus) return none;
    if (context.getInheritedWidgetOfExactType<_FocusLiftClaim>() != null) {
      return none;
    }

    final double focusScale = WindTheme.maybeDataOf(context)?.focusScale ?? 1.0;
    if (focusScale == 1.0) return none;

    // Whether the ring is inset is read from the style the div takes when
    // focused, so an alias and the brightness count and the answer does not
    // flip with focus, which would add or drop the scale and remount.
    final WindStyle focused = isFocused
        ? styles
        : WindParser.parse(
            classes,
            context,
            baseStyle: style,
            states: {...activeStates, 'focus'},
          );
    if (focused.ringInset ?? false) {
      // Inset at rest too, it never lifts. Turned inset by a state such as
      // `active:ring-inset`, it holds the wrapper the resting div has.
      final WindStyle resting = WindParser.parseBlind(
        classes,
        context,
        baseStyle: style,
        states: const {'focus'},
      );

      return (claims: true, scale: (resting.ringInset ?? false) ? null : 1.0);
    }

    return (claims: true, scale: isFocused ? focusScale : 1.0);
  }

  /// **Core Structure Builder**
  ///
  /// Determines the layout mechanism (`Flex`, `Grid`, `Wrap`, or `Block`)
  /// and arranges the children accordingly.
  Widget? _buildCoreStructure({
    required WindStyle styles,
    required WindLogger? logger,
    required BuildContext context,
  }) {
    final bool isRelative = styles.positionType == WindPositionType.relative;
    // `place-items-*`: where the in-flow content of a relative box sits, and
    // an absolute child on an axis it has no offset for.
    final AlignmentGeometry stackAlignment =
        styles.contentAlignment ?? AlignmentDirectional.topStart;

    // Case A: Single Child
    if (child != null) {
      // Relative positioning: wrap in Stack
      if (isRelative) {
        logger?.setCoreWidget("Stack(relative, single child)");
        if (_isAbsolutePositioned(child!, context)) {
          return Stack(
            alignment: stackAlignment,
            clipBehavior: Clip.none,
            children: [_buildPositionedChild(child!, context, stackAlignment)],
          );
        }
        return Stack(
          alignment: stackAlignment,
          clipBehavior: Clip.none,
          children: [child!],
        );
      }

      // If flex display is specified, wrap single child in Row/Column for alignment
      if (styles.displayType == WindDisplayType.flex) {
        final direction = styles.flexDirection ?? Axis.horizontal;
        final isColumn = direction == Axis.vertical;

        // A row lays its single child out as `children: [child]`, so a bare
        // `w-full` fills it. A column keeps its own path: the `children:` one
        // would stretch a child that sets no width.
        if (!isColumn) return _buildFlexStructure(styles, logger, context);

        // Determine mainAxisSize based on sizing
        // Column with h-full or min-h-full needs .max for centering
        final hasMinHeight =
            (styles.constraints?.minHeight ?? 0) > 0 ||
            styles.minHeightFraction != null;

        MainAxisSize effectiveMainAxisSize;
        if (styles.mainAxisSize != null) {
          effectiveMainAxisSize = styles.mainAxisSize!;
        } else if (styles.heightFactor != null ||
            styles.height != null ||
            hasMinHeight) {
          effectiveMainAxisSize = MainAxisSize.max;
        } else {
          effectiveMainAxisSize = MainAxisSize.min;
        }

        logger?.setCoreWidget("Column(child: single item)");

        return _flexOverflowScope(
          context: context,
          skipExpanded: _isMainAxisScrollable(styles, isColumn: true),
          child: _column(
            context: context,
            ordered: [child!],
            mainAxisAlignment:
                styles.mainAxisAlignment ?? MainAxisAlignment.start,
            crossAxisAlignment:
                styles.crossAxisAlignment ?? CrossAxisAlignment.start,
            mainAxisSize: effectiveMainAxisSize,
            textBaseline: styles.textBaseline,
            children: [child!],
          ),
        );
      }

      // Pass-through for non-flex single child
      logger?.setCoreWidget("child: $child");
      return child;
    }

    // Case B: Multiple Children (Layout required)
    if (children != null) {
      // Relative positioning: separate normal vs absolute children,
      // build normal layout, wrap absolutes in Positioned, combine in Stack.
      if (isRelative) {
        final normalChildren = <Widget>[];
        final positionedWidgets = <Widget>[];
        final positionedRanks = <WindPaintRank>[];

        for (final (int index, Widget child) in children!.indexed) {
          final WindStyle? childStyles = _resolveChildStyles(child, context);
          if (childStyles?.positionType == WindPositionType.absolute) {
            positionedWidgets.add(
              _buildPositionedChild(child, context, stackAlignment),
            );
            positionedRanks.add((
              zIndex:
                  childStyles!.zIndex ?? _extractChildStyle(child)?.zIndex ?? 0,
              index: index,
            ));
          } else {
            normalChildren.add(child);
          }
        }

        // Build normal children through existing layout pipeline
        Widget? normalLayout;
        if (normalChildren.isNotEmpty) {
          final type = styles.displayType ?? WindDisplayType.block;
          // Temporarily use normalChildren for layout building
          final tempDiv = WDiv(className: className, children: normalChildren);
          switch (type) {
            case WindDisplayType.flex:
              normalLayout = tempDiv._buildFlexStructure(
                styles,
                logger,
                context,
              );
            case WindDisplayType.grid:
              normalLayout = tempDiv._buildGridStructure(
                styles,
                logger,
                context,
              );
            case WindDisplayType.wrap:
              normalLayout = tempDiv._buildWrapStructure(styles, logger);
            default:
              normalLayout = tempDiv._buildBlockStructure(
                styles,
                logger,
                context,
              );
          }
        }

        logger?.setCoreWidget(
          "Stack(relative, ${normalChildren.length} normal + "
          "${positionedWidgets.length} absolute)",
        );

        // The size of a relative box is what its row, column or wrap aligns
        // the children in, so it goes through to them. Under `place-items-*`
        // the stack places them instead, and needs them at their own size.
        final StackFit relativeFit =
            styles.contentAlignment == null &&
                (styles.displayType == WindDisplayType.flex ||
                    styles.displayType == WindDisplayType.wrap)
            ? StackFit.passthrough
            : StackFit.loose;

        return WindPaintOrderStack(
          alignment: stackAlignment,
          fit: relativeFit,
          clipBehavior: Clip.none,
          siblings: children!,
          ranks: [if (normalLayout != null) wFlowRank, ...positionedRanks],
          children: [
            // Published whether or not a child is lifted: publishing it with
            // the first one would remount the others.
            if (normalLayout != null)
              WindPaintOrderScope(
                children: normalChildren,
                child: normalLayout,
              ),
            ...positionedWidgets,
          ],
        );
      }

      // If we have children but no display type specified, we fallback
      // to the default 'block' behavior.
      final type = styles.displayType ?? WindDisplayType.block;

      switch (type) {
        case WindDisplayType.flex:
          return _buildFlexStructure(styles, logger, context);
        case WindDisplayType.grid:
          return _buildGridStructure(styles, logger, context);
        case WindDisplayType.wrap:
          return _buildWrapStructure(styles, logger);
        default:
          return _buildBlockStructure(styles, logger, context);
      }
    }

    // Case C: No Content (Empty Box)
    return null;
  }

  /// Builds a Flexbox layout (`Row` or `Column`).
  Widget _buildFlexStructure(
    WindStyle styles,
    WindLogger? logger,
    BuildContext context,
  ) {
    final direction = styles.flexDirection ?? Axis.horizontal;
    final isColumn = direction == Axis.vertical;
    final List<Widget> flexChildren = children ?? [child!];

    // Check if overflow-hidden is set (requires children to shrink)
    final hasOverflowClip = styles.clipBehavior == Clip.hardEdge;

    // When the flex main axis is itself scrollable (overflow-x-auto/scroll on
    // Row, overflow-y-auto/scroll on Column), the incoming main-axis
    // constraint is unbounded. Flex children wrapped in `Expanded`/`Flexible`
    // would assert in that case, so we signal them via `WindFlexOverflowScope`
    // to skip that wrapping for this render pass.
    final bool isMainAxisScrollable = _isMainAxisScrollable(
      styles,
      isColumn: isColumn,
    );

    // Resolve child ordering (order-*) before gap injection: sort stably by
    // resolved order (children without `order-*` default to 0). `flex-*-reverse`
    // is applied via Row.textDirection / Column.verticalDirection below so the
    // main-axis semantics (justify-start etc.) mirror correctly, matching CSS.
    final orderedChildren = _applyChildOrder(flexChildren, context: context);

    // `gap-*` goes to the render layer through `Flex.spacing` wherever the two
    // forms lay out identically, and falls back to injected `SizedBox`
    // children for the two alignments that count them. See
    // `_gapGoesToRenderLayer`.
    final double gapOnMainAxis =
        ((direction == Axis.horizontal) ? styles.gapX : styles.gapY) ?? 0;
    // A flex that can overlap hands every gap to the render layer: injected
    // boxes would come and go with the breakpoint that switches the class.
    final bool mayOverlap = _mayOverlap(styles, context);
    final bool renderLayerGap =
        mayOverlap ||
        // The tight row counts its two children, and a gap box is one more.
        _stacksWhenTight(styles) && orderedChildren.length == 2 ||
        gapOnMainAxis > 0 && _gapGoesToRenderLayer(styles.mainAxisAlignment);
    // No `children.isEmpty` guard, unlike `_buildGappedChildren`: that helper
    // needs one because it would build a spacer list from nothing, while
    // `Flex.spacing` only ever applies BETWEEN children. Measured on a 0- and a
    // 1-child flex, with and without a gap: identical sizes, no exception.
    final double flexSpacing = renderLayerGap ? math.max(gapOnMainAxis, 0) : 0;
    final _Overlap? overlap = mayOverlap
        ? (
            size: math.max(-gapOnMainAxis, 0),
            hidden: _hiddenIndices(orderedChildren, context),
          )
        : null;

    final gappedChildren = renderLayerGap
        ? orderedChildren
        : _buildGappedChildren(
            children: orderedChildren,
            direction: direction,
            gapX: styles.gapX,
            gapY: styles.gapY,
          );

    // Determine mainAxisSize:
    // - Column with h-full or min-h-full needs .max to fill height for centering
    // - Row should generally use .min unless explicitly sized
    // - Otherwise use provided value or default to .min
    MainAxisSize effectiveMainAxisSize;

    // Check if Row needs space distribution (justify-between, space-around, etc)
    final needsSpaceDistribution =
        !isColumn &&
        (styles.mainAxisAlignment == MainAxisAlignment.spaceBetween ||
            styles.mainAxisAlignment == MainAxisAlignment.spaceAround ||
            styles.mainAxisAlignment == MainAxisAlignment.spaceEvenly);

    if (styles.mainAxisSize != null) {
      effectiveMainAxisSize = styles.mainAxisSize!;
    } else if (needsSpaceDistribution) {
      // Row with justify-between/space-around/space-evenly needs to expand
      effectiveMainAxisSize = MainAxisSize.max;
    } else {
      effectiveMainAxisSize = MainAxisSize.min;
    }

    logger?.setCoreWidget(
      children == null
          ? "Row(child: single item)"
          : "${isColumn ? 'Column' : 'Row'}(children: [${flexChildren.length} items])",
    );

    // Every wrapper below goes around a child that keeps its element, whatever
    // comes and goes around it.
    return WindKeptChildren(
      // What picks the wrapper around a child. A flex that neither stretches
      // nor shrinks its children wraps none for their flex or width classes.
      restOf: (Widget child) =>
          _factsOf(_claimClassName(child), context)?.unshaped ?? '',
      shapeOf: (Widget child) {
        final WindClassFacts? facts = _factsOf(_claimClassName(child), context);
        final bool mayWrap = isColumn
            ? styles.crossAxisAlignment == null ||
                  styles.crossAxisAlignment == CrossAxisAlignment.stretch
            : hasOverflowClip || _namesSpread(context);
        // A column stretches a text by where it aligns, which no wrapper class
        // says.
        final String aligns = isColumn && mayWrap && child is WText
            ? '|${_stretchesText(child, context) ?? _alignsTextAway(context)}'
            : '';
        if (facts == null) return aligns;
        if (!mayWrap) return facts.sizeShape;
        final bool setsWidth = isColumn && facts.setsCrossWidth;

        return '${facts.sizeShape}|${facts.flexShape}|$setsWidth$aligns';
      },
      children: gappedChildren,
      builder: (BuildContext context, WindKept kept) {
        // `basis-*` resolves a fraction/fixed size against the flex's own
        // bounded main extent. Flex hands non-flex children an unbounded
        // main-axis constraint, so a fractional box cannot self-size; the flex
        // publishes its own extent to the box at layout time (see
        // WindMainExtentProvider below), with no LayoutBuilder. Only taken when
        // a child actually carries `basis-*`, so the common case is unwrapped.
        //
        // Intrinsic-safe: fixed `basis-[Npx]` becomes a SizedBox at build time
        // and fractional `basis-1/2` a WindFractionBasis, so the flex renders
        // under an intrinsic-measuring ancestor (IntrinsicHeight, Table, grid
        // cell) without the "LayoutBuilder does not support returning
        // intrinsic dimensions" assert.
        // The tight row sizes its two children itself.
        final bool sizesItsChildren =
            _stacksWhenTight(styles) && gappedChildren.length == 2;
        final WindMainExtentPort? port =
            !sizesItsChildren && _anyChildHasBasis(gappedChildren, context)
            ? WindMainExtentPort()
            : null;
        final List<_Placed?> boxes = port == null
            ? List<_Placed?>.filled(gappedChildren.length, null)
            : _applyMainAxisBasis(
                gappedChildren,
                kept,
                context,
                isColumn: isColumn,
                port: port,
              );
        final Widget flex = _composeFlex(
          styles: styles,
          isColumn: isColumn,
          unsizedChildren: gappedChildren,
          boxes: boxes,
          kept: kept,
          flexSpacing: flexSpacing,
          overlap: overlap,
          effectiveMainAxisSize: effectiveMainAxisSize,
          isMainAxisScrollable: isMainAxisScrollable,
          hasOverflowClip: hasOverflowClip,
          needsSpaceDistribution: needsSpaceDistribution,
          context: context,
        );
        // Only publish the main extent when a fractional basis needs it.
        if (port == null || !port.needsProvider) return flex;

        return WindMainExtentProvider(
          port: port,
          isColumn: isColumn,
          child: flex,
        );
      },
    );
  }

  /// Whether `flex-stack-tight` asks this flex for the tight row, which only a
  /// row can be.
  static bool _stacksWhenTight(WindStyle styles) =>
      styles.tightStack != null &&
      (styles.flexDirection ?? Axis.horizontal) == Axis.horizontal;

  /// Whether this div names a negative space class under any prefix, or has a
  /// negative gap. By the text too, so a breakpoint that switches it keeps the
  /// widget of the flex, and with it the State of every child.
  bool _mayOverlap(WindStyle styles, BuildContext context) =>
      (styles.gapX ?? 0) < 0 ||
      (styles.gapY ?? 0) < 0 ||
      (_factsOf(className, context)?.mentionsOverlap ?? false);

  /// The indices of the children that are `hidden` now.
  static Set<int> _hiddenIndices(List<Widget> children, BuildContext context) {
    return {
      for (final (int i, Widget child) in children.indexed)
        if (wDrawsNothing(context, child)) i,
    };
  }

  /// Builds the final `Row`/`Column`, applying the column smart cross-axis
  /// stretch or the row `Flexible` shrink wrap.
  ///
  /// Each child is placed first, as its `basis-*` box of [boxes] or with the
  /// wrapper decided here; [kept] then hands the keys on by what each place
  /// says, and only then is a child taken from it.
  Widget _composeFlex({
    required WindStyle styles,
    required bool isColumn,
    required List<Widget> unsizedChildren,
    required List<_Placed?> boxes,
    required WindKept kept,
    required double flexSpacing,
    required _Overlap? overlap,
    required MainAxisSize effectiveMainAxisSize,
    required bool isMainAxisScrollable,
    required bool hasOverflowClip,
    required bool needsSpaceDistribution,
    required BuildContext context,
  }) {
    if (isColumn) {
      // Cross-axis (width) stretch is active with NO explicit `items-*` token
      // (CSS `align-items: stretch` default) OR an explicit `items-stretch`.
      // Each stretch-eligible child is wrapped in `WindCrossStretch`, which
      // fills the column width when it is bounded and degrades to content width
      // when it is not. Unlike the old `LayoutBuilder` + `SizedBox(width:
      // infinity)` gate, `WindCrossStretch` is a real render object: it answers
      // intrinsic queries (so a stretched column renders under `IntrinsicHeight`
      // / a grid cell without asserting) and never forces an infinite width on
      // an unbounded slot. An explicit `items-start`/`center`/`end` disables it.
      final bool stretchActive =
          styles.crossAxisAlignment == null ||
          styles.crossAxisAlignment == CrossAxisAlignment.stretch;

      final bool stretchMaySwitch = _namesItemsUnderPrefix(context);
      late final bool alignsTextAway = _alignsTextAway(context);
      final List<Widget> columnChildren = _takePlaces(kept, [
        for (final (int i, Widget child) in unsizedChildren.indexed)
          boxes[i] ??
              _columnChild(
                child,
                kept,
                i,
                context,
                stretchActive: stretchActive,
                stretchMaySwitch: stretchMaySwitch,
                scrolls: isMainAxisScrollable,
                alignsTextAway: () => alignsTextAway,
              ),
      ]);

      return _flexOverflowScope(
        context: context,
        skipExpanded: isMainAxisScrollable,
        child: _column(
          context: context,
          ordered: unsizedChildren,
          mainAxisAlignment:
              styles.mainAxisAlignment ?? MainAxisAlignment.start,
          // `WindCrossStretch` performs the stretch, so the Column itself never
          // uses `CrossAxisAlignment.stretch` (which requires a bounded width
          // and would crash on an unbounded main-axis slot). Only a non-stretch
          // explicit alignment is forwarded.
          crossAxisAlignment: stretchActive
              ? CrossAxisAlignment.start
              : styles.crossAxisAlignment!,
          mainAxisSize: effectiveMainAxisSize,
          textBaseline: styles.textBaseline,
          verticalDirection: styles.flexReverse
              ? VerticalDirection.up
              : VerticalDirection.down,
          spacing: flexSpacing,
          overlap: overlap,
          children: columnChildren,
        ),
      );
    } else {
      // For Row with space distribution OR overflow-hidden, wrap children with Flexible
      // This mimics CSS flex-shrink: 1 default behavior. Inside a horizontally
      // scrollable row, `Flexible` is also invalid, skip it too.
      // A child that claims a GROW share (`flex-1`, `grow`, `flex-auto`, or a
      // raw Expanded/Flexible) absorbs the free space, and in CSS its siblings
      // then keep their content width: `flex: 0 1 auto` shrinks on overflow but
      // never takes a share. Wrapping those siblings in `Flexible` hands each an
      // EQUAL share instead, so a two-child `justify-between` row divided its
      // width 50/50 and the child that asked for the space was capped at half
      // the row: a 24pt icon column reserved 185pt of a 402pt header and the
      // title column beside it measured ZERO. There is also nothing left for
      // space distribution to distribute once a child grows, so the wrap here is
      // only ever about shrinking, which `overflow-hidden` still asks for
      // explicitly and keeps.
      //
      // `md:justify-between` starts the wrap at a breakpoint and
      // `md:justify-start` ends it, so the claim is read on both sides of it,
      // for the zero flex below.
      final bool mayDistribute =
          !hasOverflowClip &&
          !isMainAxisScrollable &&
          (needsSpaceDistribution || _namesSpread(context));
      // A `basis-*` box claims nothing, so the claims are read off the others.
      final List<Widget> unboxed = [
        for (final (int i, Widget child) in unsizedChildren.indexed)
          if (boxes[i] == null) child,
      ];
      // A child that cannot be asked may flex itself, and then throws in any
      // wrapper. Its row takes the claims from the class text, which no
      // breakpoint changes: a claim that ends would wrap that child, and mount
      // it again.
      final bool readsClaimText =
          mayDistribute &&
          unboxed.any((Widget child) => _cannotBeAsked(child, context));
      final bool hasGrowingChild =
          mayDistribute &&
          unboxed.any(
            (Widget child) =>
                _claimsGrowShare(child, context, readsText: readsClaimText),
          );
      final bool needsFlexible =
          !isMainAxisScrollable &&
          (hasOverflowClip || (needsSpaceDistribution && !hasGrowingChild));
      // Where a claim ends, or a prefixed `justify-*` turns on, a child is told
      // apart as if it sat in a `Flexible` already: see [_takePlaces].
      final bool holdsFlexible =
          mayDistribute &&
          !needsFlexible &&
          (!hasGrowingChild ||
              unboxed.any((Widget child) => _claimMayEnd(child, context)));
      // An icon would halve the room of a text once it shares with it, where it
      // took only its own width beside the claim.
      late final bool claimEnded =
          !hasOverflowClip &&
          unboxed.any(
            (Widget child) => _claimsGrowShare(child, context, readsText: true),
          );
      // A Row hands non-flex children an UNBOUNDED main-axis constraint, so a
      // direct child carrying `w-full` (-> SizedBox(width: infinity)) asserts
      // "RenderBox was not laid out". Treat a bare `w-full` child as flex-1:
      // Expanded hands it a bounded width (its flex share), inside which the
      // child's own infinite-width SizedBox resolves. Skipped on a scrollable
      // row (no bounded extent to share). Prefixed `md:w-full` is intentionally
      // not matched: it is conditional, and unconditional expanding would break
      // the responsive intent. Detection reads the className off ANY Wind widget
      // (WDiv, WButton, WInput, ...) via `_extractChildClassName`, since they all
      // turn `w-full` into an infinite width and hit the same assertion.
      final bool canExpandFullWidth = !isMainAxisScrollable;
      bool hasFullWidthChild = false;
      bool isLimitedAlone = false;
      _Placed rowChild(int index, Widget child) {
        final String? childClassName = _extractChildClassName(child);
        late final WindFlexStatus? status = wFlexStatus(context, child);
        late final bool isHidden = status == WindFlexStatus.hidden;
        final (:bare, :wrapped, :shared) = _held(
          child,
          kept,
          index,
          context,
          scrolls: isMainAxisScrollable,
        );
        final Object? slot = _slotAround(
          child,
          context,
          (WindClassFacts facts) =>
              needsFlexible ||
              mayDistribute ||
              facts.hasBareFullWidth ||
              (child is WText && facts.isAbsolute),
        );
        _Placed place(Type outermost, Widget Function() build) =>
            (slot: slot ?? outermost, build: build);
        _Placed asItIs() => place(child.runtimeType, bare);
        if (shared != null) return place(child.runtimeType, shared);
        late final bool isHiddenLeaf =
            (child is WImage ||
                child is WIcon ||
                child is WSvg ||
                child is WSpacer) &&
            wDrawsNothing(context, child);
        final bool fillsWidth =
            canExpandFullWidth &&
            childClassName != null &&
            _hasBareFullWidth(childClassName, context) &&
            !isHidden &&
            !isHiddenLeaf &&
            !_setsFixedWidth(child, context);
        // A code input would lose its State to any wrapper that comes and goes
        // with its flex class, so it is told in every row and wraps itself. In
        // a row that scrolls it adds nothing.
        if (child is WCodeInput && _namesFlexClass(child, context)) {
          hasFullWidthChild |= fillsWidth;

          return place(
            WindInputFlexScope,
            () => WindInputFlexScope(
              key: _wrapperKey(child),
              shrinks:
                  fillsWidth ||
                  status == WindFlexStatus.absolute ||
                  (needsFlexible && !isHidden),
              input: child,
              child: bare(),
            ),
          );
        }
        if (fillsWidth && !_flexesItself(child, childClassName, context)) {
          hasFullWidthChild = true;
          // A limit cuts the width of the single child, which a tight share
          // would put back. The child fills the loose one up to it.
          if (children == null &&
              (_factsOf(childClassName, context)!.mentionsLimit ||
                  _styleLimits(_extractChildStyle(child)))) {
            isLimitedAlone = true;

            return place(
              Flexible,
              () => Flexible(key: _wrapperKey(child), child: wrapped()),
            );
          }
          return place(
            // A button that names a flex class is told apart by the tight
            // `Flexible` it takes beside its own class.
            child is WButton && _namesFlexClass(child, context)
                ? Flexible
                : Expanded,
            () => Expanded(key: _wrapperKey(child), child: wrapped()),
          );
        }
        // An `absolute` text leaves its own flex wrapper off. Outside a
        // `relative` parent it is still laid out here, and without a bound its
        // one line would run out of the row.
        if (child is WText &&
            !isMainAxisScrollable &&
            status == WindFlexStatus.absolute) {
          return place(
            Flexible,
            () => Flexible(key: _wrapperKey(child), child: wrapped()),
          );
        }
        // An input is told in every row that may shrink it: inside the scope it
        // holds its own `Flexible` whether the row shrinks it now or not.
        final bool isInput = child is WInput || child is WCodeInput;
        final bool holds = isInput
            ? mayDistribute
            : holdsFlexible && !_cannotBeAsked(child, context);
        if (!needsFlexible && !holds) return asItIs();
        // Alone, a child that may flex itself has no sibling to make room for.
        // A `Text` never does, and its one line would run out of the row.
        if (children == null &&
            !isInput &&
            child is! Text &&
            _cannotBeAsked(child, context)) {
          return asItIs();
        }
        // Don't wrap gaps, already-flex widgets, or basis-sized children
        // (WindFractionBasis/FractionallySizedBox/SizedBox carry an explicit
        // main size).
        if (child is SizedBox ||
            child is FractionallySizedBox ||
            child is WindFractionBasis ||
            child is Flexible ||
            child is Expanded) {
          return asItIs();
        }
        // An input would lose its State to a wrapper that comes and goes with
        // its flex class, so it is told and wraps itself for both.
        if (isInput) {
          return place(
            WindInputFlexScope,
            () => WindInputFlexScope(
              key: _wrapperKey(child),
              shrinks: needsFlexible,
              input: child,
              child: bare(),
            ),
          );
        }
        // Don't wrap a child that self-wraps in Expanded/Flexible now, which
        // only one the row puts no share on does (a `GlobalKey`): wrapping it
        // again asserts ParentDataWidget. A WButton never wraps itself.
        if (child is! WButton && status == WindFlexStatus.on) return asItIs();
        // A div whose every flex class waits for the pointer or the focus
        // never takes a share, and keeps the width of its content: wrapped,
        // a small hover control would take half the row from a long text.
        if (child is WDiv && _flexesOnlyInteracting(child.className, context)) {
          return asItIs();
        }
        // Skip shrink-0 children (should not shrink, keep intrinsic size)
        if (child is WDiv && _hasShrinkZero(child.className, context)) {
          return asItIs();
        }
        if (child is WText && _hasShrinkZero(child.className, context)) {
          return asItIs();
        }
        // A zero flex lays a child out as a bare one does.
        final bool shares =
            needsFlexible &&
            !isHiddenLeaf &&
            !((child is WIcon || child is WSvg || child is WSpacer) &&
                claimEnded) &&
            !_leavesTheShare(child, status, context, clips: hasOverflowClip);
        // A zero flex is not built, only told: the child is as if bare.
        if (!shares) return place(Flexible, bare);

        return place(
          Flexible,
          () => Flexible(key: _wrapperKey(child), child: wrapped()),
        );
      }

      final List<Widget> rowChildren = _takePlaces(kept, [
        for (final (int i, Widget child) in unsizedChildren.indexed)
          boxes[i] ?? rowChild(i, child),
      ]);

      // An Expanded child needs the Row to claim its bounded main extent;
      // default the row to MainAxisSize.max so the flex share is the available
      // width (the caller can still force min via axis-min). A limited single
      // child leaves the row as wide as itself, for a parent to place.
      final MainAxisSize rowMainAxisSize =
          (hasFullWidthChild && !isLimitedAlone && styles.mainAxisSize == null)
          ? MainAxisSize.max
          : effectiveMainAxisSize;

      TextDirection? rowTextDirection;
      if (styles.flexReverse) {
        final ambient = Directionality.maybeOf(context) ?? TextDirection.ltr;
        rowTextDirection = ambient == TextDirection.rtl
            ? TextDirection.ltr
            : TextDirection.rtl;
      }

      final MainAxisAlignment rowAlignment =
          styles.mainAxisAlignment ?? MainAxisAlignment.start;
      final CrossAxisAlignment rowCrossAlignment =
          styles.crossAxisAlignment ?? CrossAxisAlignment.start;
      // Only a row that may hand its single child a share has to give it up
      // where nothing bounds the width. The child keeps its State across the
      // two rows, as it does across its wrappers.
      final bool sharesAlone =
          children == null &&
          !isMainAxisScrollable &&
          (hasFullWidthChild || hasOverflowClip || mayDistribute);
      final bool stacksWhenTight = _stacksWhenTight(styles);
      final bool tight = stacksWhenTight && rowChildren.length == 2;
      if (stacksWhenTight && !tight) {
        // `children`, since the gap boxes are not the caller's.
        wWarnTightRowChildren(className ?? '', children?.length ?? 1);
      }

      return _flexOverflowScope(
        context: context,
        skipExpanded: isMainAxisScrollable,
        child: tight
            ? WindTightRow(
                gapX: math.max(styles.gapX ?? 0, 0),
                gapY: math.max(styles.gapY ?? 0, 0),
                crossAxisAlignment: rowCrossAlignment,
                textDirection:
                    rowTextDirection ??
                    Directionality.maybeOf(context) ??
                    TextDirection.ltr,
                textBaseline: rowCrossAlignment == CrossAxisAlignment.baseline
                    ? styles.textBaseline
                    : null,
                stacksAtStart: styles.tightStack == WindTightStack.start,
                children: rowChildren,
              )
            : sharesAlone
            ? WindSingleChildRow(
                mainAxisAlignment: rowAlignment,
                crossAxisAlignment: rowCrossAlignment,
                mainAxisSize: rowMainAxisSize,
                textBaseline: styles.textBaseline,
                textDirection: rowTextDirection,
                child: rowChildren.single,
              )
            : overlap == null
            ? Row(
                mainAxisAlignment: rowAlignment,
                crossAxisAlignment: rowCrossAlignment,
                mainAxisSize: rowMainAxisSize,
                textBaseline: styles.textBaseline,
                textDirection: rowTextDirection,
                spacing: flexSpacing,
                children: rowChildren,
              )
            : WindOverlapRow(
                mainAxisAlignment: rowAlignment,
                crossAxisAlignment: rowCrossAlignment,
                mainAxisSize: rowMainAxisSize,
                textBaseline: styles.textBaseline,
                textDirection: rowTextDirection,
                spacing: flexSpacing,
                overlap: overlap.size,
                hidden: overlap.hidden,
                children: rowChildren,
              ),
      );
    }
  }

  /// The place of [child], at [index] of [kept], in a `flex-col`: stretched to
  /// the column's width where [_shouldStretchColumnChild] or [_stretchesText]
  /// says so. [alignsTextAway] is asked only for a text that names no alignment.
  _Placed _columnChild(
    Widget child,
    WindKept kept,
    int index,
    BuildContext context, {
    required bool stretchActive,
    required bool stretchMaySwitch,
    required bool scrolls,
    required bool Function() alignsTextAway,
  }) {
    // `md:items-center` starts or ends the stretch at a breakpoint, so a child
    // is told apart as stretched on both sides of it.
    final bool mayStretch = stretchActive || stretchMaySwitch;
    final Object? slot = _slotAround(
      child,
      context,
      (WindClassFacts facts) =>
          mayStretch &&
          switch (child) {
            WText() => true,
            WButton(:final className) =>
              stretchMaySwitch &&
                  _leavesTheWidthToItsParent(className, context),
            WDiv(:final className) || WAnchor(child: WDiv(:final className)) =>
              (stretchMaySwitch || !scrolls) &&
                  _leavesTheWidthToItsParent(className, context) &&
                  facts.switchesFlexInFlow,
            WAnchor() => stretchMaySwitch || !scrolls,
            _ => false,
          },
    );
    _Placed place(Type outermost, Widget Function() build) =>
        (slot: slot ?? outermost, build: build);
    final (:bare, :wrapped, :shared) = _held(
      child,
      kept,
      index,
      context,
      scrolls: scrolls,
    );
    if (shared != null) return place(child.runtimeType, shared);

    // Told in every column, as in a row, so an `absolute` that a breakpoint
    // turns on leaves the wrapper of the code input where it is.
    if (child is WCodeInput && _namesFlexClass(child, context)) {
      return place(
        WindInputFlexScope,
        () => WindInputFlexScope(
          key: _wrapperKey(child),
          shrinks: false,
          input: child,
          child: bare(),
        ),
      );
    }
    // Gaps and pre-wrapped flex widgets carry their own cross size and are
    // never stretched.
    if (!mayStretch || child is SizedBox || child is Flexible) {
      return place(child.runtimeType, bare);
    }
    final bool isEligible = child is WText
        ? _stretchesText(child, context) ?? alignsTextAway()
        : _shouldStretchColumnChild(child, context, scrolls: scrolls);
    if (isEligible && stretchActive) {
      return place(
        WindCrossStretch,
        () => WindCrossStretch(
          key: _wrapperKey(child),
          stretches: true,
          child: wrapped(),
        ),
      );
    }
    // Told apart as stretched with no wrapper built: an `items-*` that is off
    // now, a button, and a div of a column that scrolls, which keep their width
    // while their own flex class is on.
    final bool isHeld =
        isEligible ||
        switch (child) {
          WButton(:final className) => _leavesTheWidthToItsParent(
            className,
            context,
          ),
          WDiv(:final className) =>
            scrolls && _leavesTheWidthToItsParent(className, context),
          _ => false,
        };

    return place(isHeld ? WindCrossStretch : child.runtimeType, bare);
  }

  /// [child], at [index] of [kept], as a row or a column takes it: `bare` as
  /// the flex child itself, `wrapped` for inside a wrapper, and `shared` in the
  /// `Expanded` or `Flexible` its flex class asks for now, null where the flex
  /// puts none on: it asks for none, or the main axis [scrolls].
  ///
  /// The flex puts the share on in place of the child, which is told in a
  /// [WindFlexTakenScope]: a box that wrapped itself would mount its content
  /// again as the wrapper came or went (#470). The scope goes around a child
  /// that names a flex class, on or off, and around no other.
  static ({
    Widget Function() bare,
    Widget Function() wrapped,
    Widget Function()? shared,
  })
  _held(
    Widget child,
    WindKept kept,
    int index,
    BuildContext context, {
    required bool scrolls,
  }) {
    final flex = wFlexShare(context, child);
    if (flex == null) {
      return (
        bare: () => kept.bare(index),
        wrapped: () => kept.wrapped(index),
        shared: null,
      );
    }
    final WindStyle? share = scrolls ? null : flex.share;
    Widget scoped({Key? key}) => WindFlexTakenScope(
      key: key,
      owner: share == null ? null : flex.box,
      fromFlex: true,
      child: kept.wrapped(index),
    );

    return (
      bare: () => scoped(key: _wrapperKey(child)),
      wrapped: scoped,
      shared: share == null
          ? null
          : () => wFlexWrap(share, scoped(), key: _wrapperKey(child)),
    );
  }

  /// The widgets of [places], in the order of the flex: [kept] hands the keys on
  /// by their slots first, then each is built around what it holds.
  static List<Widget> _takePlaces(WindKept kept, List<_Placed> places) {
    kept.match([for (final _Placed place in places) place.slot]);

    return [for (final _Placed place in places) place.build()];
  }

  /// What a flex of wrappers alone would match [child] by, where its own flex
  /// class can switch and [mayWrap] says a wrapper can come and go around it: a
  /// place that names its kind, over whatever wrapper is inside. Null elsewhere,
  /// and for a kind that never wraps itself.
  static Object? _slotAround(
    Widget child,
    BuildContext context,
    bool Function(WindClassFacts facts) mayWrap,
  ) {
    final WindClassFacts? facts = _factsOf(_claimClassName(child), context);
    if (facts == null ||
        !facts.selfWrapsInFlex ||
        !facts.switchesFlex ||
        !mayWrap(facts)) {
      return null;
    }
    final Type? kind = switch (child) {
      WDiv() => WDiv,
      WText() => WText,
      WInput() => WInput,
      WCodeInput() => WCodeInput,
      WButton() => WButton,
      WAnchor() => WAnchor,
      WCard() => WCard,
      WBadge() => WBadge,
      WCheckbox() => WCheckbox,
      WRadio() => WRadio,
      WSwitch() => WSwitch,
      WWheelPicker() => WWheelPicker,
      _ => null,
    };

    return kind == null ? null : ('place', kind);
  }

  /// The `Column` of a `flex-col` over [children], the widgets made of
  /// [ordered]: a [WindFlexColumn] where a child names `mt-auto`, and in every
  /// column of an `items-stretch` grid cell, so that a flex child or an auto
  /// margin that comes and goes there never changes the widget and remounts
  /// its siblings.
  Widget _column({
    required BuildContext context,
    required List<Widget> ordered,
    required MainAxisAlignment mainAxisAlignment,
    required CrossAxisAlignment crossAxisAlignment,
    required MainAxisSize mainAxisSize,
    required List<Widget> children,
    TextBaseline? textBaseline,
    VerticalDirection verticalDirection = VerticalDirection.down,
    double spacing = 0,
    _Overlap? overlap,
  }) {
    final bool inStretchGrid = WindStretchGridScope.covers(context);
    final bool mayPush = ordered.any(
      (Widget child) => _mayHaveAutoTopMargin(child, context),
    );
    final Set<String>? inheritedStates = mayPush
        ? WindAnchorStateProvider.restingOf(context)?.customStates
        : null;
    if (!inStretchGrid && !mayPush && overlap == null) {
      return Column(
        mainAxisAlignment: mainAxisAlignment,
        crossAxisAlignment: crossAxisAlignment,
        mainAxisSize: mainAxisSize,
        textBaseline: textBaseline,
        verticalDirection: verticalDirection,
        spacing: spacing,
        children: children,
      );
    }

    return WindFlexColumn(
      autoTopMargins: {
        if (mayPush)
          for (final (int i, Widget child) in ordered.indexed)
            if (_hasAutoTopMargin(child, context, inheritedStates)) i,
      },
      growsNaturally: inStretchGrid,
      overlap: overlap?.size ?? 0,
      hidden: overlap?.hidden ?? const {},
      mainAxisAlignment: mainAxisAlignment,
      crossAxisAlignment: crossAxisAlignment,
      mainAxisSize: mainAxisSize,
      textBaseline: textBaseline,
      verticalDirection: verticalDirection,
      spacing: spacing,
      children: children,
    );
  }

  /// Whether [child] has an auto top margin in its `style`, or names `mt-auto`
  /// under any prefix.
  static bool _mayHaveAutoTopMargin(Widget child, BuildContext context) {
    if (_claimStyle(child)?.marginTopAuto ?? false) return true;

    return _factsOf(_claimClassName(child), context)?.mentionsAutoTopMargin ??
        false;
  }

  /// Whether the top margin of [child] is auto now, and it is on screen.
  static bool _hasAutoTopMargin(
    Widget child,
    BuildContext context,
    Set<String>? inheritedStates,
  ) {
    if (!_mayHaveAutoTopMargin(child, context)) return false;
    final WindStyle? baseStyle = _claimStyle(child);
    final String? className = _claimClassName(child);
    final WindStyle? style = className == null
        ? baseStyle
        : WindParser.parse(
            className,
            context,
            baseStyle: baseStyle,
            states: {...?_claimStates(child), ...?inheritedStates},
          );

    return style != null && style.marginTopAuto && !style.isHidden;
  }

  /// The key for a widget this div puts around [child] in a list of siblings,
  /// or null when the child has none.
  ///
  /// Flutter matches siblings by the key of the outermost widget, so a key
  /// left below the wrapper is not seen and the child loses its State when a
  /// sibling before it comes or goes (#421). The child's key is wrapped, not
  /// reused: a [GlobalKey] may sit on one element only.
  static Key? _wrapperKey(Widget child) {
    final Key? key = child.key;

    return key == null ? null : _WrapperKey(key);
  }

  /// Returns whether the container's main axis is scrollable.
  ///
  /// Covers both the per-axis fields (`overflow-x-auto` / `overflow-y-auto`)
  /// and the single-field `overflow-auto` / `overflow-scroll` which renders
  /// as nested scroll views (both axes scrollable).
  static bool _isMainAxisScrollable(
    WindStyle styles, {
    required bool isColumn,
  }) {
    final bool bothAxes =
        styles.overflow == WindOverflow.auto ||
        styles.overflow == WindOverflow.scroll;
    if (bothAxes) return true;
    if (isColumn) {
      return styles.overflowY == WindOverflow.auto ||
          styles.overflowY == WindOverflow.scroll;
    }
    return styles.overflowX == WindOverflow.auto ||
        styles.overflowX == WindOverflow.scroll;
  }

  /// Checks if a className contains a no-shrink token that should preserve
  /// intrinsic size: `shrink-0` or `flex-none` (CSS `flex: 0 0 auto`, no grow
  /// AND no shrink). Uses token-based matching to avoid false positives from
  /// substring matches (e.g. a hypothetical `no-shrink-0`). Matches both bare
  /// tokens and prefixed variants like `md:shrink-0` / `md:flex-none`.
  static bool _hasShrinkZero(String? className, BuildContext context) =>
      _factsOf(className, context)?.neverShrinks ?? false;

  /// What the text of [className] names, its theme aliases expanded: an alias
  /// for `flex-1` or `w-full` is laid out like the class it stands for.
  static WindClassFacts? _factsOf(String? className, BuildContext context) {
    final String? classes = wExpandThemeAliases(context, className);

    return classes == null ? null : WindClassFacts.of(classes);
  }

  /// Whether [child] leaves its share of a row that shrinks its children to
  /// its siblings, [status] being what its flex class does now.
  ///
  /// A hidden child does, and one that a breakpoint or a state made
  /// `absolute`; one that is `absolute` from the start shrinks like the rest.
  /// So does one whose `flex-1` a `flex-none` turned off, which keeps its
  /// width. In a row that [clips], which asks its children to shrink, the last
  /// two hold for a `WDiv` alone: it was never wrapped there.
  static bool _leavesTheShare(
    Widget child,
    WindFlexStatus? status,
    BuildContext context, {
    required bool clips,
  }) {
    if (status == WindFlexStatus.hidden) return true;

    final String? className = _extractChildClassName(child);
    final bool keepsWidth =
        child is WDiv ||
        (!clips && (_factsOf(className, context)?.growsUnprefixed ?? false));
    if (!keepsWidth) return false;

    return switch (status) {
      WindFlexStatus.absolute => !_hasBareAbsolute(className, context),
      WindFlexStatus.off => _hasShrinkZero(className, context),
      _ => false,
    };
  }

  /// Whether every flex class of [className] is behind `hover:`, `focus:` or
  /// `active:`.
  static bool _flexesOnlyInteracting(String? className, BuildContext context) =>
      _factsOf(className, context)?.flexesOnlyInteracting ?? false;

  /// Whether [child] names a flex class, on or off.
  static bool _namesFlexClass(Widget child, BuildContext context) =>
      _factsOf(_claimClassName(child), context)?.selfWrapsInFlex ?? false;

  /// Whether this column names an `items-*` beside a prefix, which may turn
  /// the stretch of its children on or off.
  bool _namesItemsUnderPrefix(BuildContext context) =>
      _factsOf(className, context)?.alignsItemsUnderPrefix ?? false;

  /// Whether this row names a `justify-*` that spreads its children, on now or
  /// not.
  bool _namesSpread(BuildContext context) {
    final WindClassFacts? facts = _factsOf(className, context);
    if (facts == null) return false;

    return facts.spreadsUnderPrefix || facts.spreadsUnprefixed;
  }

  /// Resolves a child's `basis-*` main-axis size by parsing its className
  /// (cache-hit when the probe states match the child's own build). Returns
  /// `null` for non-Wind children and Wind children without a `basis-*` token.
  ///
  /// `basisFactor` (e.g. `basis-1/2`, `basis-full`) is a fraction of the
  /// parent's main-axis extent; `basisSize` (e.g. `basis-[120px]`) is a fixed
  /// logical-pixel main-axis size. This approximates CSS `flex-basis`: it sets
  /// the initial main-axis size and ignores grow/shrink interplay.
  static ({double? factor, double? size})? _resolveChildBasis(
    Widget child,
    BuildContext context,
  ) {
    final className = _extractChildClassName(child);
    if (className == null || className.isEmpty) return null;
    if (!_factsOf(className, context)!.mentionsBasis) return null;
    final states = _extractChildStates(child);
    final styles = WindParser.parse(className, context, states: states);
    if (styles.basisFactor == null && styles.basisSize == null) return null;
    return (factor: styles.basisFactor, size: styles.basisSize);
  }

  /// Whether any direct flex child carries a `basis-*` token. Cheap pre-check
  /// (substring) so the common no-basis case skips the extent-provider wrap.
  static bool _anyChildHasBasis(List<Widget> children, BuildContext context) =>
      children.any(
        (Widget child) =>
            _factsOf(_extractChildClassName(child), context)?.mentionsBasis ??
            false,
      );

  /// Applies `basis-*` main-axis sizing to direct flex children. Each
  /// basis-bearing Wind child is wrapped in a fixed-size `SizedBox` along the
  /// flex main axis: width for a row, height for a column.
  ///
  /// A `FractionallySizedBox` cannot be used here because flex hands non-flex
  /// children an UNBOUNDED main-axis constraint, which makes a fractional box
  /// throw. Fixed `basis-[Npx]` resolves to a `SizedBox` immediately (no extent
  /// needed). Fractional `basis-1/2` is wrapped in a [WindFractionBasis] that
  /// reads the flex's own main extent from [port] at layout time (published by
  /// a [WindMainExtentProvider]); when that extent is not finite (unbounded
  /// flex), it degrades to the child's intrinsic size (passthrough). Neither
  /// path uses a `LayoutBuilder`, so the flex stays intrinsic-safe.
  static List<_Placed?> _applyMainAxisBasis(
    List<Widget> children,
    WindKept kept,
    BuildContext context, {
    required bool isColumn,
    required WindMainExtentPort port,
  }) {
    return children.indexed.map((entry) {
      final (int index, Widget child) = entry;
      final basis = _resolveChildBasis(child, context);
      if (basis == null) return null;
      // The box of the basis sizes the child, so no share goes on inside it.
      final flex = wFlexShare(context, child);
      Widget boxed() => flex == null
          ? kept.wrapped(index)
          : WindFlexTakenScope(
              owner: flex.box,
              fromFlex: true,
              child: kept.wrapped(index),
            );

      if (basis.size != null) {
        return (
          slot: SizedBox,
          build: () => SizedBox(
            key: _wrapperKey(child),
            width: isColumn ? null : basis.size,
            height: isColumn ? basis.size : null,
            child: boxed(),
          ),
        );
      }
      if (basis.factor != null) {
        port.needsProvider = true;
        return (
          slot: WindFractionBasis,
          build: () => WindFractionBasis(
            key: _wrapperKey(child),
            port: port,
            factor: basis.factor!,
            isColumn: isColumn,
            child: boxed(),
          ),
        );
      }
      return null;
    }).toList();
  }

  /// Whether a className declares an explicit cross-axis width (`w-*` including
  /// `w-full`, `size-*`, `min-w-*`, or `max-w-*`) in ANY state or breakpoint variant, so
  /// a child that controls its own width is never re-wrapped in a stretch
  /// `SizedBox`. Prefix-agnostic token scan: `hover:w-32` and `md:max-w-sm`
  /// count too, because a state-conditional width must still disable the
  /// stretch wrap (a parse without those states active would miss them).
  static bool _hasExplicitCrossWidth(String? className, BuildContext context) =>
      _factsOf(className, context)?.setsCrossWidth ?? false;

  /// Whether a column child qualifies for smart cross-axis stretch: it must be
  /// a `WDiv`, must NOT already control its cross-axis width, must NOT have a
  /// flex class that is on, and must NOT be absolute-positioned. Gaps and
  /// pre-wrapped flex widgets are filtered out by the caller before this runs.
  ///
  /// No-shrink tokens (`shrink-0`, `flex-none`) are intentionally NOT excluded:
  /// `flex-shrink` governs the MAIN axis, while stretch is a CROSS-axis concern,
  /// and CSS `align-items: stretch` does fill a `flex: none` item's cross size
  /// when it has no explicit width.
  ///
  /// `WText` has its own rule, [_stretchesText].
  ///
  /// Interaction wrappers count too. A clickable row is authored as
  /// `WAnchor(onTap: ...) > WDiv(...)` (WDiv carries no `onTap`), and a
  /// `WButton` is the canonical button surface; CSS would stretch both to the
  /// column width. So:
  /// - `WButton` is eligible, gated by its own `className` exactly like a `WDiv`
  ///   (an explicit width / active flex class / `absolute` opts it out).
  /// - `WAnchor` delegates its eligibility to its effective child: when the
  ///   child is a `WDiv`, the inner WDiv's `className` decides (a `WAnchor`
  ///   carries no `className`), so a `WAnchor > WDiv(w-32)` keeps 128px; when
  ///   the child is anything else (a `WText`, a raw widget) the wrapper is
  ///   stretched by policy: the `WAnchor` tap surface fills the column, and any
  ///   explicit width on the wrapped widget still constrains its own content.
  ///
  /// A child that wraps itself in `Expanded`/`Flexible` is never stretched: a
  /// `SizedBox(width: infinity)` around that asserts ParentDataWidget. Only a
  /// flex class that is on now does that ([wFlexIsOn]), and none does in a
  /// column that [scrolls]: an anchor is stretched there, while a direct child
  /// with an active flex class keeps the width of its content.
  static bool _shouldStretchColumnChild(
    Widget child,
    BuildContext context, {
    required bool scrolls,
  }) {
    // Non-Wind children (raw Flutter widgets) are untouched. A WAnchor has no
    // className of its own; delegate to its effective child.
    final bool leavesTheWidth = switch (child) {
      WDiv(:final className) ||
      WButton(:final className) ||
      WAnchor(
        child: WDiv(:final className),
      ) => _leavesTheWidthToItsParent(className, context),
      WAnchor() => true,
      _ => false,
    };
    if (!leavesTheWidth) return false;
    if (scrolls && child is WAnchor) return true;

    // A hidden child with a flex class is drawn bare once it shows, so a
    // stretch here would come off and mount it again.
    return switch (wFlexStatus(context, child)) {
      WindFlexStatus.on => false,
      WindFlexStatus.hidden => !_namesFlexClass(child, context),
      _ => true,
    };
  }

  /// Whether [className] sets no cross-axis width and does not leave the flow.
  static bool _leavesTheWidthToItsParent(
    String? className,
    BuildContext context,
  ) =>
      !_hasExplicitCrossWidth(className, context) &&
      !(_factsOf(className, context)?.isAbsolute ?? false);

  /// Whether the column stretches its text leaf [text], or null when the text
  /// names no alignment and [_alignsTextAway] decides.
  ///
  /// Only a text aligned away from the start: it needs the column's width to
  /// align in, where a box as narrow as its one line leaves it at the start
  /// (#392). A text aligned to the start looks the same either way, so it
  /// keeps the bare tree, which some trees read by position (a `WSpacer` next
  /// to a `WText`).
  static bool? _stretchesText(WText text, BuildContext context) {
    final String? className = wExpandThemeAliases(context, text.className);
    final WindStyle? style = text.style;
    if (!_leavesTheWidthToItsParent(className, context) ||
        (style != null && _styleHoldsWidth(style)) ||
        (wFlexIsOn(context, text) ?? false)) {
      return false;
    }

    final (:TextAlign? base, :bool away) = _textAlignIn(className, context);
    if (away) return true;

    final TextAlign? own = base ?? style?.textAlign;

    return own == null ? null : _leavesTheStart(own, context);
  }

  /// Whether this column aligns a text that names no alignment away from the
  /// start: by its own className or style, or by the alignment it inherits.
  ///
  /// Read from the className and not from the parsed style: a state that aligns
  /// the column to the start (`selected:text-left`) would hide the alignment
  /// below it and remount the text.
  bool _alignsTextAway(BuildContext context) {
    final (:TextAlign? base, :bool away) = _textAlignIn(
      wExpandThemeAliases(context, className),
      context,
    );

    return away ||
        _leavesTheStart(
          base ?? style?.textAlign ?? DefaultTextStyle.of(context).textAlign,
          context,
        );
  }

  /// The alignment [classes] sets with no prefix, the last one winning as in
  /// the text parser, and whether one behind a state or a breakpoint leaves
  /// the start. The latter counts while its prefix is off too, so switching
  /// it never changes the tree.
  static ({TextAlign? base, bool away}) _textAlignIn(
    String? classes,
    BuildContext context,
  ) {
    if (classes == null) return (base: null, away: false);
    final WindClassFacts facts = WindClassFacts.of(classes);

    return (
      base: facts.textAlign,
      away:
          facts.prefixedTextAligns?.any(
            (TextAlign align) => _leavesTheStart(align, context),
          ) ??
          false,
    );
  }

  /// Whether a `style` carries a limit, as `mentionsLimit` says of a className.
  static bool _styleLimits(WindStyle? style) =>
      style?.constraints != null ||
      style?.minWidthFraction != null ||
      style?.maxWidthFraction != null;

  /// Whether a `style` sets the width or the position that
  /// [_leavesTheWidthToItsParent] reads from a className.
  static bool _styleHoldsWidth(WindStyle style) {
    final BoxConstraints? limits = style.constraints;

    return style.width != null ||
        style.widthFactor != null ||
        (limits != null && (limits.minWidth > 0 || limits.hasBoundedWidth)) ||
        style.minWidthFraction != null ||
        style.maxWidthFraction != null ||
        style.positionType == WindPositionType.absolute;
  }

  /// Whether [align] moves a line off the start edge of a wider box.
  static bool _leavesTheStart(TextAlign? align, BuildContext context) {
    bool rtl() => Directionality.maybeOf(context) == TextDirection.rtl;

    return switch (align) {
      null || TextAlign.start => false,
      TextAlign.left => rtl(),
      TextAlign.right => !rtl(),
      TextAlign.center || TextAlign.end || TextAlign.justify => true,
    };
  }

  /// Whether a flex class of [child], whose classes are [className], is on.
  ///
  /// A widget [wFlexIsOn] cannot ask (one of the app with a `className`) counts
  /// as on for a flex class under any prefix: it may wrap itself, and a second
  /// wrapper around it throws "Incorrect use of ParentDataWidget".
  static bool _flexIsOn(Widget child, String className, BuildContext context) =>
      wFlexIsOn(context, child) ??
      _factsOf(className, context)!.selfWrapsInFlex;

  /// Whether [child] may put a flex wrapper on itself that the row cannot see:
  /// a widget of the app, a `Builder`, a `Spacer`.
  ///
  /// A widget that is a render box itself has none, and a `Flexible` is one.
  static bool _cannotBeAsked(Widget child, BuildContext context) =>
      child is! RenderObjectWidget &&
      child is! Flexible &&
      wFlexStatus(context, child) == null;

  /// Whether [child] is left to its own flex wrapper, bare `w-full` or not.
  ///
  /// A `WInput` is, for a flex class that is off too: the row's `Expanded`
  /// would come and go with the class and mount the field, and what was typed
  /// into it, again. A `WButton` never is, on or off: it has no wrapper of its
  /// own to be left to.
  static bool _flexesItself(
    Widget child,
    String className,
    BuildContext context,
  ) => switch (child) {
    WButton() => false,
    WInput() => _factsOf(className, context)!.selfWrapsInFlex,
    _ => _flexIsOn(child, className, context),
  };

  /// Whether [className] carries a bare (unprefixed) `w-full` token.
  ///
  /// Used by the Row composer to treat a `w-full` child as flex-1 (`Expanded`)
  /// instead of an infinite-width `SizedBox` that would assert on the Row's
  /// unbounded main axis. A prefixed `md:w-full` is deliberately excluded: it is
  /// conditional, so wrapping it in `Expanded` unconditionally would break the
  /// responsive intent at breakpoints where it does not apply.
  static bool _hasBareFullWidth(String? className, BuildContext context) =>
      _factsOf(className, context)?.hasBareFullWidth ?? false;

  /// Whether [className] carries a bare (unprefixed) `absolute` token.
  static bool _hasBareAbsolute(String? className, BuildContext context) =>
      _factsOf(className, context)?.hasBareAbsolute ?? false;

  /// Whether a later class gives [child] a fixed width over its bare `w-full`
  /// (`w-full md:w-32` from `md` on), which a share of the row would override.
  ///
  /// The row cannot see every state of a child (a disabled button, a hover, a
  /// `selected` on an anchor around it), so the width counts only while no
  /// state the className names can fill: `w-full w-32 disabled:w-full` would
  /// be infinite outside the share. Turning on the states of one fraction at a
  /// time finds each of them: a class that is the last active one among more
  /// states is also the last with its own alone.
  static bool _setsFixedWidth(Widget child, BuildContext context) {
    final String className = _extractChildClassName(child)!;
    final Set<String>? states = _extractChildStates(child);
    bool fixedWith(Set<String>? states) =>
        WindParser.parse(className, context, states: states).width != null;

    return fixedWith(states) &&
        _factsOf(className, context)!.stateWidthFractions.every(
          (Set<String> prefixes) => fixedWith({...?states, ...prefixes}),
        );
  }

  /// Whether [child] takes a share of the row's free space.
  ///
  /// Narrower than [_flexIsOn]: the shrink-only tokens (`shrink`,
  /// `flex-shrink`, `flex-initial` = CSS `flex: 0 1 auto`) and `flex-loose-N`
  /// self-wrap in a `Flexible` that caps them but never grows them, so they
  /// leave the free space to a sibling. `flex-auto` (CSS `flex: 1 1 auto`) does
  /// grow and counts.
  ///
  /// A bare `w-full` with no flex class counts too, because the Row composer
  /// above turns exactly that child into an `Expanded`. Leaving it out would
  /// starve it at half the row while `flex-1` took the whole remainder, and the
  /// two are documented as equivalent on a row child.
  ///
  /// The answer governs the WHOLE row, so the token has to be unprefixed and
  /// on: a claim by one that is off (`flex-1 md:hidden` from `md` on) would
  /// strip the shrink wrap off every sibling where nothing grows. A prefixed
  /// `md:flex-1` does not claim even while it is on, exactly as
  /// [_hasBareFullWidth] ignores `md:w-full`: it keeps the equal split with its
  /// siblings, who never asked to lose their shrink protection.
  ///
  /// With [readsText] an unprefixed token claims while it is off too, so the
  /// answer is the same at every breakpoint. An anchor is asked all the same:
  /// it has no class of its own, so its text never claimed.
  static bool _claimsGrowShare(
    Widget child,
    BuildContext context, {
    required bool readsText,
  }) {
    if (child is Expanded || child is Flexible) return true;

    final String? className = _claimClassName(child);
    if (className == null || className.isEmpty) return false;

    final WindClassFacts facts = _factsOf(className, context)!;
    if (facts.growsUnprefixed) {
      return (readsText && child is! WAnchor) ||
          _flexIsOn(child, className, context);
    }

    // An anchor carries no width of its own for the `w-full` rule. Beside a
    // flex class (`md:flex-1 w-full`) it claims nothing, on or off, so the
    // siblings are wrapped the same on both sides of the breakpoint.
    return facts.hasBareFullWidth &&
        !facts.selfWrapsInFlex &&
        child is! WAnchor &&
        !_setsFixedWidth(child, context);
  }

  /// Whether the claim of [child] on its row can end.
  static bool _claimMayEnd(Widget child, BuildContext context) {
    final WindClassFacts? facts = _factsOf(_claimClassName(child), context);
    if (facts == null) return false;

    return facts.selfWrapsInFlex
        ? facts.growsUnprefixed && facts.switchesFlex
        : facts.hasBareFullWidth && facts.hasFixedWidth;
  }

  /// The className by which [child] claims a share of its row.
  static String? _claimClassName(Widget child) => switch (child) {
    WAnchor(child: WDiv(:final className) || WText(:final className)) =>
      className,
    WAnchor() => null,
    _ => _extractChildClassName(child),
  };

  /// The explicit `style` of [child], read where [_claimClassName] reads.
  static WindStyle? _claimStyle(Widget child) => switch (child) {
    WAnchor(child: WDiv(:final style) || WText(:final style)) => style,
    WAnchor() => null,
    _ => _extractChildStyle(child),
  };

  /// The explicit `states` of [child], with those of the `WDiv` or `WText`
  /// inside a `WAnchor`.
  static Set<String>? _claimStates(Widget child) => switch (child) {
    WAnchor(
      :final states,
      child: WDiv(states: final own) || WText(states: final own),
    ) =>
      {...?states, ...?own},
    _ => _extractChildStates(child),
  };

  /// Extracts `className` from any Wind widget via dynamic access.
  static String? _extractChildClassName(Widget child) {
    if (child is WDiv) return child.className;
    if (child is WText) return child.className;
    if (MissingGetters.className.contains(child.runtimeType)) return null;
    try {
      final dynamic windChild = child;
      final Object? className = windChild.className;
      return className is String ? className : null;
    } on NoSuchMethodError {
      MissingGetters.className.add(child.runtimeType);

      return null;
    }
  }

  /// Extracts the explicit base [WindStyle] from any Wind widget via dynamic
  /// access; a widget whose `style` is another type (a `TextStyle`) yields null.
  static WindStyle? _extractChildStyle(Widget child) {
    if (MissingGetters.style.contains(child.runtimeType)) return null;
    try {
      final dynamic windChild = child;
      final Object? style = windChild.style;
      return style is WindStyle ? style : null;
    } on NoSuchMethodError {
      MissingGetters.style.add(child.runtimeType);

      return null;
    }
  }

  /// Extracts `states` from any Wind widget via dynamic access.
  static Set<String>? _extractChildStates(Widget child) {
    if (MissingGetters.states.contains(child.runtimeType)) return null;
    try {
      final dynamic windChild = child;
      final Object? states = windChild.states;
      return states is Set<String> ? states : null;
    } on NoSuchMethodError {
      MissingGetters.states.add(child.runtimeType);

      return null;
    }
  }

  /// Cheap pre-check: does this className contain an `order-` token? Avoids
  /// the full `WindParser.parse` round-trip for the common case where no
  /// children opt into `order-*`.
  static bool _classNameMentionsOrder(
    String? className,
    BuildContext context,
  ) => _factsOf(className, context)?.mentionsOrder ?? false;

  /// Single-pass resolution: returns the child list, stable-sorted by any
  /// `order-*` class on its children. Each child's className is parsed at
  /// most once, and children whose className doesn't mention `order-` skip
  /// `WindParser.parse` entirely. Preserves original insertion order among
  /// equal-order children.
  static List<Widget> _applyChildOrder(
    List<Widget> children, {
    required BuildContext context,
  }) {
    final orders = List<int>.filled(children.length, 0);
    bool anyHasOrder = false;

    for (var i = 0; i < children.length; i++) {
      final child = children[i];
      final className = _extractChildClassName(child);
      if (!_classNameMentionsOrder(className, context)) continue;
      final states = _extractChildStates(child);
      final styles = WindParser.parse(className!, context, states: states);
      final order = styles.order ?? 0;
      if (order != 0) {
        anyHasOrder = true;
        orders[i] = order;
      }
    }

    if (!anyHasOrder) return children;

    final indexed = <({int order, int index, Widget child})>[];
    for (var i = 0; i < children.length; i++) {
      indexed.add((order: orders[i], index: i, child: children[i]));
    }
    indexed.sort((a, b) {
      final byOrder = a.order.compareTo(b.order);
      return byOrder != 0 ? byOrder : a.index.compareTo(b.index);
    });
    return indexed.map((e) => e.child).toList();
  }

  /// The corner radii of [decoration]'s padding box: each outer radius less
  /// the border widths on either side of that corner, floored at zero (CSS's
  /// inner border radius).
  ///
  /// Null when there is nothing to clip inside: no border, a zero border, or
  /// square corners. On a square box the outer clip already matches the
  /// padding box's straight edges, since `Container` insets its child by the
  /// border widths.
  static BorderRadius? _paddingBoxRadius(
    BoxDecoration? decoration,
    TextDirection textDirection,
  ) {
    final BoxBorder? border = decoration?.border;
    final BorderRadius? radius = decoration?.borderRadius?.resolve(
      textDirection,
    );
    if (border == null || radius == null || radius == BorderRadius.zero) {
      return null;
    }

    final EdgeInsets widths = border.dimensions.resolve(textDirection);
    if (widths == EdgeInsets.zero) return null;

    Radius shrink(Radius corner, double horizontal, double vertical) =>
        Radius.elliptical(
          (corner.x - horizontal).clamp(0.0, double.infinity),
          (corner.y - vertical).clamp(0.0, double.infinity),
        );

    return BorderRadius.only(
      topLeft: shrink(radius.topLeft, widths.left, widths.top),
      topRight: shrink(radius.topRight, widths.right, widths.top),
      bottomLeft: shrink(radius.bottomLeft, widths.left, widths.bottom),
      bottomRight: shrink(radius.bottomRight, widths.right, widths.bottom),
    );
  }

  /// Checks if a child widget resolves to `absolute` positioning
  /// by parsing its className through WindParser (context-aware).
  static bool _isAbsolutePositioned(Widget child, BuildContext context) =>
      _resolveChildStyles(child, context)?.positionType ==
      WindPositionType.absolute;

  /// The style of [child] as this div can see it, by its className and its
  /// explicit `states`; null for a child with no className.
  static WindStyle? _resolveChildStyles(Widget child, BuildContext context) {
    final className = _extractChildClassName(child);
    if (className == null || className.isEmpty) return null;

    return WindParser.parse(
      className,
      context,
      states: _extractChildStates(child),
    );
  }

  static BoxConstraints _loosened(BoxConstraints constraints) =>
      constraints.loosen();

  /// Wraps an absolute-positioned child in a [Positioned] widget
  /// by parsing the child's className for offset values.
  ///
  /// A percentage offset (`left-[50%]`) resolves against the `Stack`'s own
  /// size, the `relative` box CSS measures it against, which is only known
  /// once the stack has laid out its in-flow children. The child fills the
  /// stack and places itself inside it as `Stack` would, so no
  /// `LayoutBuilder` is needed and the offset never meets an unbounded axis.
  /// [stackAlignment] is the alignment of the `Stack` it goes in.
  Widget _buildPositionedChild(
    Widget child,
    BuildContext context,
    AlignmentGeometry stackAlignment,
  ) {
    final childClassName = _extractChildClassName(child);
    final childStates = _extractChildStates(child);
    final childStyles = childClassName != null
        ? WindParser.parse(childClassName, context, states: childStates)
        : const WindStyle();
    final WDiv? box = child is WDiv ? child : null;
    final WindClassFacts? facts = childClassName == null
        ? null
        : WindClassFacts.of(wExpandThemeAliases(context, childClassName)!);
    // Decided from the text too, so `md:left-[50%]` keeps one wrapper on
    // both sides of the breakpoint instead of remounting the child.
    if (childStyles.hasPositionFraction ||
        box?.leftFraction != null ||
        box?.topFraction != null ||
        (facts != null && (facts.hasPercentInset || facts.hasPlacement))) {
      return Positioned.fill(
        key: _wrapperKey(child),
        child: CustomSingleChildLayout(
          delegate: _PercentInsetDelegate(
            styles: childStyles,
            leftFraction: box?.leftFraction,
            topFraction: box?.topFraction,
            alignment: stackAlignment,
            textDirection: Directionality.maybeOf(context) ?? TextDirection.ltr,
          ),
          child: child,
        ),
      );
    }
    // With no offset the stack takes it for an in-flow child and would stretch
    // it to the box; its own size is what CSS gives it. The wrapper is there
    // with an offset too, so `lg:top-2` does not remount the child.
    final bool hasOffset =
        childStyles.positionTop != null ||
        childStyles.positionRight != null ||
        childStyles.positionBottom != null ||
        childStyles.positionLeft != null;
    return Positioned(
      key: _wrapperKey(child),
      top: childStyles.positionTop,
      right: childStyles.positionRight,
      bottom: childStyles.positionBottom,
      left: childStyles.positionLeft,
      child: ConstraintsTransformBox(
        alignment: stackAlignment,
        constraintsTransform: hasOffset
            ? ConstraintsTransformBox.unmodified
            : _loosened,
        child: child,
      ),
    );
  }

  /// Builds a Grid layout using Wrap for flexible item heights.
  ///
  /// Unlike CSS Grid which allows variable heights, Flutter's GridView forces
  /// equal heights. We use Wrap + LayoutBuilder to achieve Tailwind-like
  /// behavior where each item has intrinsic height.
  ///
  /// When overflow-x-scroll is set, we use Row instead of Wrap to allow
  /// horizontal scrolling with intrinsic child widths.
  Widget _buildGridStructure(
    WindStyle styles,
    WindLogger? logger,
    BuildContext context,
  ) {
    // Clamp to >= 1: `grid-cols-0` (the parser regex allows 0) would divide by
    // zero in the Wrap itemWidth and never advance the items-stretch row loop
    // (`start += cols`), hanging the build. One column is the safe floor.
    // `place-items-*` around a single child is the centring idiom, and half of
    // a two-column row is not its middle.
    final placeItems = styles.contentAlignment;
    final rawCols =
        styles.gridCols ??
        (placeItems != null && children!.length == 1 ? 1 : 2);
    final cols = rawCols < 1 ? 1 : rawCols;
    // The parser drops a negative space class here; only a `style` can still
    // bring a negative gap, which a grid cannot draw.
    final gapX = math.max<double>(styles.gapX ?? 0, 0);
    final gapY = math.max<double>(styles.gapY ?? 0, 0);

    // Check if horizontal scroll is enabled - use Row for horizontal layout
    final hasHorizontalScroll =
        styles.overflowX == WindOverflow.scroll ||
        styles.overflowX == WindOverflow.auto;

    if (hasHorizontalScroll) {
      logger?.setCoreWidget(
        "Row-Grid(cols: $cols, children: [${children!.length}])",
      );

      // Use Row for horizontal scrollable grid - children keep intrinsic width
      final gappedChildren = <Widget>[];
      for (var i = 0; i < children!.length; i++) {
        gappedChildren.add(children![i]);
        if (i < children!.length - 1) {
          gappedChildren.add(SizedBox(width: gapX));
        }
      }

      return Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: gappedChildren,
      );
    }

    final spans = _resolveColSpans(cols, context);

    // `items-stretch` opts into equal-height rows (CSS Grid's default
    // `align-items: stretch`). The default Wrap path sizes each cell to its own
    // content, so a taller cell leaves its row ragged. Build a Column of
    // equal-height rows instead, so every cell in a row matches the tallest.
    if (styles.crossAxisAlignment == CrossAxisAlignment.stretch) {
      return _buildStretchGrid(
        cols,
        gapX,
        gapY,
        spans,
        _resolveKeptHeights(context),
        logger,
      );
    }

    logger?.setCoreWidget(
      "Wrap-Grid(cols: $cols, children: [${children!.length}])",
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        // Calculate item width based on available space and columns
        final totalGapWidth = gapX * (cols - 1);
        final double availableWidth;
        if (constraints.maxWidth.isFinite) {
          availableWidth = constraints.maxWidth;
        } else {
          availableWidth = MediaQuery.sizeOf(context).width;
          WindPerfCounters.recordInheritedRead(
            WindInheritedRead.mediaQuerySize,
          );
        }
        final itemWidth = (availableWidth - totalGapWidth) / cols;

        final grid = Wrap(
          spacing: gapX,
          runSpacing: gapY,
          // The vertical half, which no text direction changes.
          crossAxisAlignment: switch (placeItems
              ?.resolve(TextDirection.ltr)
              .y) {
            0 => WrapCrossAlignment.center,
            final double y when y > 0 => WrapCrossAlignment.end,
            _ => WrapCrossAlignment.start,
          },
          children: [
            for (var i = 0; i < children!.length; i++)
              SizedBox(
                key: _wrapperKey(children![i]),
                width: _spanWidth(
                  spans?[i] ?? 1,
                  cols,
                  itemWidth,
                  gapX,
                  availableWidth,
                ),
                // Only as tall as the item: the Wrap places it in the row.
                child: placeItems == null
                    ? children![i]
                    : Align(
                        alignment: placeItems,
                        heightFactor: 1,
                        child: children![i],
                      ),
              ),
          ],
        );
        if (placeItems == null) return grid;

        // The alignment around the grid loosens its width, and a Wrap whose
        // rows are all short would shrink and be moved off its columns.
        return SizedBox(width: availableWidth, child: grid);
      },
    );
  }

  /// Resolves each child's `col-span-*` for a grid of [cols] columns, clamped
  /// to 1..[cols] (`col-span-full` is [WindStyle.gridColSpanFull], so it caps
  /// at [cols]). Null when no child asks for a span, so a plain grid pays no
  /// parse. Only a child whose className mentions `col-span-`, once the theme
  /// aliases are expanded, is parsed, with the build [context] so
  /// `md:col-span-2` resolves by breakpoint and an ancestor anchor's
  /// `hover`, `focus` and `disabled` flags apply, as they do to the child. The
  /// child's explicit `style` is the base, so it can carry a span of its own
  /// and a literal `col-span-*` class still overrides it, as in [build]; a
  /// child that exposes neither keeps one column.
  ///
  /// The anchor's custom states are merged into the child's own, because
  /// [WindContext.build] reads only the three flags. A child with `hover:` or
  /// `focus:` classes wraps its own anchor, whose state the grid cannot see, so
  /// a span that depends on it is not supported.
  List<int>? _resolveColSpans(int cols, BuildContext context) {
    // A grid styled through an explicit `style` needs no theme, so a missing
    // one means no aliases rather than an error.
    final WindThemeData? theme = WindTheme.maybeDataOf(context);
    final Set<String>? inheritedStates = WindAnchorStateProvider.restingOf(
      context,
    )?.customStates;
    List<int>? spans;
    for (var i = 0; i < children!.length; i++) {
      final className = _extractChildClassName(children![i]);
      final baseStyle = _extractChildStyle(children![i]);
      int? colSpan = baseStyle?.gridColSpan;
      if (className != null &&
          WindClassFacts.of(
            theme == null
                ? className
                : WindParser.expandedClassName(className, theme),
          ).mentionsColSpan) {
        colSpan = WindParser.parse(
          className,
          context,
          baseStyle: baseStyle,
          states: {...?_extractChildStates(children![i]), ...?inheritedStates},
        ).gridColSpan;
      }
      if (colSpan == null) continue;
      spans ??= List<int>.filled(children!.length, 1);
      spans[i] = colSpan.clamp(1, cols);
    }
    return spans;
  }

  /// Which cells of an `items-stretch` grid have a height of their own (`h-10`,
  /// `size-8`, `h-screen`), which CSS does not stretch; null when none does.
  /// A cell that places itself with `self-start`, `self-center` or `self-end`
  /// is not listed, since its own wrapper takes the row's height and aligns it
  /// there. A share of the row (`h-full`) is no height of its own.
  ///
  /// The `className`, `style` and `states` are read from the `WDiv` or `WText`
  /// inside a `WAnchor` where the cell is one.
  List<bool>? _resolveKeptHeights(BuildContext context) {
    final Set<String>? inheritedStates = WindAnchorStateProvider.restingOf(
      context,
    )?.customStates;
    List<bool>? kept;
    for (var i = 0; i < children!.length; i++) {
      final className = _claimClassName(children![i]);
      final baseStyle = _claimStyle(children![i]);
      WindStyle? style = baseStyle;
      if (_factsOf(className, context)?.mentionsHeight ?? false) {
        style = WindParser.parse(
          className!,
          context,
          baseStyle: baseStyle,
          states: {...?_claimStates(children![i]), ...?inheritedStates},
        );
      }
      if (style?.height == null) continue;
      if (style!.alignSelf
          case WindSelfPlacement.start ||
              WindSelfPlacement.center ||
              WindSelfPlacement.end) {
        continue;
      }
      kept ??= List<bool>.filled(children!.length, false);
      kept[i] = true;
    }
    return kept;
  }

  /// Width of a cell spanning [span] of [cols] columns. A full-row span takes
  /// [availableWidth] exactly: rebuilding it from `cols * itemWidth + gaps`
  /// could land a hair over and make the Wrap push the cell onto its own line,
  /// and it stays the row when the gaps are wider than the row. A grid narrower
  /// than its gaps has no column width ([itemWidth] is not positive), so every
  /// other cell collapses to zero, as `WindEqualHeightRow` does, rather than
  /// keeping its natural width.
  static double _spanWidth(
    int span,
    int cols,
    double itemWidth,
    double gapX,
    double availableWidth,
  ) {
    if (span >= cols) return availableWidth;
    if (itemWidth <= 0) return 0;
    return span * itemWidth + (span - 1) * gapX;
  }

  /// Builds an equal-height grid (`grid ... items-stretch`).
  ///
  /// A `Column` of [WindEqualHeightRow]s, up to `cols` columns per row. Each
  /// row lays its cells out for real (a loose-height pass to measure the
  /// tallest, a re-layout to at least that height, then one to at least the
  /// settled height) and gives each its `spans` of the column grid, so every
  /// cell, and its box, matches the row's tallest. A cell of [keptHeights]
  /// stays as tall as it is. Rows pack greedily: a cell whose span does not fit
  /// the remaining columns starts the next row, as `Wrap` does. A short row keeps
  /// its columns aligned through `columns`, with no blank padding cells.
  ///
  /// Because the row uses real layout rather than the intrinsic protocol, cells
  /// whose content is a `flex flex-col`, or that use `h-full` / `basis-*`,
  /// stretch correctly instead of asserting `LayoutBuilder does not support
  /// returning intrinsic dimensions` (#139). None of those three carries a
  /// `LayoutBuilder` any more, so they would survive the intrinsic protocol
  /// too; real layout is still the cheaper path and is what this builds.
  Widget _buildStretchGrid(
    int cols,
    double gapX,
    double gapY,
    List<int>? spans,
    List<bool>? keptHeights,
    WindLogger? logger,
  ) {
    logger?.setCoreWidget(
      "Column-Grid(items-stretch, cols: $cols, children: [${children!.length}])",
    );

    final items = children!;
    final rows = <Widget>[];

    var start = 0;
    while (start < items.length) {
      // Spans are clamped to `cols`, so the first cell always fits and every
      // row advances.
      var end = start;
      var used = 0;
      while (end < items.length && used + (spans?[end] ?? 1) <= cols) {
        used += spans?[end] ?? 1;
        end++;
      }
      final rowChildren = items.sublist(start, end);
      final rowSpans = spans?.sublist(start, end);
      final rowKeeps = keptHeights?.sublist(start, end);
      start = end;

      if (rows.isNotEmpty && gapY > 0) {
        rows.add(SizedBox(height: gapY));
      }
      // WindEqualHeightRow measures each cell with a real (loose-height) layout
      // and re-lays it to the row max, instead of the intrinsic query
      // IntrinsicHeight would run. That kept a `flex flex-col` cell clear of the
      // "LayoutBuilder does not support returning intrinsic dimensions" assert
      // (#139) back when it carried one, and every pass gives a MIN height, never
      // a tight one, so it leaves no residual RenderFlex overflow (#141).
      rows.add(
        WindEqualHeightRow(
          spacing: gapX,
          columns: cols,
          spans: rowSpans,
          keepsHeight: rowKeeps,
          children: rowChildren,
        ),
      );
    }

    return WindStretchGridScope(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: rows,
      ),
    );
  }

  /// Builds a Wrap layout.
  Widget _buildWrapStructure(WindStyle styles, WindLogger? logger) {
    logger?.setCoreWidget("Wrap(children: [${children!.length}])");

    return Wrap(
      direction: styles.flexDirection ?? Axis.horizontal,
      alignment: _translateMainAxisToWrap(styles.mainAxisAlignment),
      crossAxisAlignment: _translateCrossAxisToWrap(styles.crossAxisAlignment),
      runAlignment: styles.runAlignment ?? WrapAlignment.start,
      spacing: math.max<double>(styles.gapX ?? 0, 0),
      runSpacing: math.max<double>(styles.gapY ?? 0, 0),
      children: children!,
    );
  }

  /// Builds a standard Block layout (`Column` or Single Widget).
  Widget _buildBlockStructure(
    WindStyle styles,
    WindLogger? logger,
    BuildContext context,
  ) {
    // Optimization: Don't wrap a single unkeyed child at all.
    if (children!.length == 1 && children!.first.key == null) {
      logger?.setCoreWidget("child: ${children!.first}");
      return children!.first;
    }

    logger?.setCoreWidget(
      children!.length == 1
          ? "child: ${children!.first}"
          : "Column(children: [${children!.length}])",
    );
    final MainAxisSize mainAxisSize = styles.mainAxisSize ?? MainAxisSize.min;
    final CrossAxisAlignment crossAxisAlignment =
        styles.crossAxisAlignment ?? CrossAxisAlignment.start;
    final double gapY = styles.gapY ?? 0;
    final _Overlap? overlap = _mayOverlap(styles, context)
        ? (size: math.max(-gapY, 0), hidden: _hiddenIndices(children!, context))
        : null;

    return _BlockChildren(
      children: children!,
      column: (List<Widget> items) => overlap == null
          ? Column(
              mainAxisSize: mainAxisSize,
              crossAxisAlignment: crossAxisAlignment,
              // Gaps for space-y-* classes
              children: _buildGappedChildren(
                children: items,
                direction: Axis.vertical,
                gapX: null,
                gapY: styles.gapY,
              ),
            )
          : WindFlexColumn(
              autoTopMargins: const {},
              growsNaturally: false,
              mainAxisAlignment: MainAxisAlignment.start,
              mainAxisSize: mainAxisSize,
              crossAxisAlignment: crossAxisAlignment,
              spacing: math.max(gapY, 0),
              overlap: overlap.size,
              hidden: overlap.hidden,
              children: items,
            ),
    );
  }

  /// The box `Container` would build, composed from its primitives directly.
  ///
  /// `Container` is a `StatelessWidget` whose `build` only stacks these same
  /// primitives, so on the hottest path in Wind it cost one extra element per
  /// decorated div. The order and the three behaviours below follow
  /// `Container.build` (`widgets/container.dart`) so the geometry is
  /// identical; `test/widgets/w_div/sizing_test.dart` pins it.
  ///
  /// 1. A null child under loose constraints expands to fill a bounded
  ///    parent and collapses on an unbounded axis (`LimitedBox`).
  /// 2. The padding is inset by the decoration's own padding, the border
  ///    widths, so content never sits under the stroke.
  /// 3. [width] and [height] tighten [constraints] rather than replace them,
  ///    which is what lets `w-full` be clamped by `max-w-*`.
  ///
  /// A zero padding is skipped where `Container` would emit it, except the one a
  /// border of width 0 stands for: it neither moves nor resizes anything.
  /// [keepZeroPadding] keeps it for a className
  /// some state of which pads or borders the box, so the state change does not
  /// add or drop the `Padding` (see [WindStateShape]).
  Widget _buildBox({
    required Widget? child,
    required double? width,
    required double? height,
    required BoxConstraints? constraints,
    required BoxDecoration? decoration,
    required EdgeInsetsGeometry? padding,
    required AlignmentGeometry? alignment,
    required WindLogger? logger,
    bool keepZeroPadding = false,
  }) {
    final BoxConstraints? effectiveConstraints =
        (width != null || height != null)
        ? constraints?.tighten(width: width, height: height) ??
              BoxConstraints.tightFor(width: width, height: height)
        : constraints;

    Widget? current = child;
    if (child == null &&
        (effectiveConstraints == null || !effectiveConstraints.isTight)) {
      WindPerfCounters.recordWrapperEmission('LimitedBox');
      WindPerfCounters.recordWrapperEmission('ConstrainedBox');
      current = LimitedBox(
        maxWidth: 0.0,
        maxHeight: 0.0,
        child: ConstrainedBox(constraints: const BoxConstraints.expand()),
      );
    } else if (alignment != null) {
      logger?.wrapWith("Align", "$alignment");
      WindPerfCounters.recordWrapperEmission('Align');
      current = Align(alignment: alignment, child: current);
    }

    final EdgeInsetsGeometry? effectivePadding = switch ((
      padding,
      decoration?.padding,
    )) {
      (null, final EdgeInsetsGeometry? inset) => inset,
      (final EdgeInsetsGeometry? own, null) => own,
      (final EdgeInsetsGeometry own, final EdgeInsetsGeometry inset) => own.add(
        inset,
      ),
    };
    // A border of width 0 (`md:border-0`) keeps its zero padding, so the
    // child stays mounted while the border goes and comes.
    if (keepZeroPadding ||
        decoration?.border != null ||
        (effectivePadding != null && effectivePadding != EdgeInsets.zero)) {
      logger?.wrapWith("Padding", "$effectivePadding");
      WindPerfCounters.recordWrapperEmission('Padding');
      current = Padding(
        padding: effectivePadding ?? EdgeInsets.zero,
        child: current,
      );
    }

    if (decoration != null) {
      logger?.wrapWith("DecoratedBox", "decoration/shadow");
      WindPerfCounters.recordWrapperEmission('DecoratedBox');
      current = DecoratedBox(decoration: decoration, child: current);
    }

    if (effectiveConstraints != null) {
      logger?.wrapWith("ConstrainedBox", "$effectiveConstraints");
      WindPerfCounters.recordWrapperEmission('ConstrainedBox');
      current = ConstrainedBox(
        constraints: effectiveConstraints,
        child: current,
      );
    }

    // Non-null by construction: a null child without a tight constraint took
    // the `LimitedBox`, and a tight constraint is non-null and wrapped above.
    return current!;
  }

  /// **The Composition Pipeline**
  ///
  /// Wraps the core content with styling widgets.
  /// The order of execution is critical: **Inner Styles -> Outer Layout**.
  ///
  /// A percentage padding (`p-[10%]`) or limit (`max-w-[50%]`) needs the
  /// containing block's size, so only then are the box layers built under a
  /// `LayoutBuilder`. It sits outside the margin, where the incoming
  /// constraints are the containing block's. An unbounded width (a `Row`
  /// child, a horizontal scroll) resolves against the screen width, as `grid`
  /// does.
  Widget _buildCompositionPipeline({
    required WindStyle styles,
    required Widget? content,
    required WindLogger? logger,
    required BuildContext context,
    double? focusLift,
    WindStateShape? shape,
  }) {
    Widget? widgetToBuild;
    final bool percentPadding = wNeedsPercentPadding(
      context,
      className: className,
      styles: styles,
    );
    final bool percentLimits = wNeedsPercentLimits(
      context,
      className: className,
      styles: styles,
      base: style,
    );
    if (percentPadding || percentLimits) {
      widgetToBuild = wPercentLayout(
        styles: styles,
        logger: logger,
        builder:
            (
              BuildContext context,
              WindStyle resolved,
              WindLogger? layoutLogger,
            ) =>
                _buildBoxLayers(
                  styles: resolved,
                  content: content,
                  logger: layoutLogger,
                  context: context,
                  focusLift: focusLift,
                  shape: shape,
                  holdPadding: percentPadding,
                  holdLimits: percentLimits,
                ) ??
                const SizedBox.shrink(),
      );
    } else {
      widgetToBuild = _buildBoxLayers(
        styles: styles,
        content: content,
        logger: logger,
        context: context,
        focusLift: focusLift,
        shape: shape,
      );
    }

    // 3. OUTER LAYER: Layout Instructions
    // ---------------------------------------------------------

    // Apply self placement (`self-*`, `justify-self-*`, `place-self-*`).
    if (styles.alignSelf != null || styles.justifySelf != null) {
      widgetToBuild = wPlaceSelf(
        context,
        owner: this,
        styles: styles,
        child: widgetToBuild ?? const SizedBox.shrink(),
        logger: logger,
      );
    }

    // Apply mx-auto (horizontal centering like Tailwind)
    if (styles.marginXAuto) {
      logger?.wrapWith("Align", "horizontal center (mx-auto)");
      WindPerfCounters.recordWrapperEmission('Align');
      widgetToBuild = Align(
        alignment: Alignment.topCenter,
        child: widgetToBuild,
      );
    }

    return widgetToBuild ?? const SizedBox.shrink();
  }

  /// The box layers of the pipeline, from the decoration out to the margin:
  /// everything the padding reaches, so a percentage padding resolved into
  /// [styles] reaches all of it.
  ///
  /// With a [shape], each layer some state of the className emits is emitted
  /// at every state with a no-op value while that state is off, so a state
  /// change keeps the depth of the tree (#389). The layers keyed to the
  /// layout (the overflow clip and scroll, the fractional sizes, `place-items`)
  /// still follow the live style.
  ///
  /// [holdPadding] keeps the padding layer at zero for a percentage that
  /// resolves to 0 at some widths, and [holdLimits] the constraint layers for a
  /// percentage limit that is off (see [wPercentLayout]).
  Widget? _buildBoxLayers({
    required WindStyle styles,
    required Widget? content,
    required WindLogger? logger,
    required BuildContext context,
    double? focusLift,
    WindStateShape? shape,
    bool holdPadding = false,
    bool holdLimits = false,
  }) {
    Widget? widgetToBuild = content;

    // Check if we have overflow behavior that needs special handling
    final bool hasOverflowClip = styles.clipBehavior == Clip.hardEdge;
    final bool hasOverflowScroll =
        styles.overflow == WindOverflow.scroll ||
        styles.overflow == WindOverflow.auto ||
        styles.overflowX == WindOverflow.scroll ||
        styles.overflowX == WindOverflow.auto ||
        styles.overflowY == WindOverflow.scroll ||
        styles.overflowY == WindOverflow.auto;
    final bool hasOverflow = hasOverflowClip || hasOverflowScroll;

    // 1. INNER LAYER: Box Model & Decoration
    // ---------------------------------------------------------

    // Determine constraints (combining direct width/height with box
    // constraints): the limits cut the size (`w-96 max-w-10`).
    final BoxConstraints limits = styles.constraints ?? const BoxConstraints();
    final double? width = styles.width?.clamp(limits.minWidth, limits.maxWidth);
    final double? height = styles.height?.clamp(
      limits.minHeight,
      limits.maxHeight,
    );
    BoxConstraints? constraints = width != null || height != null
        ? limits.tighten(width: width, height: height)
        : styles.constraints;

    // A partial fraction and a limit resolve as in CSS, the share first, which
    // only the box that takes the share can do: the limits of that axis go to
    // it and to nothing inside. Decided by the text, so a prefixed limit that
    // comes or goes keeps the tree.
    final bool sharesWidth =
        styles.widthFactor != null && styles.widthFactor != 1.0;
    final bool sharesHeight =
        styles.heightFactor != null && styles.heightFactor != 1.0;
    final bool limitedShare =
        (sharesWidth || sharesHeight) &&
        (holdLimits ||
            styles.constraints != null ||
            (_factsOf(className, context)?.mentionsLimit ?? false));
    if (limitedShare && constraints != null) {
      if (sharesWidth) {
        constraints = constraints.copyWith(
          minWidth: 0,
          maxWidth: double.infinity,
        );
      }
      if (sharesHeight) {
        constraints = constraints.copyWith(
          minHeight: 0,
          maxHeight: double.infinity,
        );
      }
      if (constraints == const BoxConstraints()) constraints = null;
    }

    // For overflow, we DON'T want to constrain children
    // Instead, we'll apply constraints to an outer SizedBox
    final BoxConstraints? innerConstraints = hasOverflow
        ? null
        : constraints ??
              (holdLimits || (shape?.constraints ?? false)
                  ? const BoxConstraints()
                  : null);
    final BoxConstraints? outerConstraints = hasOverflow
        ? constraints ?? (holdLimits ? const BoxConstraints() : null)
        : null;

    // For full-size (w-full/h-full), Container should expand to fill parent
    // This ensures bg-* colors fill the entire area, not just content
    // BUT: only when NOT in scroll context (hasOverflow), otherwise causes infinite size error
    final bool wantFullWidth = styles.widthFactor == 1.0 && !hasOverflow;
    final bool wantFullHeight = styles.heightFactor == 1.0 && !hasOverflow;

    // Apply Container ONLY if we have box-specific properties
    // Note: wantFullWidth/wantFullHeight no longer triggers Container creation
    // because fractional sizing is handled by the SizedBox layer above.
    // Container's width/height is still set when it IS created, to ensure
    // decoration (bg-*) fills the full area.
    // An empty shadow list (`shadow-none`) carries no visual and must not, on
    // its own, force a Container; that mirrors the `combinedShadows.isNotEmpty`
    // guard below where empty shadows never reach the decoration.
    final bool liveBox =
        styles.decoration != null ||
        (constraints != null && !hasOverflow) ||
        (styles.boxShadow?.isNotEmpty ?? false) ||
        (styles.ringShadow?.isNotEmpty ?? false) ||
        backgroundColor != null;
    final bool needsContainer = liveBox || holdLimits || (shape?.box ?? false);

    // A childless box fills its parent, but this one is only held for another
    // state: without that state the div has no box and measures zero, so an
    // empty child keeps the held one from filling (`selected:w-2`).
    final bool heldEmpty = needsContainer && !liveBox && content == null;
    if (heldEmpty) widgetToBuild = const SizedBox.shrink();

    // Whether the padding wrapper is held at zero: some state pads or borders
    // the box, or the padding is a percentage of a width that reaches 0.
    final bool keepPadding = holdPadding || (shape?.padding ?? false);

    // Track if padding is consumed by Container (so we don't apply it again)
    bool paddingConsumedByContainer = false;

    // Set when `overflow-hidden` was already applied inside the border, so
    // the outer clip below does not clip the box a second time.
    bool clippedInsideBorder = false;

    // A ring that the outer `overflow-hidden` clip below would cut off: it is
    // painted outside the box, so it goes around the clip instead.
    BoxDecoration? ringAroundClip;

    // `place-items-*`. A relative box hands it to its `Stack` instead: an
    // `Align` around the `Stack` would shrink it to its in-flow content and
    // move the box its absolute children resolve against.
    final AlignmentGeometry? contentAlignment =
        styles.positionType == WindPositionType.relative
        ? null
        : styles.contentAlignment;

    if (needsContainer) {
      // Merge decoration with shadows (boxShadow + ringShadow)
      BoxDecoration? finalDecoration = styles.decoration;

      // Box shadows only. The ring is an outline painted around the box below
      // (`WindStyle.ringOutline`), never a shadow: a Flutter `BoxShadow` is not clipped
      // to the outside of its box as a browser's box-shadow is, so a ring
      // shadow filled any element without a background with the ring colour.
      final List<BoxShadow>? combinedShadows = styles.boxShadow;

      if (combinedShadows != null && combinedShadows.isNotEmpty) {
        if (finalDecoration == null) {
          finalDecoration = BoxDecoration(boxShadow: combinedShadows);
        } else {
          finalDecoration = finalDecoration.copyWith(
            boxShadow: combinedShadows,
          );
        }
      }

      // Inline backgroundColor wins over any parsed bg-* / dark:bg-*.
      // Rebuild via the constructor (not copyWith) so gradient/image are
      // truly cleared. `BoxDecoration.copyWith` falls back to `this.x` when
      // a named arg is null, so it cannot clear fields.
      if (backgroundColor != null) {
        if (finalDecoration == null) {
          finalDecoration = BoxDecoration(color: backgroundColor);
        } else {
          finalDecoration = BoxDecoration(
            color: backgroundColor,
            border: finalDecoration.border,
            borderRadius: finalDecoration.borderRadius,
            boxShadow: finalDecoration.boxShadow,
            shape: finalDecoration.shape,
            backgroundBlendMode: finalDecoration.backgroundBlendMode,
          );
        }
      }

      // The idle decoration paints nothing and takes no pointer, and holds the
      // `DecoratedBox` for the state that fills or strokes the box.
      if (finalDecoration == null && (shape?.decoration ?? false)) {
        finalDecoration = WindStateShape.idleDecoration;
      }
      finalDecoration = backdropDecoration(finalDecoration, styles);

      // Padding should be INSIDE the container (Tailwind behavior)
      EdgeInsetsGeometry? containerPadding =
          styles.padding ?? (keepPadding ? EdgeInsets.zero : null);
      paddingConsumedByContainer =
          keepPadding ||
          (containerPadding != null && containerPadding != EdgeInsets.zero);
      // An `Align` would fill the parent around the empty child.
      AlignmentGeometry? containerAlignment = heldEmpty
          ? null
          : contentAlignment;

      // A rounded, bordered `overflow-hidden` clips at the PADDING box, as
      // CSS does, rather than at the outer border edge.
      //
      // `Container` insets its child by the border's straight widths only, so
      // the child's square corners reach into the curve the border strokes.
      // A clip on the outer edge keeps those corners, and they paint over the
      // stroke: the straight runs stay intact while every corner takes the
      // child's colour, which reads as a border fading out at the corners.
      // Found on a consumer app's settings list and status-preview cards
      // (`overflow-hidden rounded-lg border` over full-bleed row fills).
      //
      // The clip therefore goes between the decoration and the padding, with
      // each corner shrunk by the adjoining border widths (CSS's inner border
      // radius). Alignment and padding move inside it so the clipped box is
      // the whole padding box rather than the child's own size.
      if (hasOverflowClip && !hasOverflowScroll && widgetToBuild != null) {
        final BorderRadius? paddingBoxRadius = _paddingBoxRadius(
          finalDecoration,
          Directionality.maybeOf(context) ?? TextDirection.ltr,
        );

        if (paddingBoxRadius != null) {
          logger?.wrapWith("ClipRRect", "overflow-hidden inside the border");
          // Under `duration-*` the padding and alignment keep tweening: they
          // leave `AnimatedContainer` for the clip, so they take its duration
          // and curve with them.
          final Duration? duration = _motionTransition(context, styles, shape);
          final Curve curve = styles.transitionCurve ?? Curves.linear;
          Widget clipped = widgetToBuild;
          if (containerAlignment != null) {
            if (duration == null) {
              WindPerfCounters.recordWrapperEmission('Align');
              clipped = Align(alignment: containerAlignment, child: clipped);
            } else {
              WindPerfCounters.recordWrapperEmission('AnimatedAlign');
              clipped = AnimatedAlign(
                alignment: containerAlignment,
                duration: duration,
                curve: curve,
                child: clipped,
              );
            }
          }
          if (containerPadding != null) {
            if (duration == null) {
              WindPerfCounters.recordWrapperEmission('Padding');
              clipped = Padding(padding: containerPadding, child: clipped);
            } else {
              WindPerfCounters.recordWrapperEmission('AnimatedPadding');
              clipped = AnimatedPadding(
                padding: containerPadding,
                duration: duration,
                curve: curve,
                child: clipped,
              );
            }
          }
          WindPerfCounters.recordWrapperEmission('ClipRRect');
          widgetToBuild = ClipRRect(
            borderRadius: paddingBoxRadius,
            // A border as wide as the corner leaves a square padding box, and
            // a square clip stays hard-edged for the reason given at the outer
            // clip below.
            clipBehavior: paddingBoxRadius == BorderRadius.zero
                ? Clip.hardEdge
                : Clip.antiAlias,
            child: clipped,
          );
          containerPadding = null;
          containerAlignment = null;
          clippedInsideBorder = true;
        }
      }

      // Use AnimatedContainer if transition duration is set
      final Duration? transition = _motionTransition(context, styles, shape);
      if (transition != null) {
        logger?.wrapWith(
          "AnimatedContainer",
          "duration: ${transition.inMilliseconds}ms",
        );
        WindPerfCounters.recordWrapperEmission('AnimatedContainer');
        // Bounds that are finite in one state and infinite in another
        // (`selected:w-20`, `min-w-10 selected:w-full`) would tween across
        // infinity, which `BoxConstraints.lerp` refuses: they go on a plain
        // `ConstrainedBox` around the container instead, where `Container`
        // puts them, and switch at once, as CSS does between `auto` and a
        // length. A percentage limit is resolved at layout and can be off in one
        // state, so its bounds switch at once too.
        final bool heldBounds =
            holdLimits || !(shape?.constraintsTween ?? true);
        widgetToBuild = AnimatedContainer(
          duration: transition,
          curve: styles.transitionCurve ?? Curves.linear,
          width: !heldBounds && wantFullWidth ? double.infinity : null,
          height: !heldBounds && wantFullHeight ? double.infinity : null,
          constraints: heldBounds ? null : innerConstraints,
          decoration: finalDecoration,
          padding: containerPadding,
          alignment: containerAlignment,
          child: widgetToBuild,
        );
        if (heldBounds) {
          WindPerfCounters.recordWrapperEmission('ConstrainedBox');
          final BoxConstraints bounds =
              innerConstraints ?? const BoxConstraints();
          widgetToBuild = ConstrainedBox(
            constraints: wantFullWidth || wantFullHeight
                ? bounds.tighten(
                    width: wantFullWidth ? double.infinity : null,
                    height: wantFullHeight ? double.infinity : null,
                  )
                : bounds,
            child: widgetToBuild,
          );
        }
      } else {
        widgetToBuild = _buildBox(
          child: widgetToBuild,
          width: wantFullWidth ? double.infinity : null,
          height: wantFullHeight ? double.infinity : null,
          constraints: innerConstraints,
          decoration: finalDecoration,
          padding: containerPadding,
          alignment: containerAlignment,
          logger: logger,
          keepZeroPadding: keepPadding,
        );
      }

      final BoxDecoration? ring =
          styles.ringOutline ??
          ((shape?.ring ?? false) ? WindStateShape.idleDecoration : null);
      if (ring != null &&
          hasOverflowClip &&
          !hasOverflowScroll &&
          !clippedInsideBorder) {
        ringAroundClip = ring;
      } else if (ring != null) {
        logger?.wrapWith("DecoratedBox (Ring)", "${styles.ringWidth}px");
        WindPerfCounters.recordWrapperEmission('DecoratedBox');
        widgetToBuild = DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: ring,
          child: widgetToBuild,
        );
      }
    } else if (contentAlignment != null && widgetToBuild != null) {
      // No box to carry the alignment, so it goes on directly. The explicit
      // `w-*` / `h-*` size and the padding wrap it below, in that order, so
      // without a decoration the padding sits outside the size and the
      // content is placed within the sized box, not the padded one.
      logger?.wrapWith("Align", "$contentAlignment");
      WindPerfCounters.recordWrapperEmission('Align');
      widgetToBuild = Align(alignment: contentAlignment, child: widgetToBuild);
    }

    // 1c. EXPLICIT SIZING (w-*, h-* when not handled by overflow)
    // Apply SizedBox for explicit width/height regardless of Container
    // This ensures Tailwind-like behavior where child respects explicit sizing
    if (!hasOverflow &&
        (width != null || height != null || (shape?.size ?? false))) {
      logger?.wrapWith("SizedBox", "width: $width, height: $height");
      WindPerfCounters.recordWrapperEmission('SizedBox');
      widgetToBuild = SizedBox(
        width: width,
        height: height,
        child: widgetToBuild,
      );
    }

    // 1b. OVERFLOW HANDLING
    // Apply scroll/clip wrappers BEFORE outer sizing
    if (hasOverflowScroll) {
      if (styles.overflowX == WindOverflow.scroll ||
          styles.overflowX == WindOverflow.auto) {
        // Horizontal scroll only. Thread the viewport width down through the
        // scope so a `w-full` child fills the viewport when it is wide and
        // honors `min-w-*` (so the viewport scrolls) when it is narrow, instead
        // of asserting on the scroll's unbounded width.
        //
        // This div's own box (its border, background, padding) sits INSIDE the
        // scroll view, so it is held to at least the viewport width too. CSS
        // paints those on the scroll container itself: a tab strip's
        // `border-b` runs edge to edge however few tabs it holds. Sized to its
        // content instead, the baseline stopped after the last tab. Content
        // wider than the viewport keeps its own width and scrolls.
        logger?.wrapWith(
          "SingleChildScrollView",
          "horizontal${scrollPrimary ? ', primary' : ''}",
        );
        WindPerfCounters.recordWrapperEmission('SingleChildScrollView');
        WindPerfCounters.recordWrapperEmission('WindMinWidthBox');
        final port = WindViewportWidthPort();
        widgetToBuild = WindViewportWidthProvider(
          port: port,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            primary: scrollPrimary,
            child: WindMinWidthScrollScope(
              horizontalPort: port,
              // The nearest scope wins the lookup, so this one has to carry the
              // outer vertical flag on, or an `h-full` below a horizontal
              // scroll inside a vertical one never reports its unbounded height.
              verticalUnbounded:
                  WindMinWidthScrollScope.maybeOf(context)?.verticalUnbounded ??
                  false,
              child: WindMinWidthBox(
                port: port,
                // The div's own `min-w-*` sizes the scroll container, not what
                // it scrolls, so the floor here is the viewport alone.
                floorMinWidth: 0,
                loose: true,
                child: widgetToBuild ?? const SizedBox.shrink(),
              ),
            ),
          ),
        );
      } else if (styles.overflowY == WindOverflow.scroll ||
          styles.overflowY == WindOverflow.auto) {
        // Vertical scroll only. Signal descendants that the vertical axis is
        // unbounded so a child that resolves `h-full` can raise an actionable
        // assert instead of a cryptic unbounded-height failure.
        logger?.wrapWith(
          "SingleChildScrollView",
          "vertical${scrollPrimary ? ', primary' : ''}",
        );
        WindPerfCounters.recordWrapperEmission('SingleChildScrollView');
        widgetToBuild = SingleChildScrollView(
          scrollDirection: Axis.vertical,
          primary: scrollPrimary,
          child: WindMinWidthScrollScope(
            verticalUnbounded: true,
            child: widgetToBuild ?? const SizedBox.shrink(),
          ),
        );
      } else {
        // Both directions scroll - use nested ScrollViews
        // Only outer (vertical) gets primary, inner (horizontal) never does
        logger?.wrapWith(
          "SingleChildScrollView",
          "both (nested)${scrollPrimary ? ', primary on outer' : ''}",
        );
        // Two SingleChildScrollView instances are constructed below (outer
        // vertical, inner horizontal); both count. The div's own box spans the
        // viewport width for the reason the horizontal-only branch gives.
        WindPerfCounters.recordWrapperEmission('SingleChildScrollView');
        WindPerfCounters.recordWrapperEmission('SingleChildScrollView');
        WindPerfCounters.recordWrapperEmission('WindMinWidthBox');
        final port = WindViewportWidthPort();
        widgetToBuild = WindViewportWidthProvider(
          port: port,
          child: SingleChildScrollView(
            scrollDirection: Axis.vertical,
            primary: scrollPrimary,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              primary: false, // Inner scroll is never primary
              child: WindMinWidthScrollScope(
                horizontalPort: port,
                verticalUnbounded: true,
                child: WindMinWidthBox(
                  port: port,
                  floorMinWidth: 0,
                  loose: true,
                  child: widgetToBuild ?? const SizedBox.shrink(),
                ),
              ),
            ),
          ),
        );
      }
    } else if (hasOverflowClip && !clippedInsideBorder) {
      logger?.wrapWith("ClipRRect", "overflow-hidden");
      WindPerfCounters.recordWrapperEmission('ClipRRect');
      // Use ClipRRect to clip content that overflows
      // This respects the container's border radius if present
      final borderRadius = styles.decoration?.borderRadius;
      final BorderRadius resolvedRadius = borderRadius is BorderRadius
          ? borderRadius
          : BorderRadius.zero;

      // Anti-alias a ROUNDED clip, hard-edge a square one.
      //
      // A rounded box WITH a border never reaches here: it clips inside the
      // border in the decoration step above. What remains is a rounded box
      // without one, where `Clip.hardEdge` would saw the curve into a pixel
      // staircase, and a square box, where it is exactly right and cheapest.
      //
      // Flutter's own guidance agrees: `hardEdge` is reasonable "if the
      // container is an axis-aligned rectangle or an axis-aligned rounded
      // rectangle with very small corner radii", and `antiAlias` is
      // recommended "when clipping is needed and the shape is not an
      // axis-aligned rectangle" (`dart:ui painting.dart`). Wind's rounded
      // tokens run from `rounded-sm` (4px) to `rounded-3xl` (32px), so "very
      // small" does not describe them. The zero-radius case keeps `hardEdge`
      // because `antiAlias` carries a documented bleeding-edge artifact and
      // buys nothing on a straight edge.
      widgetToBuild = ClipRRect(
        borderRadius: resolvedRadius,
        clipBehavior: resolvedRadius == BorderRadius.zero
            ? Clip.hardEdge
            : Clip.antiAlias,
        child: widgetToBuild,
      );

      if (ringAroundClip != null) {
        logger?.wrapWith("DecoratedBox (Ring)", "${styles.ringWidth}px");
        WindPerfCounters.recordWrapperEmission('DecoratedBox');
        widgetToBuild = DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: ringAroundClip,
          child: widgetToBuild,
        );
      }
    }

    // Apply outer sizing for overflow cases: a finite maximum is the size, and
    // without one a clipped box still keeps its minimum. A scrolled box does
    // not: its background lies inside the scroll view, so the box would grow
    // and the background stay at the content.
    if (outerConstraints != null) {
      // Padding no Container took goes around this box, and `min-*` holds for
      // the two together.
      final EdgeInsets outside = paddingConsumedByContainer
          ? EdgeInsets.zero
          : styles.padding ?? EdgeInsets.zero;
      double minimum(double min, double max, double padding) {
        if (max.isFinite) return max;

        return hasOverflowScroll ? 0 : math.max(0, min - padding);
      }

      final BoxConstraints sizing = BoxConstraints(
        minWidth: minimum(
          outerConstraints.minWidth,
          outerConstraints.maxWidth,
          outside.horizontal,
        ),
        maxWidth: outerConstraints.maxWidth,
        minHeight: minimum(
          outerConstraints.minHeight,
          outerConstraints.maxHeight,
          outside.vertical,
        ),
        maxHeight: outerConstraints.maxHeight,
      );
      logger?.wrapWith("ConstrainedBox", "outer sizing for overflow");
      WindPerfCounters.recordWrapperEmission('ConstrainedBox');
      widgetToBuild = ConstrainedBox(constraints: sizing, child: widgetToBuild);
    }

    // 2. MIDDLE LAYER: Sizing & Spacing
    // ---------------------------------------------------------

    // Padding (p-*) - only if not already consumed by Container
    bool padsOutside =
        !paddingConsumedByContainer &&
        (keepPadding ||
            (styles.padding != null && styles.padding != EdgeInsets.zero));
    Widget withPadding(Widget? box) {
      logger?.wrapWith("Padding", "${styles.padding}");
      WindPerfCounters.recordWrapperEmission('Padding');

      return Padding(padding: styles.padding ?? EdgeInsets.zero, child: box);
    }

    final bool hasBackdrop =
        styles.backdropBlur != null || styles.backdropSaturate != null;
    bool backdropApplied = false;
    Widget withBackdrop(Widget? box) {
      logger?.wrapWith("BackdropFilter", "blur: ${styles.backdropBlur}");

      return wrapWithBackdropFilter(
        styles: styles,
        child: box ?? const SizedBox.shrink(),
      );
    }

    // Apply Fractional Sizing (e.g., w-1/2, w-full, h-full)
    //
    // IMPORTANT: LayoutBuilder must be avoided when child widgets contain
    // TextField/EditableText. LayoutBuilder runs a buildScope inside
    // performLayout, and if a child's updateRenderObject triggers
    // markNeedsLayout (e.g. textScaler change), it causes a debug assertion:
    //   _debugRelayoutBoundaryAlreadyMarkedNeedsLayout() is not true
    //
    // No path below carries one any more: `h-full` is the `WindFullHeightBox`
    // render object. `grid` and a percentage padding or limit are the only
    // LayoutBuilders in the widget; the padding is pinned against a text field
    // rescale in `test/widgets/w_div/spacing_test.dart`.
    //
    // Strategy:
    //   - w-full: SizedBox(width: infinity), no LayoutBuilder needed
    //   - w-full + max-w-*: ConstrainedBox + SizedBox, no LayoutBuilder needed
    //   - w-1/2, w-1/3 etc: FractionallySizedBox, no LayoutBuilder needed
    //   - w-1/2 + min-* / max-*: WindFractionShareBox, a render object
    //   - h-full: WindFullHeightBox, a render object, on both axes
    // A state that fills (`w-full selected:w-32`) holds the `SizedBox` of
    // `w-full`, without a width, while no fraction is active, so the state
    // does not remount the child.
    if (styles.widthFactor != null ||
        styles.heightFactor != null ||
        (shape?.fraction ?? false)) {
      // A partial fraction (`w-1/2`) under a tight parent is a wrapper wider
      // than the box, so `backdrop-*` goes around the box here. The padding
      // no Container took goes inside with it, as a Container would hold it.
      // A full or an absent fraction takes the same order, so a prefix that
      // changes the fraction does not remount the child.
      // A share under a limit holds its padding inside too, as the box that
      // the limit would give it does, whether or not the limit is on now.
      if (padsOutside && (hasBackdrop || limitedShare)) {
        widgetToBuild = withPadding(widgetToBuild);
        padsOutside = false;
      }
      if (hasBackdrop) {
        widgetToBuild = withBackdrop(widgetToBuild);
        backdropApplied = true;
      }
      final innerChild = widgetToBuild;

      final hasMaxWidthConstraint =
          styles.constraints?.maxWidth != null &&
          styles.constraints!.maxWidth != double.infinity;
      final hasMaxHeightConstraint =
          styles.constraints?.maxHeight != null &&
          styles.constraints!.maxHeight != double.infinity;

      final bool isFullWidth = styles.widthFactor == 1.0;
      final bool isFullHeight = styles.heightFactor == 1.0;

      // A scrollable ancestor threads its axis info here (it cannot inspect this
      // child's className directly).
      final WindMinWidthScrollScope? scrollScope =
          WindMinWidthScrollScope.maybeOf(context);

      // The box of a partial fraction, on one axis or both.
      Widget share(String label, {double? widthFactor, double? heightFactor}) {
        if (!limitedShare) {
          logger?.wrapWith("FractionallySizedBox", label);
          WindPerfCounters.recordWrapperEmission('FractionallySizedBox');
          return FractionallySizedBox(
            widthFactor: widthFactor,
            heightFactor: heightFactor,
            child: innerChild,
          );
        }

        logger?.wrapWith("WindFractionShareBox", "$label, then its limits");
        WindPerfCounters.recordWrapperEmission('WindFractionShareBox');
        return WindFractionShareBox(
          widthFactor: widthFactor,
          heightFactor: heightFactor,
          limits: styles.constraints ?? const BoxConstraints(),
          child: innerChild,
        );
      }

      // Fast path: width-only sizing (no heightFactor), avoids LayoutBuilder
      // Covers: w-full, w-full max-w-*, w-1/2, w-1/3, etc.
      if (styles.heightFactor == null) {
        if (isFullWidth && scrollScope?.horizontalPort != null) {
          // `w-full` inside a horizontal scroll: fill the viewport when wide,
          // honor `min-w-*` (so the viewport scrolls) when narrow. A plain
          // SizedBox(width: infinity) would assert on the scroll's unbounded
          // width; WindMinWidthBox reads the threaded viewport width instead.
          logger?.wrapWith("WindMinWidthBox", "w-full in horizontal scroll");
          WindPerfCounters.recordWrapperEmission('WindMinWidthBox');
          widgetToBuild = WindMinWidthBox(
            port: scrollScope!.horizontalPort!,
            floorMinWidth: styles.constraints?.minWidth ?? 0,
            child: innerChild,
          );
        } else if (isFullWidth || styles.widthFactor == null) {
          // w-full: expand to fill available width
          logger?.wrapWith("SizedBox", "w-full (no LayoutBuilder)");
          WindPerfCounters.recordWrapperEmission('SizedBox');
          widgetToBuild = SizedBox(
            width: isFullWidth ? double.infinity : null,
            child: innerChild,
          );
        } else {
          widgetToBuild = share("w-fraction", widthFactor: styles.widthFactor);
        }

        // The share box applies the maximum itself.
        if (!sharesWidth &&
            (hasMaxWidthConstraint || hasMaxHeightConstraint || holdLimits)) {
          logger?.wrapWith("ConstrainedBox", "max constraints");
          WindPerfCounters.recordWrapperEmission('ConstrainedBox');
          widgetToBuild = ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: hasMaxWidthConstraint
                  ? styles.constraints!.maxWidth
                  : double.infinity,
              maxHeight: hasMaxHeightConstraint
                  ? styles.constraints!.maxHeight
                  : double.infinity,
            ),
            child: widgetToBuild,
          );
        }
      } else if (styles.widthFactor == null) {
        // Height-only fractional sizing (h-full, h-1/2, etc.)
        // The vertical axis is often unbounded (ScrollView/Column), which only
        // `h-full` has to resolve against; a fraction of an unbounded height is
        // meaningless, so `h-1/2` and friends stay a plain FractionallySizedBox.
        if (isFullHeight) {
          // h-full resolves at the render layer, no LayoutBuilder.
          //
          // The question is only answerable during layout ("is the incoming
          // height bounded"), and asking it with a LayoutBuilder defers this
          // whole subtree into a second layout pass. A consumer measured 1056
          // of them in one eight-scroll session against 258 widget builds.
          final double fallbackHeight = MediaQuery.sizeOf(context).height;
          WindPerfCounters.recordInheritedRead(
            WindInheritedRead.mediaQuerySize,
          );
          logger?.wrapWith("WindFullHeightBox", "h-full");
          WindPerfCounters.recordWrapperEmission('WindFullHeightBox');
          widgetToBuild = WindFullHeightBox(
            fallbackHeight: fallbackHeight,
            maxHeight: hasMaxHeightConstraint
                ? styles.constraints!.maxHeight
                : null,
            insideVerticalScroll: scrollScope?.verticalUnbounded ?? false,
            child: innerChild,
          );
        } else {
          // h-1/2, h-1/3, etc: a share of the height (no LayoutBuilder)
          widgetToBuild = share(
            "h-fraction",
            heightFactor: styles.heightFactor,
          );
        }
      } else {
        // Both width and height factors (e.g., w-full h-full, w-1/2 h-1/2)
        // `h-full` carries the width factor into the same render-layer box;
        // everything else is a plain FractionallySizedBox on both axes.
        if (isFullHeight) {
          // Both axes, height full: the same render-layer box as the
          // height-only path, carrying the width factor too.
          final double fallbackHeight = MediaQuery.sizeOf(context).height;
          WindPerfCounters.recordInheritedRead(
            WindInheritedRead.mediaQuerySize,
          );
          logger?.wrapWith("WindFullHeightBox", "w+h-full");
          WindPerfCounters.recordWrapperEmission('WindFullHeightBox');
          widgetToBuild = WindFullHeightBox(
            fallbackHeight: fallbackHeight,
            widthFactor: styles.widthFactor,
            minWidth: sharesWidth ? styles.constraints?.minWidth : null,
            maxWidth: hasMaxWidthConstraint
                ? styles.constraints!.maxWidth
                : null,
            maxHeight: hasMaxHeightConstraint
                ? styles.constraints!.maxHeight
                : null,
            insideVerticalScroll: scrollScope?.verticalUnbounded ?? false,
            child: innerChild,
          );

          // `w-full` inside a horizontal scroll: the width is unbounded, which
          // the box above cannot take a fraction of, so the viewport width is
          // threaded in the way the width-only branch does it, but only when
          // the parent leaves the width unbounded: a parent that gave one is
          // filled as before. No port means no scroll, so nothing to add.
          if (isFullWidth && scrollScope?.horizontalPort != null) {
            logger?.wrapWith("WindMinWidthBox", "w-full in horizontal scroll");
            WindPerfCounters.recordWrapperEmission('WindMinWidthBox');
            widgetToBuild = WindMinWidthBox(
              port: scrollScope!.horizontalPort!,
              floorMinWidth: styles.constraints?.minWidth ?? 0,
              yieldToBoundedWidth: true,
              maxWidth: hasMaxWidthConstraint
                  ? styles.constraints!.maxWidth
                  : null,
              child: widgetToBuild,
            );
          }
        } else {
          // Both fractional, neither h-full
          widgetToBuild = share(
            "w+h fraction",
            widthFactor: styles.widthFactor,
            heightFactor: styles.heightFactor,
          );
        }
      }
    }

    if (padsOutside) widgetToBuild = withPadding(widgetToBuild);

    // Apply `backdrop-*` around the finished box: a scrolling box filters
    // behind its viewport, and the margin stays out.
    if (hasBackdrop && !backdropApplied) {
      widgetToBuild = withBackdrop(widgetToBuild);
    }

    // Apply semantics (`semanticLabel` / `excludeSemantics`).
    // Inside the margin and the flex wrapper `_buildImpl` adds: an `Expanded`
    // must sit directly under its `Flex`, so a semantics render object may not
    // wrap it. The hidden early return in `_buildImpl` never reaches here, so a
    // hidden WDiv stays unlabelled. Never a button role: the auto WAnchor is
    // gestureless.
    if (semanticLabel != null) {
      logger?.wrapWith("Semantics", "label: $semanticLabel");
      WindPerfCounters.recordWrapperEmission('Semantics');
      widgetToBuild = Semantics(
        container: true,
        label: semanticLabel,
        excludeSemantics: true,
        child: widgetToBuild ?? const SizedBox.shrink(),
      );
    } else if (excludeSemantics) {
      logger?.wrapWith("ExcludeSemantics", "excluding descendants");
      WindPerfCounters.recordWrapperEmission('ExcludeSemantics');
      widgetToBuild = ExcludeSemantics(
        child: widgetToBuild ?? const SizedBox.shrink(),
      );
    }

    // Apply `grayscale`. Around the box, its shadow, its ring and the children
    // as a CSS filter is; inside the scale and the opacity, which CSS applies
    // after it.
    if (styles.grayscale != null) {
      logger?.wrapWith("WindGrayscale", "amount: ${styles.grayscale}");
      widgetToBuild = wrapWithGrayscale(
        styles: styles,
        child: widgetToBuild ?? const SizedBox.shrink(),
      );
    }

    // Apply `scale-*` and the focus lift (`WindThemeData.focusScale`), as one
    // product. Around the box and its ring but inside the margin, as a CSS
    // transform scales the border box. Always an AnimatedScale while present,
    // so no state changes the tree; with no duration class it snaps, as the opacity does. Held at 1.0
    // while a state that scales the div is off.
    final double? ownScale =
        styles.scale ?? ((shape?.scale ?? false) ? 1.0 : null);
    if (focusLift != null || ownScale != null) {
      final double scale = (focusLift ?? 1.0) * (ownScale ?? 1.0);
      logger?.wrapWith("AnimatedScale", "scale: $scale");
      WindPerfCounters.recordWrapperEmission('AnimatedScale');
      widgetToBuild = AnimatedScale(
        scale: scale,
        duration: wMotionDuration(context, styles.transitionDuration),
        curve: styles.transitionCurve ?? Curves.linear,
        child: widgetToBuild ?? const SizedBox.shrink(),
      );
    }

    // Apply Margin (m-*)
    // Note: Margin wraps the element, but is inside layout wrappers like Expanded.
    if ((shape?.margin ?? false) ||
        (styles.margin != null && styles.margin != EdgeInsets.zero)) {
      logger?.wrapWith("Padding (Margin)", "${styles.margin}");
      WindPerfCounters.recordWrapperEmission('Padding');
      widgetToBuild = Padding(
        padding: styles.margin ?? EdgeInsets.zero,
        child: widgetToBuild,
      );
    }

    return widgetToBuild;
  }

  /// Tells the children of this flex, wrap or grid which axis their `self-*`
  /// classes act on (see [WindSelfPlacementScope]).
  ///
  /// Published whether or not a child places itself, at the cost of one
  /// element: publishing it with the first `self-*` child would remount all
  /// the others. A block box publishes nothing: its
  /// children place themselves as they would anywhere else. Neither do the
  /// children a `relative` box hands its `Stack` directly, its single child
  /// and its absolute ones, whatever display it declares.
  Widget _selfPlacementScope({
    required WindStyle styles,
    required BuildContext context,
    required Widget child,
  }) {
    final bool isRelative = styles.positionType == WindPositionType.relative;
    if (isRelative && this.child != null) return child;

    final Axis? mainAxis;
    switch (styles.displayType) {
      case WindDisplayType.flex || WindDisplayType.wrap:
        mainAxis = styles.flexDirection ?? Axis.horizontal;
      case WindDisplayType.grid:
        // A horizontally scrolling grid is a `Row`.
        final bool scrolls =
            styles.overflowX == WindOverflow.scroll ||
            styles.overflowX == WindOverflow.auto;
        mainAxis = scrolls ? Axis.horizontal : null;
      default:
        return child;
    }

    final List<Widget> items = [
      for (final Widget item in children ?? [?this.child])
        if (!isRelative || !_isAbsolutePositioned(item, context)) item,
    ];

    WindPerfCounters.recordWrapperEmission('WindSelfPlacementScope');
    return WindSelfPlacementScope(
      mainAxis: mainAxis,
      children: items,
      child: child,
    );
  }

  /// Publishes [skipExpanded] only when it differs from the answer [context]
  /// already gives.
  ///
  /// Both readers of this scope (`WDiv.build` and `WText.build`) ask for it as
  /// `maybeOf(context)?.skipExpanded ?? false`, so a scope carrying the value
  /// already in scope is indistinguishable from no scope at all, and buys an
  /// Element and an inherited dependency per flex container for that.
  /// Measured driving a real app: 729 of them across a four-route tour, 0.66
  /// per `WDiv` built, on screens with no main-axis-scrollable flex anywhere.
  ///
  /// It is a comparison rather than a delete because the redundancy is
  /// conditional. A `false` published under an ancestor `true` is a genuine
  /// shadow: drop it and the ancestor's `true` leaks into a subtree that has
  /// to read `false`.
  Widget _flexOverflowScope({
    required BuildContext context,
    required bool skipExpanded,
    required Widget child,
  }) {
    final bool inherited =
        WindFlexOverflowScope.maybeOf(context)?.skipExpanded ?? false;
    if (skipExpanded == inherited) return child;
    return WindFlexOverflowScope(skipExpanded: skipExpanded, child: child);
  }

  /// Helper to inject `SizedBox` gaps between list items.
  ///
  /// Only reached for the alignments [_gapGoesToRenderLayer] excludes; the
  /// common case never builds these widgets at all.
  List<Widget> _buildGappedChildren({
    required List<Widget> children,
    required Axis direction,
    required double? gapX,
    required double? gapY,
  }) {
    if (children.isEmpty) return children;

    final double? gap = (direction == Axis.horizontal) ? gapX : gapY;
    if (gap == null || gap == 0) return children;

    return List<Widget>.generate(children.length * 2 - 1, (index) {
      if (index.isEven) return children[index ~/ 2];
      return direction == Axis.horizontal
          ? SizedBox(width: gap)
          : SizedBox(height: gap);
    });
  }

  /// Whether this flex can hand `gap-*` to `Flex.spacing` instead of injecting
  /// a `SizedBox` between every pair of children.
  ///
  /// The injected boxes are real flex children, and `SizedBox` was the most
  /// numerous wrapper measured against a real app: 1250 across a four-route
  /// tour, 1.14 per `WDiv` built. `Flex.spacing` does the same job in the
  /// render object, so the saving is one widget per gap.
  ///
  /// The two are NOT interchangeable under every alignment, which is why this
  /// is a predicate rather than an unconditional swap. `spaceAround` and
  /// `spaceEvenly` divide the free space by the number of children, so
  /// counting the gap boxes as children moves the real ones: with three
  /// children and two gaps the row distributes across five slots, not three.
  /// `spaceBetween` agrees between the two forms (the extra slots cancel), and
  /// start / end / center pack identically. Those keep the old path, and
  /// `test/widgets/w_div/gap_spacing_equivalence_test.dart` pins the positions
  /// under all six so the exclusion cannot rot into a silent layout shift.
  static bool _gapGoesToRenderLayer(MainAxisAlignment? alignment) {
    return alignment != MainAxisAlignment.spaceAround &&
        alignment != MainAxisAlignment.spaceEvenly;
  }

  /// Helper to translate `MainAxisAlignment` to `WrapAlignment`.
  WrapAlignment _translateMainAxisToWrap(MainAxisAlignment? alignment) {
    return switch (alignment) {
      MainAxisAlignment.start => WrapAlignment.start,
      MainAxisAlignment.end => WrapAlignment.end,
      MainAxisAlignment.center => WrapAlignment.center,
      MainAxisAlignment.spaceBetween => WrapAlignment.spaceBetween,
      MainAxisAlignment.spaceAround => WrapAlignment.spaceAround,
      MainAxisAlignment.spaceEvenly => WrapAlignment.spaceEvenly,
      _ => WrapAlignment.start,
    };
  }

  /// Helper to translate `CrossAxisAlignment` to `WrapCrossAlignment`.
  WrapCrossAlignment _translateCrossAxisToWrap(CrossAxisAlignment? alignment) {
    return switch (alignment) {
      CrossAxisAlignment.start => WrapCrossAlignment.start,
      CrossAxisAlignment.end => WrapCrossAlignment.end,
      CrossAxisAlignment.center => WrapCrossAlignment.center,
      _ => WrapCrossAlignment.start,
    };
  }
}

/// How far the children of a flex cover each other, and which of them are
/// `hidden`.
typedef _Overlap = ({double size, Set<int> hidden});

/// The children of a block `WDiv` with several of them, or with a keyed only
/// one.
///
/// A keyed child keeps its `State` between one child and several by moving
/// with a [GlobalKey] held here, not by putting a `Column` around an only
/// child: a `Column` loosens the width, unbounds the height and takes the
/// `Expanded` of a flex child (#424).
class _BlockChildren extends StatefulWidget {
  const _BlockChildren({required this.children, required this.column});

  final List<Widget> children;

  /// Lays out two or more children.
  final Widget Function(List<Widget> children) column;

  @override
  State<_BlockChildren> createState() => _BlockChildrenState();
}

class _BlockChildrenState extends State<_BlockChildren> {
  Map<Key, GlobalKey> _keys = const {};

  @override
  Widget build(BuildContext context) {
    // The Column below cannot report two siblings with one key: only the first
    // still carries it there.
    assert(!debugChildrenHaveDuplicateKeys(widget, widget.children));

    final Map<Key, GlobalKey> keys = {};
    final List<Widget> items = [
      for (final Widget child in widget.children)
        // A GlobalKey moves its child by itself, and one shared by two
        // siblings breaks the Column in a release build, so a repeated key
        // goes to the first of them alone.
        if (child.key case final Key key
            when key is! GlobalKey && !keys.containsKey(key))
          KeyedSubtree(key: keys[key] = _keys[key] ?? GlobalKey(), child: child)
        else
          child,
    ];
    _keys = keys;

    return items.length == 1 ? items.single : widget.column(items);
  }
}

/// Places an `absolute` child whose offsets include a percentage inside the
/// stack it fills, exactly as [RenderStack] places a [Positioned] child, with
/// each percentage taken of the stack's width (left, right) or height (top,
/// bottom).
class _PercentInsetDelegate extends SingleChildLayoutDelegate {
  _PercentInsetDelegate({
    required this.styles,
    required this.leftFraction,
    required this.topFraction,
    required this.alignment,
    required this.textDirection,
  });

  /// [WDiv.leftFraction] of the child.
  final double? leftFraction;

  /// [WDiv.topFraction] of the child.
  final double? topFraction;

  /// The child's parsed style, holding its lengths and fractions.
  final WindStyle styles;

  /// The stack's own alignment, which places the child on an axis with no
  /// offset.
  final AlignmentGeometry alignment;

  /// Resolves [alignment].
  final TextDirection textDirection;

  static double? _resolve(double? length, double? fraction, double extent) =>
      fraction == null ? length : fraction * extent;

  /// The four offsets in logical pixels inside a stack of [size].
  ({double? top, double? right, double? bottom, double? left}) _offsets(
    Size size,
  ) {
    return (
      top: _resolve(
        styles.positionTop,
        topFraction ?? styles.positionTopFraction,
        size.height,
      ),
      right: _resolve(
        styles.positionRight,
        styles.positionRightFraction,
        size.width,
      ),
      bottom: _resolve(
        styles.positionBottom,
        styles.positionBottomFraction,
        size.height,
      ),
      left: _resolve(
        styles.positionLeft,
        leftFraction ?? styles.positionLeftFraction,
        size.width,
      ),
    );
  }

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    final Size size = constraints.biggest;
    final (:top, :right, :bottom, :left) = _offsets(size);

    // A box held inside the parent wraps at its width instead of running out.
    BoxConstraints child = styles.keepInside
        ? BoxConstraints(maxWidth: size.width)
        : const BoxConstraints();
    if (left != null && right != null) {
      child = child.tighten(width: size.width - right - left);
    }
    if (top != null && bottom != null) {
      child = child.tighten(height: size.height - bottom - top);
    }
    return child;
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final (:top, :right, :bottom, :left) = _offsets(size);
    final Offset aligned = alignment
        .resolve(textDirection)
        .alongOffset(size - childSize as Offset);

    double x =
        left ??
        (right != null ? size.width - right - childSize.width : aligned.dx);
    double y =
        top ??
        (bottom != null ? size.height - bottom - childSize.height : aligned.dy);
    x += (styles.translateXFraction ?? 0) * childSize.width;
    y += (styles.translateYFraction ?? 0) * childSize.height;

    if (styles.keepInside) {
      // The constraints hold the width; a taller box starts at the top.
      x = x.clamp(0, size.width - childSize.width);
      y = y.clamp(0, math.max(0, size.height - childSize.height));
    }

    return Offset(x, y);
  }

  @override
  bool shouldRelayout(_PercentInsetDelegate oldDelegate) =>
      styles != oldDelegate.styles ||
      leftFraction != oldDelegate.leftFraction ||
      topFraction != oldDelegate.topFraction ||
      alignment != oldDelegate.alignment ||
      textDirection != oldDelegate.textDirection;
}

/// Marks the subtree of a div that carries the focus lift, so a `focus:` div
/// nested in it does not lift a second time.
class _FocusLiftClaim extends InheritedWidget {
  const _FocusLiftClaim({required super.child});

  @override
  bool updateShouldNotify(_FocusLiftClaim oldWidget) => false;
}

/// The key of a wrapper this file puts around a keyed child. Its own type, so
/// it never equals a [ValueKey] a caller wrote on a sibling.
class _WrapperKey extends ValueKey<Key> {
  const _WrapperKey(super.value);
}

import 'package:flutter/foundation.dart' show internal;
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../parser/wind_class_facts.dart';
import '../parser/wind_parser.dart';
import '../parser/wind_state_shape.dart';
import '../parser/wind_style.dart';
import '../state/wind_anchor_state_provider.dart';
import '../state/wind_motion_scope.dart';
import '../state/wind_tooltip_semantics.dart';
import '../utils/wind_helpers.dart';
import '../utils/wind_perf_counters.dart';
import 'w_anchor.dart';
import 'w_div.dart';
import 'w_text.dart';
import 'wind_backdrop_filter.dart';
import 'wind_grayscale.dart';
import 'wind_paint_order.dart';
import 'wind_percent_padding.dart';
import 'wind_self_placement.dart';

/// **The Utility-First Button Component**
///
/// `WButton` is a button widget that combines `WAnchor` state management
/// with Tailwind-like utility class styling and built-in loading states.
///
/// ### Supported Features:
/// - **States:** `hover:bg-blue-700`, `focus:ring-2`, `disabled:opacity-50`
/// - **Loading:** Built-in spinner, so no class is needed to hide the
///   label; `loadingColor` sets the spinner's colour and `loadingText` puts a
///   caption beside it. The child stays in the tree, unpainted and outside
///   the layout size, when nothing else names the button: the accessible
///   name is `semanticLabel`, else a rendered non-blank `loadingText`, else
///   the child's text.
/// - **Interactvity:** `onTap`, `onDoubleTap`, `onLongPress`
/// - **Styling:** `bg-blue-500`, `text-white`, `rounded`, `shadow`
///
/// ### Example Usage:
///
/// ```dart
/// WButton(
///   onTap: () => print('Clicked!'),
///   className: 'bg-blue-600 hover:bg-blue-700 text-white px-4 py-2 rounded-lg transition-colors',
///   child: Text('Click me'),
/// )
/// ```
///
/// ### Loading State Example:
///
/// ```dart
/// WButton(
///   onTap: _submit,
///   isLoading: _isSubmitting,
///   loadingText: 'Submitting...',
///   className: 'bg-blue-600 text-white px-4 py-2 rounded-lg loading:opacity-70',
///   child: Text('Submit'),
/// )
/// ```
///
/// See also:
///
///  * [WAnchor], which `WButton` delegates all state management and interaction handling to.
///  * [WInput], which pairs with `WButton` in form submission flows.
class WButton extends StatelessWidget {
  /// The button content when not loading.
  final Widget child;

  /// Callback when button is tapped.
  ///
  /// Ignored when `isLoading` or `disabled` is true.
  final VoidCallback? onTap;

  /// Callback when button is long pressed.
  final VoidCallback? onLongPress;

  /// Callback when button is double tapped.
  final VoidCallback? onDoubleTap;

  /// Whether the button is in loading state.
  ///
  /// **Effects:**
  /// - Disables user interaction (`onTap` will not fire).
  /// - Paints a loading spinner in place of the child; the child stays
  ///   mounted but unpainted when it supplies the accessible name.
  /// - Activates the `loading:` prefix for styling (e.g., `loading:opacity-50`).
  final bool isLoading;

  /// Whether the button is disabled.
  ///
  /// **Effects:**
  /// - Disables user interaction.
  /// - Activates the `disabled:` prefix for styling (e.g., `disabled:bg-gray-300`).
  /// - Changes cursor to `forbidden` (desktop/web).
  final bool disabled;

  /// Tailwind-like utility classes for styling.
  ///
  /// Supports special states:
  /// - **Hover:** `hover:bg-blue-700`
  /// - **Focus:** `focus:ring-2 focus:ring-blue-500`
  /// - **Disabled:** `disabled:bg-gray-300 disabled:cursor-not-allowed`
  /// - **Loading:** `loading:opacity-75`
  ///
  /// Example: `'bg-blue-600 hover:bg-blue-700 disabled:bg-gray-400'`
  final String? className;

  /// Optional text to show alongside the loading spinner.
  final String? loadingText;

  /// Custom loading widget to replace the default spinner.
  final Widget? loadingWidget;

  /// Size of the default loading spinner.
  final double loadingSize;

  /// Color of the default loading spinner.
  ///
  /// If null, uses the text color from className or white.
  final Color? loadingColor;

  /// Custom states for dynamic styling (e.g., 'error', 'success').
  ///
  /// These states activate their corresponding prefix classes.
  /// Example: `states: {'error'}` activates `error:border-red-500`.
  final Set<String>? states;

  /// An explicit accessible label for the button.
  ///
  /// Required in practice for icon-only buttons, where there is no text child
  /// for the Semantics tree to absorb. Forwarded to [WAnchor.semanticLabel].
  final String? semanticLabel;

  /// Whether assistive technology reads the button as selected; null says
  /// nothing about it. See [WAnchor.selected] for this and the three below.
  final bool? selected;

  /// Whether the button reads as switched on. Not with [checked]. See
  /// [WAnchor.toggled].
  final bool? toggled;

  /// Whether the button reads as ticked. Not with [toggled]. See
  /// [WAnchor.checked].
  final bool? checked;

  /// Whether the button reads as expanded. See [WAnchor.expanded].
  final bool? expanded;

  /// An external focus node, to move focus to the button or read its focus.
  ///
  /// The caller owns a given node: the button never disposes it, and swapping
  /// it for another between rebuilds moves the `focus:` styling to the new
  /// node. A disabled or loading button cannot take focus, and the node keeps
  /// the `canRequestFocus` the button last gave it. Forwarded to
  /// [WAnchor.focusNode].
  final FocusNode? focusNode;

  /// Whether the button asks for focus when it first mounts.
  ///
  /// Applies only when nothing in the focus scope is focused already, as with
  /// [Focus.autofocus]. A button that is disabled or loading at mount never
  /// takes focus, and does not ask again when loading ends. Forwarded to
  /// [WAnchor.autofocus].
  final bool autofocus;

  /// Creates a new [WButton] instance.
  const WButton({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.onDoubleTap,
    this.isLoading = false,
    this.disabled = false,
    this.className,
    this.loadingText,
    this.loadingWidget,
    this.loadingSize = 16,
    this.loadingColor,
    this.states,
    this.semanticLabel,
    this.selected,
    this.toggled,
    this.checked,
    this.expanded,
    this.focusNode,
    this.autofocus = false,
  }) : assert(
         toggled == null || checked == null,
         'A button is a switch (toggled) or a tick (checked), not both.',
       );

  /// The states the button resolves its classes with, before any interaction.
  @internal
  Set<String> get activeStates => {
    ...?states,
    if (isLoading) 'loading',
    if (isLoading || disabled) 'disabled',
  };

  @override
  Widget build(BuildContext context) {
    WindPerfCounters.recordWidgetBuild('WButton');

    // Determine if button is interactive
    final bool isInteractive = !isLoading && !disabled;
    final bool hasCallback =
        onTap != null || onLongPress != null || onDoubleTap != null;
    final WindPlaceBox? place = WindPaintPlace.of(
      context,
      owner: this,
      className: className,
    );

    // The callbacks reach WAnchor even when the button is inert, because a
    // gestureless anchor reads as a styling wrapper and publishes no button
    // node: a disabled or loading button vanished from the Semantics tree.
    // `isDisabled` is what keeps them from firing, so loading must set it too.
    final Widget anchor = WAnchor(
      onTap: onTap,
      onLongPress: onLongPress,
      onDoubleTap: onDoubleTap,
      isDisabled: !isInteractive,
      focusNode: focusNode,
      autofocus: autofocus,
      states: states,
      // Without a callback these go on the node built below: WAnchor would
      // publish them as an ENABLED button, since it is not `isDisabled`.
      semanticLabel: hasCallback ? semanticLabel : null,
      selected: hasCallback ? selected : null,
      toggled: hasCallback ? toggled : null,
      checked: hasCallback ? checked : null,
      expanded: hasCallback ? expanded : null,
      mouseCursor: isInteractive
          ? SystemMouseCursors.click
          : SystemMouseCursors.forbidden,
      child: Builder(
        builder: (innerContext) {
          // Now we can access the hover state from WindAnchorStateProvider
          final anchorState = WindParser.readsPress(className, innerContext)
              ? WindAnchorStateProvider.of(innerContext)
              : WindAnchorStateProvider.restingOf(innerContext);

          // Build active states set for parsing
          final Set<String> activeStates = {
            ...?anchorState?.customStates,
            if (isLoading) 'loading',
            if (disabled) 'disabled',
            if (anchorState?.isHovering ?? false) 'hover',
            if (anchorState?.isFocused ?? false) 'focus',
            if (anchorState?.isPressed ?? false) 'active',
          };

          // Parse styles with current states. The shape names the wrappers
          // some state of the className emits, held at every state with a
          // no-op value so a hover or focus change never remounts the child
          // (#389); null without a state variant. The button resolves no
          // percentage padding or limit, so one never takes a side or a limit
          // from a pixel class.
          final ({WindStyle style, WindStateShape? shape}) parsed =
              className != null
              ? WindParser.parseWithShape(
                  wWithoutPercentLimits(
                    innerContext,
                    wWithoutPercentPadding(innerContext, className!),
                  ),
                  innerContext,
                  states: activeStates,
                )
              : (style: const WindStyle(), shape: null);
          final WindStyle styles = parsed.style;
          final WindStateShape? shape = parsed.shape;
          if (place != null) WindPaintPlace.report(innerContext, styles);

          // Build content
          Widget content = isLoading ? _buildLoadingContent(styles) : child;

          // A spinner carries no text, so a loading button named by neither
          // `semanticLabel` nor a rendered `loadingText` would be nameless.
          // The child stays mounted, unpainted and out of the layout size,
          // purely so its text names the merged button node. `ExcludeFocus`
          // keeps a focusable descendant of the unpainted child from being an
          // invisible keyboard stop.
          final bool namedByChild =
              isLoading &&
              semanticLabel == null &&
              (!_hasLoadingCaption || loadingWidget != null);
          if (namedByChild) {
            content = Stack(
              alignment: Alignment.center,
              fit: StackFit.passthrough,
              children: [
                content,
                Positioned.fill(
                  child: ExcludeFocus(
                    child: Opacity(
                      opacity: 0,
                      alwaysIncludeSemantics: true,
                      child: child,
                    ),
                  ),
                ),
              ],
            );
          }

          // Determine alignment for content
          // justify-center in flex maps to centered content
          AlignmentGeometry? containerAlignment;
          if (styles.mainAxisAlignment == MainAxisAlignment.center) {
            containerAlignment = Alignment.center;
          } else if (styles.contentAlignment != null) {
            containerAlignment = styles.contentAlignment;
          } else {
            content = _alignOnCrossAxis(content, styles);
          }

          // The box shadow travels beside the decoration in WindStyle, so it
          // is folded in here; building from the decoration alone dropped
          // every `shadow-*` on a button.
          final List<BoxShadow>? shadows = styles.boxShadow;
          final BoxDecoration? decoration = shadows == null || shadows.isEmpty
              ? styles.decoration ??
                    ((shape?.decoration ?? false)
                        ? WindStateShape.idleDecoration
                        : null)
              : (styles.decoration ?? const BoxDecoration()).copyWith(
                  boxShadow: shadows,
                );

          // Wrap in styled container
          WindPerfCounters.recordWrapperEmission('Container');
          WindPerfCounters.recordWrapperEmission('DefaultTextStyle');
          Widget styledButton = Container(
            width: styles.widthFactor != null ? double.infinity : styles.width,
            height: styles.heightFactor != null
                ? double.infinity
                : styles.height,
            constraints:
                styles.constraints ??
                ((shape?.constraints ?? false) || (shape?.fraction ?? false)
                    ? const BoxConstraints()
                    : null),
            // Under a shape a zero padding (`selected:p-0`) counts as none,
            // as in `WDiv`, so only the shape decides whether it is held.
            padding: shape == null
                ? styles.padding
                : (shape.padding ? styles.padding ?? EdgeInsets.zero : null),
            decoration: backdropDecoration(decoration, styles),
            alignment: containerAlignment,
            child: DefaultTextStyle.merge(
              style: styles.toTextStyle(
                inheritedFontSize: styles.needsInheritedFontSize
                    ? wInheritedFontSize(innerContext)
                    : null,
                inheritedFontFeatures: styles.needsInheritedFontFeatures
                    ? wInheritedFontFeatures(innerContext)
                    : null,
              ),
              child: content,
            ),
          );

          styledButton = wrapWithBackdropFilter(
            styles: styles,
            child: styledButton,
          );

          // The ring, an outline around the box (`WindStyle.ringOutline`).
          // A button is the control most often focused from the keyboard, and
          // its `focus:ring-*` painted nothing until this.
          final BoxDecoration? ring =
              styles.ringOutline ??
              ((shape?.ring ?? false) ? WindStateShape.idleDecoration : null);
          if (ring != null) {
            WindPerfCounters.recordWrapperEmission('DecoratedBox');
            styledButton = DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: ring,
              child: styledButton,
            );
          }

          styledButton = wrapWithGrayscale(styles: styles, child: styledButton);

          // The scale, as `WDiv` applies it: around the box and its ring,
          // held at 1.0 while a state that scales the button is off. It sits
          // inside the anchor, whose hit area stays the unscaled box.
          final double? scale =
              styles.scale ?? ((shape?.scale ?? false) ? 1.0 : null);
          if (scale != null) {
            WindPerfCounters.recordWrapperEmission('AnimatedScale');
            styledButton = AnimatedScale(
              scale: scale,
              duration: wMotionDuration(
                innerContext,
                styles.transitionDuration,
              ),
              curve: styles.transitionCurve ?? Curves.linear,
              child: styledButton,
            );
          }

          // The opacity, as `WDiv` applies it: animated under a transition.
          // It is how a `disabled:` or `loading:` button usually fades, and it
          // painted nothing until this.
          // Held at full opacity while a state that fades the button is off.
          final double? opacity =
              styles.opacity ?? ((shape?.opacity ?? false) ? 1.0 : null);
          if (opacity != null) {
            // A state-scoped `duration-*` holds the animated wrapper at every
            // state, at zero while the state is off (#389).
            final Duration? duration =
                styles.transitionDuration ??
                ((shape?.transition ?? false) ? Duration.zero : null);
            if (duration != null) {
              WindPerfCounters.recordWrapperEmission('AnimatedOpacity');
              styledButton = AnimatedOpacity(
                duration: duration,
                curve: styles.transitionCurve ?? Curves.linear,
                opacity: opacity,
                child: styledButton,
              );
            } else {
              WindPerfCounters.recordWrapperEmission('Opacity');
              styledButton = Opacity(opacity: opacity, child: styledButton);
            }
          }

          // Always there, so disabling the button keeps the child's state.
          WindPerfCounters.recordWrapperEmission('AbsorbPointer');
          return AbsorbPointer(absorbing: !isInteractive, child: styledButton);
        },
      ),
    );

    if (hasCallback) {
      final Widget button = _placeSelf(context, anchor);

      return place == null ? button : place(button);
    }

    // With no callback WAnchor is gestureless and publishes nothing, which is
    // right for a styling wrapper and wrong for a button: the common
    // `onTap: canSubmit ? submit : null` left its label as plain text. The
    // button publishes its own node, never enabled, since nothing can run.
    WindPerfCounters.recordWrapperEmission('MergeSemantics');
    WindPerfCounters.recordWrapperEmission('Semantics');
    final Widget button = _placeSelf(
      context,
      MergeSemantics(
        child: WindTooltipTarget.wrap(
          context,
          Semantics(
            button: true,
            enabled: false,
            label: semanticLabel,
            selected: selected,
            toggled: toggled,
            checked: checked,
            expanded: expanded,
            excludeSemantics: semanticLabel != null,
            child: anchor,
          ),
        ),
      ),
    );

    return place == null ? button : place(button);
  }

  /// Places [button] in its slot by `self-*`, `justify-self-*` or
  /// `place-self-*`, as `WDiv` and `WText` place themselves.
  ///
  /// The placement goes outside the anchor, so the tap target, the hover
  /// region and the focus rect stay the button's own box rather than the
  /// slot. The className is read without the anchor's hover and focus states
  /// for that reason, so a `hover:self-*` does not apply; `loading:` and
  /// `disabled:` do, since the button knows them here.
  Widget _placeSelf(BuildContext context, Widget button) {
    final String? classes = className;
    if (classes == null) return button;

    final String expanded = wExpandThemeAliases(context, classes)!;
    if (!WindClassFacts.of(expanded).mentionsSelf) return button;

    final WindStyle styles = WindParser.parse(
      classes,
      context,
      states: {...?states, if (isLoading) 'loading', if (disabled) 'disabled'},
    );

    return wPlaceSelf(context, owner: this, styles: styles, child: button);
  }

  /// Whether [loadingText] has a readable caption to render.
  ///
  /// A blank one would be a gap beside the spinner that names nothing, so it
  /// is not rendered and the child names the button instead.
  bool get _hasLoadingCaption => loadingText?.trim().isNotEmpty ?? false;

  /// Places [content] on the cross axis named by `items-*`, as a flex row
  /// (a column under `flex-col`) places its child, the way `WDiv` reads
  /// [WindStyle.crossAxisAlignment] for a single flex child.
  ///
  /// Only the cross axis moves: `items-center` on an `h-14` button centres
  /// the label in the taller box, while the main axis hands the label the
  /// constraints it had without `items-*`, so a `w-full` button still gives a
  /// `text-center` label its full width and a content-width button grows no
  /// wider than its label. `items-start`, `items-stretch` and
  /// `items-baseline` leave the label where an unaligned button puts it.
  Widget _alignOnCrossAxis(Widget content, WindStyle styles) {
    final double? cross = switch (styles.crossAxisAlignment) {
      CrossAxisAlignment.center => 0,
      CrossAxisAlignment.end => 1,
      _ => null,
    };
    if (cross == null) {
      return content;
    }

    final Axis direction = styles.flexDirection ?? Axis.horizontal;

    WindPerfCounters.recordWrapperEmission('_CrossAxisAlign');
    return _CrossAxisAlign(
      direction: direction,
      alignment: direction == Axis.vertical
          ? AlignmentDirectional(cross, -1)
          : AlignmentDirectional(-1, cross),
      child: content,
    );
  }

  /// Builds the loading content with spinner and optional text.
  Widget _buildLoadingContent(WindStyle styles) {
    if (loadingWidget != null) {
      return loadingWidget!;
    }

    // Determine spinner color:
    // 1. Explicit loadingColor takes priority.
    // 2. Text color from className (styles.color), unless it is fully
    //    transparent. `text-transparent` says "do not show the label"; the
    //    spinner is not the label, and reading it as a spinner color paints
    //    nothing for the whole loading state. `loadingColor` is the channel
    //    for asking for a transparent spinner on purpose, and it still wins.
    // 3. Contrast color based on background: prevents invisible spinners
    //    (e.g., white spinner on white button).
    // 4. Final fallback: white.
    final Color? textColor = styles.color;
    final Color spinnerColor =
        loadingColor ??
        ((textColor != null && textColor.a > 0)
            ? textColor
            : _contrastColor(styles));

    // The indicator publishes `SemanticsRole.loadingSpinner`, and merging
    // copies a child's role onto the button node, whose role is `none` (the
    // button is a flag). Flutter web reads the role before the flags, so the
    // merged node lost its button role and its disabled state. The spinner
    // carries no label, so excluding it drops only that role.
    WindPerfCounters.recordWrapperEmission('ExcludeSemantics');
    final Widget spinner = SizedBox(
      width: loadingSize,
      height: loadingSize,
      child: ExcludeSemantics(
        child: CircularProgressIndicator(
          strokeWidth: 2,
          valueColor: AlwaysStoppedAnimation<Color>(spinnerColor),
        ),
      ),
    );

    if (_hasLoadingCaption) {
      return WDiv(
        className: 'flex items-center justify-center gap-2',
        children: [spinner, WText(loadingText!)],
      );
    }

    return WDiv(
      className: 'flex items-center justify-center',
      children: [spinner],
    );
  }

  /// Returns a contrasting spinner color based on background luminance.
  ///
  /// If the background is light (luminance > 0.5), returns a dark color.
  /// Otherwise returns white, matching the common pattern of light text
  /// on dark buttons.
  Color _contrastColor(WindStyle styles) {
    final Color? bgColor = styles.decoration?.color;
    if (bgColor == null) return Colors.white;

    // Use W3C relative luminance to determine if background is light.
    return bgColor.computeLuminance() > 0.5
        ? const Color(0xFF1E293B) // slate-800, readable on light bg
        : Colors.white;
  }
}

/// Aligns its child on the cross axis of [direction] and leaves the main axis
/// alone.
///
/// An [Align] loosens both axes, so under it a label in a `w-full` button
/// lost the full width a `text-center` needs to centre; and an [Align]
/// without factors fills every bounded axis, which would widen a
/// content-width button to its parent. This box passes the main-axis
/// constraints through untouched, loosens only the cross axis, sizes itself
/// to the child within its constraints and offsets the child by [alignment].
/// Intrinsic sizes are the child's, so an [IntrinsicWidth] above the button
/// still measures its label.
class _CrossAxisAlign extends SingleChildRenderObjectWidget {
  const _CrossAxisAlign({
    required this.direction,
    required this.alignment,
    required Widget super.child,
  });

  /// The main axis: [Axis.horizontal] for a row button, [Axis.vertical]
  /// under `flex-col`.
  final Axis direction;

  /// Where the child sits; only its cross-axis component moves the child,
  /// since the box is as long as the child on the main axis.
  final AlignmentGeometry alignment;

  @override
  _RenderCrossAxisAlign createRenderObject(BuildContext context) {
    return _RenderCrossAxisAlign(
      direction: direction,
      alignment: alignment,
      textDirection: Directionality.maybeOf(context),
    );
  }

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderCrossAxisAlign renderObject,
  ) {
    renderObject
      ..direction = direction
      ..alignment = alignment
      ..textDirection = Directionality.maybeOf(context);
  }
}

/// The render box behind [_CrossAxisAlign].
class _RenderCrossAxisAlign extends RenderAligningShiftedBox {
  _RenderCrossAxisAlign({
    required this._direction,
    super.alignment,
    super.textDirection,
  });

  /// The main axis, whose constraints reach the child unchanged.
  Axis get direction => _direction;
  Axis _direction;
  set direction(Axis value) {
    if (_direction == value) {
      return;
    }
    _direction = value;
    markNeedsLayout();
  }

  /// [constraints] with the cross axis loosened and the main axis as given.
  BoxConstraints _childConstraints(BoxConstraints constraints) {
    return switch (_direction) {
      Axis.horizontal => constraints.copyWith(minHeight: 0),
      Axis.vertical => constraints.copyWith(minWidth: 0),
    };
  }

  @override
  @protected
  Size computeDryLayout(covariant BoxConstraints constraints) {
    return constraints.constrain(
      child!.getDryLayout(_childConstraints(constraints)),
    );
  }

  @override
  double? computeDryBaseline(
    covariant BoxConstraints constraints,
    TextBaseline baseline,
  ) {
    final RenderBox child = this.child!;
    final BoxConstraints childConstraints = _childConstraints(constraints);
    final double? childBaseline = child.getDryBaseline(
      childConstraints,
      baseline,
    );
    if (childBaseline == null) {
      return null;
    }

    final Size childSize = child.getDryLayout(childConstraints);
    final Size size = constraints.constrain(childSize);

    return childBaseline +
        resolvedAlignment.alongOffset(size - childSize as Offset).dy;
  }

  @override
  void performLayout() {
    final RenderBox child = this.child!;
    child.layout(_childConstraints(constraints), parentUsesSize: true);
    size = constraints.constrain(child.size);
    alignChild();
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(EnumProperty<Axis>('direction', direction));
  }
}

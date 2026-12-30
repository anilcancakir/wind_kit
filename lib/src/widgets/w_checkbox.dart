import 'package:flutter/foundation.dart' show internal;
import 'package:flutter/widgets.dart';

import '../parser/wind_parser.dart';
import '../parser/wind_style.dart';
import '../state/wind_anchor_state_provider.dart';
import '../utils/wind_logger.dart';
import '../utils/wind_perf_counters.dart';
import 'w_anchor.dart';
import 'w_div.dart';
import 'w_icon.dart';
import 'wind_flex_child.dart';

/// **A Utility-First Checkbox Component**
///
/// `WCheckbox` uses `WAnchor` and `WDiv` to render a fully styled checkbox,
/// bypassing native widget limitations.
///
/// ### Supported Features:
/// - **Styling:** `w-6`, `h-6`, `rounded`, `border-2`, `border-gray-300`
/// - **Checked State:** `checked:bg-primary`, `checked:border-transparent`
/// - **Interactive States:** `hover:border-primary-400`, `disabled:opacity-50`
/// - **Icons:** Customize status icon via `iconClassName` and `checkIcon`
///
/// ### Example Usage:
///
/// ```dart
/// WCheckbox(
///   value: isChecked,
///   onChanged: (val) => setState(() => isChecked = val),
///   className: 'w-5 h-5 rounded border border-gray-300 checked:bg-primary checked:border-transparent transition-colors',
/// )
/// ```
class WCheckbox extends StatelessWidget {
  /// Whether the checkbox is checked.
  final bool value;

  /// Called when the checkbox value changes.
  ///
  /// Null makes the checkbox non-interactive, exactly like `disabled: true`:
  /// no gesture is attached, the `disabled:` prefix activates, and semantics
  /// report the control as not enabled. The `checked` state is still reported,
  /// so a display-only checkbox keeps telling assistive technology whether it
  /// is ticked.
  final ValueChanged<bool>? onChanged;

  /// Utility classes for styling.
  ///
  /// Supports:
  /// - **Dimensions:** `w-5`, `h-5` (the defaults supply them)
  /// - **Appearance:** `rounded-md`, `border`, `border-gray-300`
  /// - **States:** `checked:bg-primary`, `hover:border-primary-400`, `disabled:bg-gray-100`
  ///
  /// Example: `'w-6 h-6 rounded-full border-2 border-red-500 checked:bg-red-500'`
  final String? className;

  /// Additional classes for the check icon.
  ///
  /// Defaults to white text.
  /// Example: `'text-white text-xs'` or `'text-black'`
  final String? iconClassName;

  /// Whether the checkbox is disabled.
  final bool disabled;

  /// Custom check icon.
  final IconData? checkIcon;

  /// Custom states for dynamic styling.
  ///
  /// These states are merged with built-in states (`checked`, `disabled`).
  /// Use to add custom states like `error`, `loading`, etc.
  ///
  /// Example:
  /// ```dart
  /// WCheckbox(
  ///   value: isChecked,
  ///   states: {'error'},
  ///   className: 'w-5 h-5 border error:border-red-500',
  /// )
  /// ```
  final Set<String>? states;

  /// Whether an enclosing tappable [WAnchor] owns this box's interaction.
  ///
  /// Set only by [WCheckbox.indicator].
  final bool _isIndicator;

  /// Creates a [WCheckbox] widget.
  const WCheckbox({
    super.key,
    required this.value,
    this.onChanged,
    this.className,
    this.iconClassName,
    this.disabled = false,
    this.checkIcon,
    this.states,
  }) : _isIndicator = false;

  /// Creates the box of a checkbox whose enclosing tappable [WAnchor] owns
  /// focus, the keyboard toggle and the tap, as a labelled row does.
  ///
  /// The box takes no focus node, attaches no gesture and publishes no tap
  /// action. It inherits the enclosing anchor's primary focus and disabled
  /// state, so the `focus:` and `disabled:` classes light from that anchor,
  /// and the anchor's own focus rect is the one directional traversal and
  /// scroll reveal measure. Unlike `onChanged: null` it is not disabled: it
  /// reports itself enabled and keeps the `disabled:` classes off until
  /// [disabled] is true or the anchor is disabled.
  ///
  /// Outside a tappable anchor the box is display-only and nothing toggles it.
  const WCheckbox.indicator({
    super.key,
    required this.value,
    this.className,
    this.iconClassName,
    this.disabled = false,
    this.checkIcon,
    this.states,
  }) : onChanged = null,
       _isIndicator = true;

  /// A null onChanged means the checkbox is non-interactive: treat it exactly
  /// like disabled == true so the disabled: prefix activates, no gesture is
  /// attached, and Semantics reports the control as not enabled. WRadio and
  /// WSwitch derive it the same way; a display-only checkbox reporting itself
  /// as enabled was the odd one out of the three. An indicator has no
  /// callback by design, because the enclosing anchor toggles it, so it
  /// takes that anchor's disabled state instead: the anchor merges this node
  /// into its own, and an enabled box flipped a disabled control to enabled.
  bool _isDisabled(BuildContext context) =>
      disabled ||
      (_isIndicator
          ? WindAnchorStateProvider.restingOf(context)?.isDisabled ?? false
          : onChanged == null);

  /// The states the box resolves its classes with, before any interaction.
  @internal
  Set<String> activeStates(BuildContext context) => {
    if (value) 'checked',
    if (_isDisabled(context)) 'disabled',
    ...?states,
  };

  @override
  Widget build(BuildContext context) {
    WindPerfCounters.recordWidgetBuild('WCheckbox');

    final bool isDisabled = _isDisabled(context);
    final Set<String> activeStates = this.activeStates(context);

    // Parse just for debug purposes (WCheckbox delegates to WDiv, but we want to log top-level too)
    // Note: This is a bit inefficient as WDiv will parse again, but needed for proper logging.
    final WindStyle styles = className != null
        ? WindParser.parse(className!, context, states: activeStates)
        : const WindStyle();

    final WindLogger? logger = styles.debug
        ? WindLogger(debug: true, widgetName: runtimeType.toString())
        : null;

    if (styles.debug) {
      logger?.logStep("ClassName", "'$className'");
      logger?.setCoreWidget("WAnchor -> WDiv");
      logger?.printFinalCode();
    }

    // Accessibility: WCheckbox doesn't accept a child label parameter (its
    // visual content is the check glyph only), so the Semantics wrap below
    // surfaces the checked role + state (which is what makes Playwright
    // `getByRole('checkbox')` resolve) and nothing else. A sibling WText in a
    // row is a visible label, not a semantic one: the two stay separate nodes.
    // Callers who want one named node wrap the pair in `MergeSemantics`, which
    // folds this node into it and carries the label plus the checked state.
    WindPerfCounters.recordWrapperEmission('Semantics');
    WindPerfCounters.recordWrapperEmission('MergeSemantics');
    final WDiv box = WDiv(
      className:
          'w-5 h-5 rounded border border-gray-300 items-center justify-center error:border-red-500 checked:bg-primary checked:border-transparent ${className != null ? ' $className' : ''}',
      states: activeStates, // Pass states to WDiv for checked: prefix
      children: [
        if (value)
          WIcon(
            checkIcon ?? const IconData(0xe156, fontFamily: 'MaterialIcons'),
            className: iconClassName ?? 'text-white text-sm',
          ),
      ],
    );
    final Widget control = Semantics(
      container: true,
      checked: value,
      enabled: !isDisabled,
      // The presence of `checked` plus the standard interpretation of a
      // tickable container surfaces this node as `role=checkbox` in the
      // Flutter web accessibility tree.
      child: MergeSemantics(
        child: WAnchor(
          // A caller passing `onChanged: null` is rendering a display-only
          // checkbox (a read-only summary row), and installing
          // `() => onChanged?.call(!value)` for it published a pressable
          // control whose activation runs a no-op. Measured in a consumer's
          // region picker: a 16x16 nameless node carrying a tap action, inside
          // a tile that was already doing the work. A tile whose own tap
          // drives the toggle builds the indicator, which has no gesture
          // either and is not disabled.
          onTap: isDisabled || _isIndicator
              ? null
              : () => onChanged!.call(!value),
          isDisabled: isDisabled,
          // An indicator's anchor is a styling wrapper: no node of its own, so
          // it is never a stop even outside an enclosing anchor, while primary
          // focus still reaches the box through the inherited state.
          trackFocus: !_isIndicator,
          states: activeStates,
          child: box,
        ),
      ),
    );

    return wFlexOutside(
      context,
      owner: WindFlexTakenScope.passOn(this, box),
      className: box.className,
      style: null,
      states: () => activeStates,
      child: control,
    );
  }
}

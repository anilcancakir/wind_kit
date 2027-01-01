import 'dart:math' as math;

import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/rendering.dart' show RenderEditable;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../parser/class_tokens.dart';
import '../parser/wind_class_facts.dart';
import '../parser/wind_context.dart';
import '../parser/wind_parser.dart';
import '../parser/wind_state_shape.dart';
import '../parser/wind_style.dart';
import '../state/wind_input_flex_scope.dart';
import '../theme/wind_theme.dart';
import '../theme/wind_theme_data.dart';
import '../utils/wind_logger.dart';
import '../utils/wind_perf_counters.dart';
import 'w_keyboard_actions.dart';
import 'w_text_selection.dart';
import 'wind_backdrop_filter.dart';
import 'wind_percent_padding.dart';

/// Input type enum for WInput widget
///
/// Determines the keyboard type, obscuring behavior, and line configuration.
enum InputType {
  /// Standard text input
  text,

  /// Password input with obscured text
  password,

  /// Email input with email keyboard
  email,

  /// Number input with numeric keyboard
  number,

  /// Multiline text area (like HTML textarea)
  multiline,
}

/// **The Utility-First Input Component**
///
/// `WInput` is a form input widget that combines React-style controlled state
/// management with Tailwind-like utility class styling.
///
/// It renders Material-free: an [EditableText] core inside a decorated
/// `Container`, so it works under any theming ancestor (Material, Cupertino,
/// shadcn, a custom root, or a bare `WidgetsApp`) without requiring a Material
/// ancestor.
///
/// ### Ancestor requirements:
/// - Interactive text selection (drag-select, double-tap word, long-press, the
///   drag handles, and the toolbar) needs an [Overlay] ancestor. `MaterialApp`,
///   `CupertinoApp`, and `WidgetsApp` all provide one; under a custom root with
///   no `Overlay`, typing and focus still work, but all interactive selection
///   is suppressed rather than throwing.
/// - A tap anywhere in the input box (not only on the text glyphs) focuses the
///   field and fires [onTap], restoring `TextField`'s whole-box tap target.
///
/// ### Supported Features:
/// - **Controlled Value:** Pass `value` and `onChanged` for React-style binding
/// - **Styling:** `bg-gray-50` `text-gray-900` `rounded-lg` `border-gray-300`
/// - **Focus:** `focus:ring-2` `focus:border-blue-500`
/// - **Placeholders:** Styled via `placeholderClassName`
/// - **States:** `disabled:bg-gray-100` `disabled:cursor-not-allowed`
/// - **Types:** `text`, `password`, `email`, `number`, `multiline`
///
/// ### Example Usage:
///
/// ```dart
/// WInput(
///   value: _email,
///   onChanged: (value) => setState(() => _email = value),
///   type: InputType.email,
///   placeholder: 'Enter your email',
///   className: 'p-3 border border-gray-300 rounded-lg text-gray-900 focus:ring-2 focus:ring-blue-500',
///   placeholderClassName: 'text-gray-400 italic',
/// )
/// ```
///
/// ```dart
/// WInput(
///   value: _email,
///   onChanged: (value) => setState(() => _email = value),
///   type: InputType.email,
///   placeholder: 'Enter your email',
///   className: 'p-3 border border-gray-300 rounded-lg text-gray-900',
///   placeholderClassName: 'text-gray-400',
///   textInputAction: TextInputAction.next,
///   onSubmitted: (value) => _focusNext(),
/// )
/// ```
///
/// See also:
///
///  * [WFormInput], which wraps `WInput` with form validation and `FormField` integration.
///  * [WButton], which is the typical submit trigger paired with `WInput` in a form.
class WInput extends StatefulWidget {
  /// The controlled value of the input.
  ///
  /// When this changes, the internal controller is updated.
  final String? value;

  /// Called when the user changes the input value.
  ///
  /// Follows Flutter's `TextField.onChanged` contract: it fires on user and
  /// IME edits only. Writing `controller.text` programmatically on an external
  /// [controller] does NOT fire this callback, exactly as a bare `EditableText`
  /// behaves. For reactive binding, drive the field through [value] +
  /// [onChanged], or use `WFormInput` when you need form-state propagation.
  final ValueChanged<String>? onChanged;

  /// The type of input, determining keyboard and behavior.
  final InputType type;

  /// Tailwind-like utility classes for styling the input field.
  ///
  /// Supports:
  /// - **Box Model:** `p-3`, `mx-2`, `w-full`, `rounded-lg`
  /// - **Border:** `border`, `border-gray-300`, `border-2`
  /// - **Typography:** `text-lg`, `text-gray-900`, `font-medium`
  /// - **Background:** `bg-white`, `bg-gray-50`
  /// - **States:** `focus:ring-2`, `focus:border-blue-500`, `disabled:bg-gray-100`
  ///
  /// Example: `'w-full p-2.5 bg-gray-50 border border-gray-300 rounded-lg text-sm'`
  final String? className;

  /// Tailwind-like utility classes for styling the placeholder text.
  ///
  /// Supports:
  /// - **Color:** `text-gray-400`, `text-gray-500/50`
  /// - **Typography:** `text-sm`, `italic`, `font-light`
  ///
  /// Example: `'text-gray-400 text-sm italic'`
  final String? placeholderClassName;

  /// Placeholder text shown when the input is empty.
  final String? placeholder;

  /// Whether the input is enabled.
  ///
  /// When false, `disabled:` prefixed classes are applied.
  final bool enabled;

  /// Whether the input is read-only.
  final bool readOnly;

  /// Whether to autofocus on mount.
  final bool autofocus;

  /// The keyboard to show, in place of the one [type] picks.
  ///
  /// [InputType.number] asks for the keyboard [decimal] and [signed] describe;
  /// this replaces both. It changes only the keyboard: the formatters still
  /// follow [type], [decimal], [signed] and [inputFormatters]. On an
  /// [InputType.multiline] field do not pass [TextInputType.text]: its Return
  /// key may add no line.
  final TextInputType? keyboardType;

  /// Whether an [InputType.number] field takes a decimal mark, `true` by
  /// default; ignored by every other [type].
  ///
  /// `false` asks for a keyboard without the mark and makes the built-in number
  /// filter refuse one. With [signed] also `false` the keyboard is
  /// [TextInputType.number], the number pad on iOS. The iOS number and decimal
  /// pads have no return key, so [onSubmitted] cannot fire from them: close
  /// them with [WKeyboardActions].
  final bool decimal;

  /// Whether an [InputType.number] field takes a minus, `true` by default;
  /// ignored by every other [type].
  ///
  /// iOS opens its punctuation keyboard whenever this is `true`, whatever
  /// [decimal] says, so pass `false` to reach the number or decimal pad.
  final bool signed;

  /// The brightness of the keyboard, by default the one Wind's theme is drawing.
  ///
  /// Only iOS reads it. The platform applies it when the keyboard opens, so a
  /// theme change while the field is focused keeps the focus and the text and
  /// shows on the next opening.
  final Brightness? keyboardAppearance;

  /// The action button on the keyboard (e.g., done, next, search, send).
  ///
  /// Defaults to `done` on a single-line field and `newline` on a multiline one.
  ///
  /// Common values:
  /// - `TextInputAction.done` - Shows "Done" button (dismisses the keyboard)
  /// - `TextInputAction.next` - Shows "Next" button. Flutter moves focus to the
  ///   next FOCUSABLE widget, which on a real form is often a button rather than
  ///   a field, so pass this only where the following focusable IS the next
  ///   input.
  /// - `TextInputAction.search` - Shows "Search" button
  /// - `TextInputAction.send` - Shows "Send" button
  /// - `TextInputAction.go` - Shows "Go" button
  final TextInputAction? textInputAction;

  /// Hints a password manager or the platform autofill service uses to decide
  /// what to fill into this field, e.g. [AutofillHints.email] or
  /// [AutofillHints.password].
  ///
  /// Forwarded to the underlying `EditableText`, with its default: an empty
  /// list leaves platform autofill on with no hint, and `null` opts the field
  /// out of autofill altogether. Fields that belong to one form (a sign-in's
  /// username and password) go inside an [AutofillGroup], which the host owns;
  /// [WInput] never creates one.
  final Iterable<String>? autofillHints;

  /// Called when the user submits the input (e.g., presses done/enter/send).
  ///
  /// This is triggered when the user taps the action button on the keyboard.
  final ValueChanged<String>? onSubmitted;

  /// Called when the user finishes editing (taps outside or presses action button).
  ///
  /// Useful for triggering validation or focus changes.
  final VoidCallback? onEditingComplete;

  /// Called when the input field is tapped.
  final VoidCallback? onTap;

  /// Called when the user taps outside the input field.
  ///
  /// Useful for dismissing keyboard or triggering blur actions.
  final TapRegionCallback? onTapOutside;

  /// Maximum number of lines for multiline input.
  ///
  /// Set to `null` for unlimited lines.
  final int? maxLines;

  /// Minimum number of lines for multiline input.
  final int minLines;

  /// Optional external focus node.
  final FocusNode? focusNode;

  /// Optional external text editing controller.
  ///
  /// If provided, the [value] prop is ignored. Note that mutating
  /// `controller.text` yourself updates the displayed text but does not fire
  /// [onChanged], matching Flutter's `EditableText` semantics. See [onChanged].
  final TextEditingController? controller;

  /// Custom states for dynamic styling (e.g., 'error', 'success').
  final Set<String>? states;

  /// Input formatters to apply.
  final List<TextInputFormatter>? inputFormatters;

  /// The one decimal mark an [InputType.number] field holds, `null` by default.
  ///
  /// Pass the mark the user's locale writes (`,` in Turkish or German). Stating
  /// it, `.` included, turns a `.` or `,` typed one at a time into this mark,
  /// since a number keyboard may offer only the other one; a longer insert with
  /// the other mark is refused. With `null` the field holds a `.` and drops a
  /// typed `,`, so `1,234` reads `1234`. The field's text carries this mark:
  /// converting it to the `.` a wire format expects is the caller's job.
  /// Ignored when [inputFormatters] is given, since caller formatters replace
  /// the number filter entirely.
  ///
  /// One character, never a digit, `+` or `-`: either would let the filter
  /// accept `1-2` as a number. Both rules are debug asserts.
  final String? decimalSeparator;

  /// Text capitalization behavior.
  ///
  /// Defaults to `TextCapitalization.none`.
  final TextCapitalization textCapitalization;

  /// Whether to enable autocorrect.
  final bool autocorrect;

  /// Whether to show suggestions (predictive text).
  final bool enableSuggestions;

  /// Widget to display before the input field (e.g., icon).
  ///
  /// Example:
  /// ```dart
  /// WInput(
  ///   prefix: Icon(Icons.email, size: 20),
  ///   className: 'pl-10 p-3 border rounded-lg',
  /// )
  /// ```
  final Widget? prefix;

  /// Widget to display after the input field (e.g., visibility toggle).
  ///
  /// Example:
  /// ```dart
  /// WInput(
  ///   suffix: IconButton(
  ///     icon: Icon(Icons.visibility),
  ///     onPressed: () => toggleVisibility(),
  ///   ),
  /// )
  /// ```
  final Widget? suffix;

  /// Optional accessibility label override.
  ///
  /// When set, this string is used as the `label` of the underlying
  /// `Semantics(textField: true, ...)` node (and therefore the resulting
  /// `aria-label` on Flutter web). When `null` (default), the [placeholder]
  /// is used as the Semantics label. Form-integrated wrappers such as
  /// [WFormInput] supply this to override the placeholder with the form
  /// field's `label`.
  final String? semanticLabel;

  /// Creates a new [WInput] instance.
  const WInput({
    super.key,
    this.value,
    this.onChanged,
    this.type = InputType.text,
    this.className,
    this.placeholderClassName,
    this.placeholder,
    this.enabled = true,
    this.readOnly = false,
    this.autofocus = false,
    this.keyboardType,
    this.decimal = true,
    this.signed = true,
    this.keyboardAppearance,
    this.textInputAction,
    this.autofillHints = const <String>[],
    this.onSubmitted,
    this.onEditingComplete,
    this.onTap,
    this.onTapOutside,
    this.maxLines,
    this.minLines = 1,
    this.focusNode,
    this.controller,
    this.states,
    this.inputFormatters,
    this.decimalSeparator,
    this.textCapitalization = TextCapitalization.none,
    this.autocorrect = true,
    this.enableSuggestions = true,
    this.prefix,
    this.suffix,
    this.semanticLabel,
  }) : assert(
         decimalSeparator == null || decimalSeparator.length == 1,
         'decimalSeparator must be a single character.',
       ),
       assert(
         value == null || controller == null,
         'WInput: pass value (controlled) or controller (external), not both; '
         'value is ignored when controller is set.',
       );

  @override
  State<WInput> createState() => _WInputState();
}

class _WInputState extends State<WInput>
    with WidgetsBindingObserver
    implements TextSelectionGestureDetectorBuilderDelegate {
  /// Default content padding (12 horizontal / 8 vertical) used when className
  /// supplies no `p-*`.
  static const EdgeInsets _defaultContentPadding = EdgeInsets.symmetric(
    horizontal: 12,
    vertical: 8,
  );

  /// Default visual box matching the previous Material defaults: a 1px grey
  /// border at a 4px radius. Applied when className resolves no decoration.
  static const double _defaultBorderWidth = 1.0;
  static const double _defaultBorderRadius = 4.0;
  static const Color _defaultBorderColor = Color(0xFFD1D5DB); // grey.shade300

  /// The floating-cursor anchor colour (the grey ghost caret an iOS trackpad
  /// drag leaves at the text position): iOS inactive grey, `#999999`, the
  /// same constant Material and Cupertino text fields use.
  static const Color _backgroundCursorColor = Color(0xFF999999);

  /// Shared, stateless handle controls; one instance serves every field.
  static final WindTextSelectionHandleControls _selectionControls =
      WindTextSelectionHandleControls();

  late TextEditingController _controller;
  late FocusNode _focusNode;
  bool _isFocused = false;
  bool _ownsController = false;
  bool _ownsFocusNode = false;

  /// Stable identity for the EditableText element. A conditional prefix/suffix
  /// (e.g. a clear button that appears once the field has text) changes the
  /// field's ancestor chain between the Row and no-Row layouts; without a
  /// GlobalKey Flutter would destroy and rebuild the EditableText on that
  /// switch, dropping focus mid-typing. The key moves the same element instead.
  ///
  /// Typed `GlobalKey<EditableTextState>` because it doubles as the delegate's
  /// [editableTextKey]: the [TextSelectionGestureDetectorBuilder] reaches
  /// through it to `currentState!.renderEditable` to hit-test taps/drags in
  /// global coordinates. There is exactly ONE key (no second instance), so the
  /// gesture layer and the focus-preserving element move are the same node.
  final GlobalKey<EditableTextState> _editableTextKey =
      GlobalKey<EditableTextState>();

  /// Builds the native selection gesture layer (tap-to-focus, drag-select,
  /// double-tap word, long-press) around the EditableText. This is the
  /// framework's canonical Material-free recipe (the one `CupertinoTextField`
  /// uses): instead of a hand-rolled whole-box [GestureDetector], the builder
  /// hit-tests against the EditableText's [RenderEditable] in global coords, so
  /// it handles glyph-level selection AND whole-box taps in one detector.
  late final _WInputSelectionGestureDetectorBuilder
  _selectionGestureDetectorBuilder;

  // === TextSelectionGestureDetectorBuilderDelegate ===

  /// The single [GlobalKey] the gesture builder uses to reach the EditableText.
  @override
  GlobalKey<EditableTextState> get editableTextKey => _editableTextKey;

  /// iOS force-press (3D Touch) selection support. A getter, not an initState
  /// cache, so `debugDefaultTargetPlatformOverride` in tests takes effect.
  @override
  bool get forcePressEnabled => defaultTargetPlatform == TargetPlatform.iOS;

  /// Whether the user may select text. Mirrors the EditableText's own
  /// `enableInteractiveSelection` gate: selection UI needs an [Overlay] to host
  /// its handles/toolbar and a disabled field exposes none of it.
  @override
  bool get selectionEnabled =>
      Overlay.maybeOf(context) != null && widget.enabled;

  @override
  void initState() {
    super.initState();
    _initController();
    _initFocusNode();
    _selectionGestureDetectorBuilder = _WInputSelectionGestureDetectorBuilder(
      state: this,
    );
    WidgetsBinding.instance.addObserver(this);
  }

  void _initController() {
    if (widget.controller != null) {
      _controller = widget.controller!;
      _ownsController = false;
    } else {
      _controller = TextEditingController(text: widget.value ?? '');
      _ownsController = true;
    }
    _controller.addListener(_onCaretMoved);
  }

  /// The clearance used by the LAST build, so a rebuild is only spent when the
  /// caret has actually changed how much field sits below it.
  double _clearanceAtLastBuild = 0;

  /// Keeps [_clearanceBelowCaret] live as the caret descends.
  ///
  /// It is read during `build`, and typing does not rebuild this widget:
  /// `EditableText` owns the text and the only controller listener here drives
  /// the placeholder, whose subtree collapses the moment the field is not
  /// empty. So without this the padding stays the one computed at focus, while
  /// `EditableText` re-reveals the caret on every keystroke, and a field taller
  /// than the visible area walks its top off the screen as the reader types.
  /// Measured on a 40-line field: top 12 after the tap, -534 after typing to
  /// the last line.
  void _onCaretMoved() {
    if (!mounted || !_focusNode.hasFocus) return;

    // After the frame, because the controller notifies SYNCHRONOUSLY on a text
    // change and the render editable has not laid the new text out yet: read
    // now and the caret rect is the one from before the keystroke, the
    // difference is zero, and this bails for good. Measured that way the
    // padding stayed at its focus-time 582 through forty typed lines.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_focusNode.hasFocus) return;

      // Only when it moved enough to matter, so an ordinary keystroke inside
      // one line costs nothing.
      if ((_clearanceBelowCaret - _clearanceAtLastBuild).abs() < 1) return;

      setState(() {});

      // And show the caret again with the corrected padding. The reveal that
      // came with the keystroke used the stale one, so the view is already
      // wherever that put it and a new padding alone does not move it back.
      // Measured without this: the padding fell from 582 to 36 exactly as it
      // should and the field stayed 534 pixels above the top of the screen.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_focusNode.hasFocus) return;
        _editableTextKey.currentState?.bringIntoView(
          _controller.selection.extent,
        );
      });
    });
  }

  void _initFocusNode() {
    if (widget.focusNode != null) {
      _focusNode = widget.focusNode!;
      _ownsFocusNode = false;
    } else {
      _focusNode = FocusNode();
      _ownsFocusNode = true;
    }
    _focusNode.addListener(_onFocusChange);
    // The listener reports changes only, so a node swapped in by a rebuild
    // brings the focus it already has or lacks.
    _isFocused = _focusNode.hasFocus;
  }

  void _onFocusChange() {
    if (mounted) {
      setState(() {
        _isFocused = _focusNode.hasFocus;
      });
    }

    if (_focusNode.hasFocus) _measureForScrollPadding();
  }

  /// The field's own rendered height, measured after layout.
  ///
  /// Feeds [_scrollPadding]. Zero until the first frame has laid out, which is
  /// before anything can be focused, so the default padding covers that window.
  double _measuredHeight = 0;

  /// The padding `EditableText` keeps around the CARET when it scrolls itself
  /// into view, widened below by this field's own height.
  ///
  /// The default `EdgeInsets.all(20)` clears the caret, and on one line the
  /// caret and the field are the same box so that is the whole field. On
  /// several they are not: the caret sits on the first line and everything
  /// below it stays under the keyboard. Handing the field's height to the
  /// mechanism Flutter already runs, on every metrics frame, aims it at the
  /// whole field rather than at the caret alone. Reported against a three-line
  /// update composer where the keyboard covered all but the first line.
  /// Plus the keyboard toolbar, which occludes and is not in `viewInsets`.
  ///
  /// [WKeyboardActions] draws its bar in an overlay at `bottom:
  /// viewInsets.bottom`, so it sits ON TOP of the keyboard and the engine knows
  /// nothing about it. A field that cleared the keyboard alone came out from
  /// under it and straight under the toolbar, which is what a three-line
  /// composer showing half of its first line was. Zero wherever no toolbar is
  /// mounted, which is every platform it is gated off.
  EdgeInsets get _scrollPadding => EdgeInsets.fromLTRB(
    20,
    20,
    20,
    20 + _clearanceAtLastBuild + WKeyboardToolbarInset.of(context),
  );

  /// How much of the field extends BELOW the caret, right now.
  ///
  /// This and not the field's whole height, because `EditableText` inflates the
  /// CARET rect by `scrollPadding` rather than the field's
  /// (`editable_text.dart`, `caretPadding.inflateRect(rectToReveal)`). The two
  /// agree only while the caret is on line one. Once the reader types down to
  /// the last line, a term of the full height reserves a second field below the
  /// caret: measured on a 156px field, the bottom came to rest 112px clear of
  /// the keyboard instead of 42, and a field taller than the visible area has
  /// its top pushed off the screen that way. That is the failure the earlier
  /// `ensureVisible` version had, reintroduced through the padding.
  ///
  /// Falls back to the whole height before the first layout, where there is no
  /// caret geometry to ask about and the caret is at the top anyway.
  double get _clearanceBelowCaret {
    final RenderEditable? editable =
        _editableTextKey.currentState?.renderEditable;
    if (editable == null || !editable.hasSize) return _measuredHeight;

    // `getEndpointsForSelection` RATHER THAN `getLocalRectForCaret`, and the
    // difference is that one of them leaves this render object and the other
    // does not. This runs during `build`, where an ancestor inserted THIS frame
    // has no size yet.
    //
    // `getLocalRectForCaret` ends in `_snapToPhysicalPixel`, which calls
    // `localToGlobal`, which walks every ancestor's `applyPaintTransform`.
    // `RenderFractionalTranslation.applyPaintTransform` reads `size` with no
    // layout guard, and `RenderBox.size` THROWS rather than asserting. A slide
    // route transition builds exactly that object, so pushing a route while a
    // field is focused crashed the field into an `ErrorWidget`.
    //
    // MEASURED on an iPhone on 2026-09-18, release: `StateError: RenderBox was
    // not laid out: RenderFractionalTranslation`. The `hasSize` guard above
    // could never have caught it, because the editable itself IS laid out; the
    // object without a size is an ancestor.
    //
    // `getEndpointsForSelection` computes the same metrics from `_textPainter`
    // and `_paintOffset` and never leaves this box. For a collapsed selection
    // it answers one point at the line bottom rather than the caret bottom, a
    // sub-pixel difference this getter cannot feel: it is already documented as
    // generous by the top padding, and its consumer compares with a 1px
    // threshold.
    // AN INVALID SELECTION IS TREATED AS OFFSET 0, not as "give up and reserve
    // the whole field". Review found the path and it is ordinary rather than
    // theoretical: `_updateControllerValue` assigns `_controller.text`, whose
    // setter forces `TextSelection.collapsed(offset: -1)`, and when the new
    // value is EMPTY neither branch below it restores a valid one. So a focused
    // field whose `value` prop is set to `''` arrives here with no selection.
    //
    // Returning `_measuredHeight` there would be the over-reserve this getter's
    // own docblock warns about, about a line height more than the old code
    // computed. An empty field's caret is at the start, so offset 0 is both
    // correct and the number that was already being produced.
    final TextPosition extent = _controller.selection.isValid
        ? _controller.selection.extent
        : const TextPosition(offset: 0);

    final double caretBottom = editable
        .getEndpointsForSelection(TextSelection.fromPosition(extent))
        .first
        .point
        .dy;

    // Measured against the FIELD's height rather than the editable's, so the
    // field's own bottom padding is reserved too. Generous by the top padding,
    // which costs a few pixels of clearance and never under-reserves.
    return math.max(
      0,
      math.min(_measuredHeight, _measuredHeight - caretBottom),
    );
  }

  /// The keyboard arriving is what makes a focused field need moving.
  ///
  /// Focus alone is not the signal: at the moment focus lands the keyboard has
  /// not been reported, the viewport is still full height, and a field near the
  /// bottom is genuinely visible, so a scroll computed then correctly does
  /// nothing. The viewport shrinks one metrics change later, and that is where
  /// the field goes under. `EditableText` listens here for the same reason.
  @override
  void didChangeMetrics() {
    super.didChangeMetrics();
    if (_focusNode.hasFocus) _measureForScrollPadding();
  }

  /// Records the field's own height for [_scrollPadding].
  ///
  /// Deferred to the end of the frame because the box has not been laid out at
  /// the moment focus arrives, and re-run on every metrics change because the
  /// field can be a different size by the time the keyboard has finished
  /// arriving.
  void _measureForScrollPadding() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_focusNode.hasFocus) return;

      // `context.size` asserts when the element has not been laid out, which
      // an offstage route focusing a field reaches.
      final RenderObject? box = context.findRenderObject();
      if (box is! RenderBox || !box.hasSize) return;

      if (box.size.height != _measuredHeight) {
        setState(() => _measuredHeight = box.size.height);
      }
    });
  }

  @override
  void didUpdateWidget(WInput oldWidget) {
    super.didUpdateWidget(oldWidget);

    // Handle controller change
    if (widget.controller != oldWidget.controller) {
      _controller.removeListener(_onCaretMoved);
      if (_ownsController) {
        _controller.dispose();
      }
      _initController();
    }

    // Handle focus node change
    if (widget.focusNode != oldWidget.focusNode) {
      _focusNode.removeListener(_onFocusChange);
      if (_ownsFocusNode) {
        _focusNode.dispose();
      }
      _initFocusNode();
    }

    // Sync external value with internal controller
    // Only if we own the controller and value prop changed
    if (_ownsController &&
        widget.value != oldWidget.value &&
        widget.value != _controller.text) {
      _updateControllerValue(widget.value ?? '');
    }
  }

  /// Updates controller text while preserving cursor position
  void _updateControllerValue(String newValue) {
    final currentSelection = _controller.selection;
    _controller.text = newValue;

    // Try to preserve cursor position
    if (currentSelection.isValid && currentSelection.end <= newValue.length) {
      _controller.selection = currentSelection;
    } else if (newValue.isNotEmpty) {
      _controller.selection = TextSelection.collapsed(offset: newValue.length);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.removeListener(_onCaretMoved);
    _focusNode.removeListener(_onFocusChange);
    if (_ownsFocusNode) {
      _focusNode.dispose();
    }
    if (_ownsController) {
      _controller.dispose();
    }
    super.dispose();
  }

  /// Gives a focused field's remote keys to navigation, under
  /// [WindThemeData.remoteNavigation].
  ///
  /// This runs as the field's nearest ancestor handler, so it hears a key
  /// before `DefaultTextEditingShortcuts`, which binds every arrow to a caret
  /// move on Apple platforms and sits at the app root. The field's own
  /// `DirectionalFocusAction.forTextField` cannot help: it ignores the
  /// directional intent by design.
  ///
  /// Back (`goBack`, the Siri Remote's Menu) and Escape unfocus the field and
  /// are handled, because an unhandled `goBack` makes the engine pop the route
  /// and the form under the field goes with it. With nothing focused here the
  /// key never reaches this handler, so Menu pops as usual.
  ///
  /// An arrow on a single-line field moves focus that way. Where nothing lies
  /// that way the arrow is left unhandled, so an ancestor (a page that opens
  /// its side rail on Left) still hears it. A multi-line field keeps its
  /// arrows for the caret.
  KeyEventResult _handleRemoteKey(KeyEvent event, {required bool singleLine}) {
    // A release changes nothing: the press already moved focus away from here.
    if (event is KeyUpEvent) return KeyEventResult.ignored;

    final LogicalKeyboardKey key = event.logicalKey;
    if (key == LogicalKeyboardKey.goBack || key == LogicalKeyboardKey.escape) {
      // Back to the control focused before the field, so the remote still
      // has a focus to move from; the default disposition leaves none.
      _focusNode.unfocus(
        disposition: UnfocusDisposition.previouslyFocusedChild,
      );
      return KeyEventResult.handled;
    }

    final TraversalDirection? direction = switch (key) {
      LogicalKeyboardKey.arrowUp => TraversalDirection.up,
      LogicalKeyboardKey.arrowDown => TraversalDirection.down,
      LogicalKeyboardKey.arrowLeft => TraversalDirection.left,
      LogicalKeyboardKey.arrowRight => TraversalDirection.right,
      _ => null,
    };
    if (direction == null || !singleLine) return KeyEventResult.ignored;

    return _focusNode.focusInDirection(direction)
        ? KeyEventResult.handled
        : KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    WindPerfCounters.recordWidgetBuild('WInput');

    // Read once, here, rather than from inside the `_scrollPadding` getter.
    // Recording it there made a getter that MUTATES: any second read, a debug
    // print or a future caller, silently rearmed `_onCaretMoved`'s difference
    // test and swallowed the corrective `bringIntoView` that follows it.
    _clearanceAtLastBuild = _clearanceBelowCaret;

    // Build the states the field is in without focus, and with it. Both are
    // parsed so the flex wrapper below can be decided by what focus can ask
    // for rather than by what it asks for right now; the others follow the
    // shape, which covers every state of the className.
    final Set<String> restStates = {
      ...?widget.states,
      if (!widget.enabled) 'disabled',
      if (widget.readOnly) 'readonly',
    };
    final Set<String> focusStates = {...restStates, 'focus'};

    // One lookup for the whole build: the aliases below, the brightness and
    // the remote navigation further down.
    final WindThemeData? windTheme = WindTheme.maybeDataOf(context);
    // The field resolves no percentage padding or limit, so one never takes a
    // side or a limit from a pixel class or from the default.
    final String? className = widget.className == null
        ? null
        : wWithoutPercentLimits(
            context,
            wWithoutPercentPadding(context, widget.className!),
          );
    final bool focusAware =
        className != null &&
        WindClassFacts.of(
          windTheme == null
              ? className
              : WindParser.expandedClassName(className, windTheme),
        ).mentionsFocus;
    final (
      style: WindStyle restStyles,
      shape: WindStateShape? shape,
    ) = className != null
        ? WindParser.parseWithShape(className, context, states: restStates)
        : (style: const WindStyle(), shape: null);
    final WindStyle focusStyles = focusAware
        ? WindParser.parse(className, context, states: focusStates)
        : restStyles;

    // Parse styles with current states
    final WindStyle styles = _isFocused ? focusStyles : restStyles;

    final WindLogger? logger = styles.debug
        ? WindLogger(debug: true, widgetName: runtimeType.toString())
        : null;

    if (styles.debug) {
      logger?.logStep("ClassName", "'${widget.className}'");
      logger?.setFinalStyles(styles);
    }

    // Parse placeholder styles
    final WindStyle placeholderStyles = widget.placeholderClassName != null
        ? WindParser.parse(widget.placeholderClassName!, context)
        : const WindStyle();

    // Determine keyboard type and obscure text
    final (TextInputType keyboardType, bool obscureText) = _getKeyboardConfig();

    // Determine max/min lines. Password/single-line types force maxLines == 1,
    // which EditableText asserts when obscureText is true.
    final int? maxLines = widget.type == InputType.multiline
        ? widget.maxLines
        : 1;
    final int minLines = widget.type == InputType.multiline
        ? widget.minLines
        : 1;

    // Build text style from WindStyle, with a brightness-aware baseline color
    // so text stays legible under a bare root with no Material/Cupertino theme.
    // Prefer Wind's effective brightness (the source `dark:` classes resolve
    // against) so the default color matches the rendered background; fall back
    // to the platform brightness only when no WindTheme is present.
    final Brightness? windBrightness = windTheme?.brightness;
    WindPerfCounters.recordInheritedRead(WindInheritedRead.windTheme);
    Brightness? platformBrightness;
    if (windBrightness == null) {
      platformBrightness = MediaQuery.maybePlatformBrightnessOf(context);
      WindPerfCounters.recordInheritedRead(
        WindInheritedRead.mediaQueryBrightness,
      );
    }
    final Brightness brightness =
        windBrightness ?? platformBrightness ?? Brightness.light;
    final Color baselineColor = brightness == Brightness.dark
        ? const Color(0xFFFFFFFF)
        : const Color(0xFF000000);
    // EditableText reads no DefaultTextStyle, so the field takes the ambient
    // face itself, as the `Text` of a label does: the family unless the
    // className names one, and the fallback, which no class can name, always.
    // The size stays out: a field with no `text-*` size paints at
    // kDefaultFontSize, and an em `tracking-*` resolves there.
    final TextStyle ambientStyle = DefaultTextStyle.of(context).style;
    WindPerfCounters.recordInheritedRead(WindInheritedRead.defaultTextStyle);
    final String? fontFamily = styles.fontFamily ?? ambientStyle.fontFamily;
    final List<String>? fontFamilyFallback = ambientStyle.fontFamilyFallback;
    final TextStyle parsedTextStyle = styles.toTextStyle(
      inheritedFontSize: kDefaultFontSize,
    );
    final TextStyle textStyle = parsedTextStyle.color == null
        ? parsedTextStyle.copyWith(color: baselineColor)
        : parsedTextStyle;

    // EditableText requires both cursor colors explicitly (no theme to fall
    // back to). Derive from the resolved text color, mirroring WText's
    // brightness fallback (w_text.dart:181-193).
    final Color cursorColor = styles.color ?? baselineColor;

    // Selection highlight must be visible without a theme: prefer the ring
    // color, else a translucent platform-aware default.
    final Color selectionColor =
        styles.ringColor?.withValues(alpha: 0.4) ??
        (brightness == Brightness.dark
            ? const Color(0x66FFFFFF)
            : const Color(0x663B82F6));

    logger?.setCoreWidget("EditableText");
    logger?.printFinalCode();

    // Interactive selection (handles + long-press toolbar) reaches for the root
    // Overlay; under a bare root with no Overlay it would throw on long-press.
    // Gate it so typing/cursor/focus still work and only selection UI degrades.
    final bool hasOverlay = Overlay.maybeOf(context) != null;

    // Shared by the EditableText and the placeholder Text so both occupy the
    // exact same line height. Without forcing the same strut on the placeholder
    // the empty-vs-filled box height differs by ~1-2px and the field jumps when
    // the user starts typing.
    final StrutStyle strutStyle = StrutStyle(
      forceStrutHeight: true,
      height: styles.effectiveLineHeight,
      fontSize: styles.fontSize,
      fontWeight: styles.fontWeight,
      fontStyle: styles.fontStyle,
      fontFamily: fontFamily,
      fontFamilyFallback: fontFamilyFallback,
    );

    // `text-left`, `text-center` and the rest align the typed text and the
    // placeholder alike; without one the field reads from its start edge.
    final TextAlign textAlign = styles.textAlign ?? TextAlign.start;

    final Widget editableText = EditableText(
      key: _editableTextKey,
      controller: _controller,
      focusNode: _focusNode,
      keyboardType: widget.keyboardType ?? keyboardType,
      // `EditableText` defaults to light, whatever the theme draws.
      keyboardAppearance: widget.keyboardAppearance ?? brightness,
      obscureText: obscureText,
      readOnly: widget.readOnly || !widget.enabled,
      autofocus: widget.autofocus,
      // A single-line field defaults to `done`, so Return closes the keyboard.
      //
      // It used to default to `next`, and Flutter's own handling of `next` is
      // `focusNode.nextFocus()`: the next FOCUSABLE widget, not the next text
      // field. On a real form that order runs through buttons, colour swatches
      // and switches, so the same Return key closed the keyboard on one field
      // (the next focusable was a button) and jumped to a textarea on the next
      // one (the next focusable happened to be editable). A key labelled Next
      // that lands on a colour swatch is worse than one labelled Done.
      //
      // A form that wants field-to-field advance still asks for it explicitly
      // through [textInputAction], which is the only place that intent can be
      // stated correctly: only the form knows its own field order.
      scrollPadding: _scrollPadding,
      textInputAction:
          widget.textInputAction ??
          (widget.type == InputType.multiline
              ? TextInputAction.newline
              : TextInputAction.done),
      autofillHints: widget.autofillHints,
      textCapitalization: widget.textCapitalization,
      autocorrect: widget.autocorrect,
      enableSuggestions: widget.enableSuggestions,
      maxLines: maxLines,
      minLines: minLines,
      style: textStyle.copyWith(
        fontFamily: fontFamily,
        fontFamilyFallback: fontFamilyFallback,
      ),
      strutStyle: strutStyle,
      textAlign: textAlign,
      cursorColor: cursorColor,
      // The floating-cursor anchor (iOS trackpad drag) uses inactive grey by
      // convention, matching Material/Cupertino TextField; it is not the live
      // cursor color.
      backgroundCursorColor: _backgroundCursorColor,
      selectionColor: _isFocused ? selectionColor : null,
      // RenderEditable must NOT handle pointers itself: the gesture layer is the
      // `_selectionGestureDetectorBuilder` wrapping the whole box (below), which
      // hit-tests the RenderEditable in global coords. Leaving this false would
      // double-handle taps (the render box and the builder both reacting).
      rendererIgnoresPointer: true,
      // Interactive selection is gated on an Overlay (which hosts the
      // handles/toolbar): with no Overlay, `enableInteractiveSelection` below
      // is false too, so drag-select / double-tap / long-press are all off and
      // only typing + focus work. A disabled field must expose none of it (a
      // read-only field stays selectable so its text can be copied). The
      // package's own widgets-layer handles serve every platform, so WInput
      // imports neither Material nor Cupertino: they mix in
      // [TextSelectionHandleControls], which suppresses the legacy
      // `buildToolbar` (so `contextMenuBuilder` stays the only toolbar path and
      // the MaterialLocalizations assert is never hit).
      selectionControls: hasOverlay && widget.enabled
          ? _selectionControls
          : null,
      enableInteractiveSelection: hasOverlay && widget.enabled,
      // A fresh closure on every build: EditableText re-shows an open toolbar
      // only when the builder changes, so a tear-off would keep the colours
      // of the brightness the menu opened with.
      contextMenuBuilder: hasOverlay && widget.enabled
          ? (context, editableTextState) =>
                _buildContextMenu(context, editableTextState, brightness)
          : null,
      // Caller-supplied formatters win outright; otherwise InputType.number
      // gets a number filter so it is actually numeric on every platform (the
      // keyboard type alone enforces nothing on web).
      inputFormatters:
          widget.inputFormatters ??
          (widget.type == InputType.number
              ? [
                  _NumberTextInputFormatter(
                    widget.decimalSeparator,
                    decimal: widget.decimal,
                    signed: widget.signed,
                  ),
                ]
              : null),
      onChanged: widget.onChanged,
      onSubmitted: widget.onSubmitted,
      onEditingComplete: widget.onEditingComplete,
      onTapOutside: widget.onTapOutside,
    );

    // A remote has no pointer to leave a field with, so its keys are taken
    // here, between the field's own node and the app's text editing shortcuts.
    final Widget editable = windTheme?.remoteNavigation ?? false
        ? Focus(
            canRequestFocus: false,
            skipTraversal: true,
            includeSemantics: false,
            onKeyEvent: (_, KeyEvent event) =>
                _handleRemoteKey(event, singleLine: maxLines == 1),
            child: editableText,
          )
        : editableText;

    // Build the placeholder text style by inheriting typography from the input
    // and applying a softer color when the placeholder className sets none.
    // Not the ambient face: the placeholder is a `Text` and inherits that
    // itself, and a package font named twice would take its prefix twice.
    final TextStyle hintStyle = _buildHintStyle(
      styles: styles,
      placeholderStyles: placeholderStyles,
      textStyle: textStyle,
      baselineColor: baselineColor,
    );

    // Stack the placeholder behind the EditableText so it shows only when the
    // field is empty (the EditableText-in-Container recipe; no Material hint).
    Widget field = _wrapWithPlaceholder(
      editable,
      hintStyle,
      strutStyle,
      maxLines,
      textAlign,
    );

    // Content padding wraps the text on every side. With a prefix/suffix the
    // text keeps an 8px gap to the adornment while the adornment carries the
    // outer inset to the border; on any side without an adornment the text
    // keeps the full content inset, so it never sits flush against the border.
    //
    // Each adornment is a semantics container: a focusable one (a password
    // field's eye button) cannot merge with the text field, and without a node
    // of its own it would split the field from the label and `enabled` below.
    // Flutter web disables a text field that reports no `enabled`.
    final EdgeInsets contentPadding = styles.padding ?? _defaultContentPadding;
    if (widget.prefix != null || widget.suffix != null) {
      if (widget.prefix != null) {
        WindPerfCounters.recordWrapperEmission('Semantics');
      }
      if (widget.suffix != null) {
        WindPerfCounters.recordWrapperEmission('Semantics');
      }
      field = Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (widget.prefix != null)
            Padding(
              padding: EdgeInsets.only(left: contentPadding.left),
              child: Semantics(container: true, child: widget.prefix),
            ),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(
                left: widget.prefix != null ? 8 : contentPadding.left,
                right: widget.suffix != null ? 8 : contentPadding.right,
                top: contentPadding.top,
                bottom: contentPadding.bottom,
              ),
              child: field,
            ),
          ),
          if (widget.suffix != null)
            // The Row's CrossAxisAlignment.center vertically centers the suffix
            // against the field's natural height. Do NOT wrap it in Center /
            // force a min height: that expands to fill the available height and
            // makes the box grow the moment a suffix appears. The suffix sizes
            // to its own content (give it padding for a larger tap area).
            Padding(
              padding: EdgeInsets.only(right: contentPadding.right),
              child: Semantics(container: true, child: widget.suffix),
            ),
        ],
      );
    } else {
      // A single-line field centres its text in a box taller than the line
      // (`min-h-11`, `h-12`), as a CSS input does; without this the editable
      // fills the box and paints its one line at the top. `heightFactor: 1`
      // keeps the Align one line tall, so it never grows to a large or
      // unbounded max height, while the box's min height still lands through
      // the constraints. Multi-line keeps the top-aligned text.
      if (maxLines == 1) {
        WindPerfCounters.recordWrapperEmission('Align');
        field = Align(
          alignment: AlignmentDirectional.centerStart,
          heightFactor: 1,
          child: field,
        );
      }
      field = Padding(padding: contentPadding, child: field);
    }

    // Wrap in the decorated box (className → BoxDecoration, same path WDiv
    // uses), recomputing on focus so the ring/border reacts to `_isFocused`.
    WindPerfCounters.recordWrapperEmission('DecoratedBox');
    final BoxDecoration decoration = _buildDecoration(styles);
    Widget result = wrapWithBackdropFilter(
      styles: styles,
      // The field's default radius applies when the className sets none.
      borderRadius: decoration.borderRadius,
      child: DecoratedBox(
        decoration: backdropDecoration(decoration, styles)!,
        child: field,
      ),
    );

    // The ring outline while focused, on the field's own corner radius,
    // which falls back to the field's default when className sets none.
    //
    // The wrapper is in the tree whenever the className has a ring in any
    // state, a custom one included, and only its decoration changes: a wrapper
    // that came and went with a state moved every descendant to a new depth, so
    // the prefix, the suffix and the editable all remounted. A focusable suffix (a
    // password eye button) then dropped the focus it had just taken, and Tab
    // never left the field. Unfocused, the decoration paints nothing but keeps
    // the field's corner radius, so the wrapper hit-tests the rounded shape and
    // not the square box around it.
    if (shape?.ring ?? (styles.ringOutline != null)) {
      final BoxDecoration? ring = _isFocused ? styles.ringOutline : null;
      WindPerfCounters.recordWrapperEmission('DecoratedBox');
      result = DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: (ring ?? const BoxDecoration()).copyWith(
          borderRadius: decoration.borderRadius,
        ),
        child: result,
      );
    }

    // Native selection gesture layer wraps the WHOLE decorated box (padding +
    // prefix/suffix Row + DecoratedBox). The builder hit-tests against the
    // EditableText's RenderEditable in global coordinates, so a tap anywhere in
    // the box focuses the field (whole-box tap target, restoring TextField's
    // behavior) while a drag over the glyphs selects text and a double-tap
    // selects a word. Translucent behavior lets the box-area taps reach the
    // builder even where there is no opaque child. Focus flows through the
    // builder's own `onSingleTapUp`/`requestKeyboard`; `onUserTap` only fires
    // `widget.onTap` (see the builder subclass below).
    if (widget.enabled) {
      // The concrete wrapper widget here is a framework-internal type
      // returned by TextSelectionGestureDetectorBuilder.buildGestureDetector,
      // not a stable public class Wind can name; left uncounted.
      result = _selectionGestureDetectorBuilder.buildGestureDetector(
        behavior: HitTestBehavior.translucent,
        child: result,
      );
    } else {
      // Disabled: swallow all pointer events so the field cannot be tapped,
      // focused, or have its cursor placed, honoring the enabled: false
      // contract (the EditableText otherwise still reacts to taps on glyphs).
      WindPerfCounters.recordWrapperEmission('IgnorePointer');
      result = IgnorePointer(child: result);
    }

    // A disabled field takes no keyboard or remote focus either: the field's
    // own node stays focusable, so Tab or an arrow would land on it. Always in
    // the tree, so toggling `enabled` does not remount the field.
    WindPerfCounters.recordWrapperEmission('ExcludeFocus');
    result = ExcludeFocus(excluding: !widget.enabled, child: result);

    // Accessibility: attach the label to EditableText's own isTextField node.
    // A non-container Semantics merges into the descendant node (default
    // explicitChildNodes: false), producing exactly ONE textField node carrying
    // the label, instead of the second node the old container+MergeSemantics
    // wrapper minted. EditableText already reports value + obscured.
    //
    // `enabled` surfaces the disabled state to assistive tech: a disabled field
    // reports isEnabled: false. EditableText's own node only carries isReadOnly
    // (a disabled field is read-only), so without this a screen reader could
    // not distinguish "disabled" from "read-only". The Material TextField in
    // 1.0.0 exposed this flag; the Material-free rewrite must keep parity.
    WindPerfCounters.recordWrapperEmission('Semantics');
    result = Semantics(
      enabled: widget.enabled,
      label: widget.semanticLabel ?? widget.placeholder,
      child: result,
    );

    // Apply Box Model (Margin, Width, Height)
    // WInput needs to respect standard Wind utility classes for sizing and spacing
    final bool hasBoxProps =
        styles.margin != null ||
        styles.width != null ||
        styles.height != null ||
        styles.widthFactor != null ||
        styles.heightFactor != null ||
        styles.constraints != null;

    double? width = styles.width;
    double? height = styles.height;

    // Handle w-full / h-full behavior
    if (styles.widthFactor == 1.0) width = double.infinity;
    if (styles.heightFactor == 1.0) height = double.infinity;

    if (shape != null) {
      // A `focus:m-2` or `error:w-*` would add or drop a layout wrapper with
      // its state, and `Container` elides itself when it has nothing to apply.
      // The two wrappers it would have emitted are built explicitly instead,
      // neutral (zero margin, unconstrained) in a state that sets nothing, so
      // their presence follows the className and not the state.
      if (shape.margin || shape.constraints || shape.fraction) {
        final BoxConstraints? constraints = width != null || height != null
            ? styles.constraints?.tighten(width: width, height: height) ??
                  BoxConstraints.tightFor(width: width, height: height)
            : styles.constraints;
        WindPerfCounters.recordWrapperEmission('Padding');
        WindPerfCounters.recordWrapperEmission('ConstrainedBox');
        result = Padding(
          padding: styles.margin ?? EdgeInsets.zero,
          child: ConstrainedBox(
            constraints: constraints ?? const BoxConstraints(),
            child: result,
          ),
        );
      }
    } else if (hasBoxProps) {
      WindPerfCounters.recordWrapperEmission('Container');
      result = Container(
        margin: styles.margin,
        width: width,
        height: height,
        constraints: styles.constraints,
        child: result,
      );
    }

    // Apply Flexible/Expanded wrapper if flex-auto or flex-1 is present
    // This allows WInput to properly expand in flex containers
    final bool? rowShrinks = WindInputFlexScope.shrinksOf(context, widget);
    if (rowShrinks != null ||
        _flexShape(restStyles) != _flexShape(focusStyles)) {
      // A `focus:flex-1` is a flex child only while focused. `Flexible` with a
      // zero flex and loose fit is how a plain child already sits in a flex, so
      // the wrapper stays and only the flex it carries changes. `flex-auto`,
      // `flex-initial` and `shrink` set a fit and a `flexLooseWeight`, as in
      // the last branch below. In a row that shrinks its children, an input
      // without a share of its own takes the one the row gives them all.
      final int idleFlex =
          (rowShrinks ?? false) &&
              !_keepsWidth(
                styles,
                _isFocused ? focusStates : restStates,
                windTheme,
              )
          ? 1
          : 0;
      WindPerfCounters.recordWrapperEmission('Flexible');
      result = Flexible(
        flex:
            styles.flex ??
            (styles.flexFit != null ? styles.flexLooseWeight ?? 1 : idleFlex),
        fit: styles.flex != null
            ? FlexFit.tight
            : styles.flexFit ?? FlexFit.loose,
        child: result,
      );
    } else if (styles.flex != null) {
      WindPerfCounters.recordWrapperEmission('Expanded');
      result = Expanded(flex: styles.flex!, child: result);
    } else if (styles.flexFit != null) {
      WindPerfCounters.recordWrapperEmission('Flexible');
      result = Flexible(
        flex: styles.flexLooseWeight ?? 1,
        fit: styles.flexFit!,
        child: result,
      );
    }

    // Directionality guarantee: provide a default TextDirection.ltr when no
    // ancestor supplies one, so bare usages outside MaterialApp/WidgetsApp do
    // not throw "No Directionality widget found" (mirrors WText:228-236).
    if (Directionality.maybeOf(context) == null) {
      WindPerfCounters.recordWrapperEmission('Directionality');
      result = Directionality(textDirection: TextDirection.ltr, child: result);
    }

    return result;
  }

  /// Whether `shrink-0` or `flex-none` is active and there is a width to keep.
  ///
  /// An input fills what it is given, so in a row, which sets a child without
  /// flex no bound, one without a width of its own cannot be laid out.
  bool _keepsWidth(
    WindStyle styles,
    Set<String> states,
    WindThemeData? windTheme,
  ) {
    final bool hasWidth =
        styles.width != null || (styles.constraints?.hasBoundedWidth ?? false);
    if (!hasWidth || windTheme == null) return false;

    final String className = WindParser.expandedClassName(
      widget.className!,
      windTheme,
    );
    if (!WindClassFacts.of(className).neverShrinks) return false;

    return WindParser.resolveClasses(
      classTokens(className),
      WindContext.build(
        context,
        states: states,
        readsTextScale: WindClassFacts.of(className).mentionsLargeText,
      ),
    ).any((String token) => token == 'shrink-0' || token == 'flex-none');
  }

  /// Which flex wrapper a style asks for: `flex-*` or a `flex-auto` style fit.
  /// Rest and focus are compared because [WindStateShape] has no flex flag, so
  /// a `flex-*` under a custom state still adds its wrapper with the state.
  static (bool, bool) _flexShape(WindStyle style) =>
      (style.flex != null, style.flexFit != null);

  /// Returns keyboard type and obscureText based on InputType
  (TextInputType, bool) _getKeyboardConfig() {
    return switch (widget.type) {
      InputType.text => (TextInputType.text, false),
      InputType.password => (TextInputType.visiblePassword, true),
      InputType.email => (TextInputType.emailAddress, false),
      InputType.number => (
        TextInputType.numberWithOptions(
          decimal: widget.decimal,
          signed: widget.signed,
        ),
        false,
      ),
      InputType.multiline => (TextInputType.multiline, false),
    };
  }

  /// Builds the visual box from WindStyle, applying the previous Material
  /// defaults (1px grey border, 4px radius) when className resolves none, and
  /// surfacing the focus ring (`ring-*` → `ringColor`/`ringWidth`/`ringShadow`)
  /// as a border + shadow when `_isFocused`.
  BoxDecoration _buildDecoration(WindStyle styles) {
    final BoxDecoration? parsed = styles.decoration;

    final Color? fillColor = parsed?.color;
    final BorderRadius borderRadius = parsed?.borderRadius is BorderRadius
        ? parsed!.borderRadius as BorderRadius
        : BorderRadius.circular(_defaultBorderRadius);

    // Resolve the resting border: className-provided or the grey default.
    // A border width of 0 (border-0) means no border.
    // Any BoxBorder counts: `border-dashed` and `border-dotted` are not a
    // [Border].
    BoxBorder? border;
    if (parsed?.border case final BoxBorder b) {
      border = b.top.width == 0 ? null : b;
    } else {
      border = Border.all(
        color: _defaultBorderColor,
        width: _defaultBorderWidth,
      );
    }

    // Focus ring: promote ring color/width to the border, matching the
    // previous focus-on border behavior. The ring outside it is
    // `WindStyle.ringOutline`, painted over this box in `build`, never a
    // shadow under it: a shadow filled a transparent field with the ring
    // colour.
    if (_isFocused &&
        styles.ringShadow != null &&
        styles.ringShadow!.isNotEmpty) {
      final Color ringColor = styles.ringColor ?? _defaultBorderColor;
      final double ringWidth = styles.ringWidth ?? _defaultBorderWidth;
      border = Border.all(color: ringColor, width: ringWidth);
    }

    return BoxDecoration(
      color: fillColor,
      border: border,
      borderRadius: borderRadius,
      boxShadow: styles.boxShadow,
      gradient: parsed?.gradient,
      image: parsed?.image,
    );
  }

  /// Builds the placeholder text style by inheriting the input's typography and
  /// softening the color when the placeholder className supplies none.
  TextStyle _buildHintStyle({
    required WindStyle styles,
    required WindStyle placeholderStyles,
    required TextStyle textStyle,
    required Color baselineColor,
  }) {
    // With no size class the typed text paints at kDefaultFontSize. The
    // placeholder is a Text and would take the ambient size, so it is stated.
    final WindStyle sizedPlaceholder = placeholderStyles.copyWith(
      fontSize:
          placeholderStyles.fontSize ?? textStyle.fontSize ?? kDefaultFontSize,
    );
    // The placeholder's numeric tokens compose with the field's features,
    // which `TextStyle.merge` would otherwise replace wholesale.
    TextStyle hintStyle = textStyle.merge(
      sizedPlaceholder.toTextStyle(
        inheritedFontFeatures: textStyle.fontFeatures,
      ),
    );

    if (placeholderStyles.color == null) {
      final Color base = styles.color ?? baselineColor;
      hintStyle = hintStyle.copyWith(color: base.withValues(alpha: 0.5));
    }

    return hintStyle;
  }

  /// Stacks the placeholder behind [editable], visible only while the field is
  /// empty. Listens to the controller so it toggles as the user types.
  Widget _wrapWithPlaceholder(
    Widget editable,
    TextStyle hintStyle,
    StrutStyle strutStyle,
    int? maxLines,
    TextAlign textAlign,
  ) {
    if (widget.placeholder == null) {
      return editable;
    }

    return Stack(
      // The placeholder hugs its own width, so the Stack, sized by the
      // full-width EditableText, places it where the typed text would start.
      alignment: switch (textAlign) {
        TextAlign.center => AlignmentDirectional.topCenter,
        TextAlign.end => AlignmentDirectional.topEnd,
        TextAlign.right => Alignment.topRight,
        TextAlign.left => Alignment.topLeft,
        TextAlign.start || TextAlign.justify => AlignmentDirectional.topStart,
      },
      children: [
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: _controller,
          builder: (context, value, child) {
            if (value.text.isNotEmpty) {
              return const SizedBox.shrink();
            }
            // ExcludeSemantics: the visible placeholder must not leak into the
            // accessible name. The single outer Semantics(label: ...) node owns
            // the label (W1); without this exclusion the placeholder Text would
            // merge a duplicate/extra label (e.g. "Email\nEmail").
            return ExcludeSemantics(
              child: IgnorePointer(
                // The placeholder shares the EditableText strut so the box keeps
                // the same height whether it is empty or filled (no jump on the
                // first keystroke).
                child: Text(
                  widget.placeholder!,
                  style: hintStyle,
                  strutStyle: strutStyle,
                  textAlign: textAlign,
                  maxLines: maxLines,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            );
          },
        ),
        editable,
      ],
    );
  }

  /// Builds the package's widgets-layer selection toolbar, whose action labels
  /// read from [WidgetsLocalizations], which is always resolvable (via
  /// `DefaultWidgetsLocalizations`) even with no Material/Cupertino ancestor.
  ///
  /// [context] is the overlay's, which can sit above the field's
  /// [WindTheme], so the palette follows [brightness], the field's own
  /// resolution from its last build, and reaches the toolbar as plain colours.
  /// An action with no label (Live Text has none in [WidgetsLocalizations])
  /// is left out rather than drawn as a blank button.
  Widget _buildContextMenu(
    BuildContext context,
    EditableTextState editableTextState,
    Brightness brightness,
  ) {
    final WidgetsLocalizations localizations = WidgetsLocalizations.of(context);
    final TextSelectionToolbarAnchors anchors =
        editableTextState.contextMenuAnchors;

    final List<WindTextSelectionToolbarButton> buttons = [
      for (final ContextMenuButtonItem item
          in editableTextState.contextMenuButtonItems)
        if (windContextMenuLabel(item, localizations) case final String label)
          WindTextSelectionToolbarButton(
            label: label,
            onPressed: item.onPressed,
          ),
    ];

    if (buttons.isEmpty) {
      return const SizedBox.shrink();
    }

    // Light: white surface, gray-900 text, gray-200 dividers. Dark: slate-800
    // surface, white text, slate-700 dividers.
    final bool dark = brightness == Brightness.dark;

    return WindTextSelectionToolbar(
      anchorAbove: anchors.primaryAnchor,
      anchorBelow: anchors.secondaryAnchor ?? anchors.primaryAnchor,
      backgroundColor: dark ? const Color(0xFF1E293B) : const Color(0xFFFFFFFF),
      foregroundColor: dark ? const Color(0xFFFFFFFF) : const Color(0xFF111827),
      dividerColor: dark ? const Color(0xFF334155) : const Color(0xFFE5E7EB),
      buttons: buttons,
    );
  }
}

/// The gesture layer for [WInput]'s native text selection.
///
/// This is the framework's canonical Material-free recipe: it extends
/// [TextSelectionGestureDetectorBuilder] (the same base `CupertinoTextField`
/// uses) and inherits every default selection gesture (tap-to-focus,
/// drag-select, double-tap word, triple-tap line, long-press, force-press on
/// iOS). It hit-tests against the EditableText's [RenderEditable] in global
/// coordinates via the delegate's `editableTextKey`, so wrapping the whole
/// decorated box preserves both whole-box tap and glyph-level drag-select.
///
/// Only [onUserTap] is overridden, to forward [WInput.onTap]. Focus is NOT
/// requested here: the builder's own `onSingleTapUp` already calls
/// `requestKeyboard`, which focuses the field. Calling `requestFocus` again
/// would be redundant (and the docs of `onUserTap` warn it fires AFTER the
/// focusing tap handler).
class _WInputSelectionGestureDetectorBuilder
    extends TextSelectionGestureDetectorBuilder {
  _WInputSelectionGestureDetectorBuilder({required _WInputState state})
    : _state = state,
      super(delegate: state);

  final _WInputState _state;

  @override
  void onUserTap() {
    _state.widget.onTap?.call();
  }
}

/// Restricts input to a number: an optional leading minus ([WInput.signed]), any
/// number of digits, and at most one [WInput.decimalSeparator] (`.` when none is
/// stated; none at all without [WInput.decimal]). Allows the in-progress states a
/// user types through (`-`, `1.`, `.5`, or `1,` and `,5` with a comma mark).
///
/// With a stated mark, a `.` or `,` typed one at a time becomes it, because a
/// number keyboard may offer only the other one. A longer insert is left alone,
/// so a pasted `1.234` is never turned into another number. Without one, a `,`
/// is dropped, so `1,234` typed with a thousands comma reads `1234`.
///
/// Applied by default for [InputType.number] (web included, where the keyboard
/// type alone enforces nothing) unless the caller supplies their own
/// [WInput.inputFormatters], which then take over entirely.
class _NumberTextInputFormatter extends TextInputFormatter {
  _NumberTextInputFormatter(
    String? decimalSeparator, {
    required bool decimal,
    required bool signed,
  }) : assert(
         decimalSeparator == null ||
             !RegExp(r'[\d+-]').hasMatch(decimalSeparator),
         'decimalSeparator cannot be a digit, "+" or "-".',
       ),
       _separator = decimalSeparator,
       _pattern = RegExp(
         '^${signed ? '-?' : ''}\\d*'
         '${decimal ? '${RegExp.escape(decimalSeparator ?? '.')}?\\d*' : ''}\$',
       );

  /// The mark the caller stated; `null` converts nothing.
  final String? _separator;
  final RegExp _pattern;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final TextEditingValue typed = _withOwnMark(oldValue, newValue);

    return _pattern.hasMatch(typed.text) ||
            _deletesFromRefused(oldValue.text, typed.text)
        ? typed
        : oldValue;
  }

  /// Whether [next] is [held] with one run of characters taken out while [held]
  /// is itself refused: a value set from code, or held when [WInput.decimal] or
  /// [WInput.signed] was turned off. Without it the delete key does nothing
  /// there, as `12.3` is refused like `12.34` was.
  bool _deletesFromRefused(String held, String next) {
    if (next.length >= held.length || _pattern.hasMatch(held)) return false;

    int shared = 0;
    while (shared < next.length && held[shared] == next[shared]) {
      shared++;
    }

    return held.endsWith(next.substring(shared));
  }

  /// [newValue] with a typed `.` or `,` swapped for [_separator]. Both are one
  /// code unit, so the caret and the composing range still hold.
  TextEditingValue _withOwnMark(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (_separator == null) return newValue;

    // Always valid here: `EditableText` puts the caret back at once when
    // `controller.text` is assigned to a focused field.
    final TextSelection selection = oldValue.selection;
    final TextSelection caret = newValue.selection;
    if (!caret.isCollapsed || caret.baseOffset != selection.start + 1) {
      return newValue;
    }

    String replacedBy(String mark) =>
        oldValue.text.replaceRange(selection.start, selection.end, mark);

    for (final String mark in const <String>['.', ',']) {
      if (mark != _separator && newValue.text == replacedBy(mark)) {
        return newValue.copyWith(text: replacedBy(_separator));
      }
    }

    return newValue;
  }
}

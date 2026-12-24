import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../parser/wind_parser.dart';
import '../parser/wind_style.dart';
import '../state/wind_flex_overflow_scope.dart';
import '../state/wind_input_flex_scope.dart';
import '../utils/wind_perf_counters.dart';
import 'w_div.dart';
import 'w_input.dart';
import 'w_text.dart';
import 'wind_flex_child.dart';

const String _kDefaultClassName = 'flex flex-row w-full gap-2';

const String _kDefaultBoxClassName =
    'flex-1 h-[60px] rounded-md border border-gray-300 dark:border-gray-600 '
    'focus:border-blue-500 dark:focus:border-blue-400 '
    'error:border-red-500 dark:error:border-red-400 disabled:opacity-50';

const String _kDefaultDigitClassName =
    'font-mono text-[28px] font-medium text-gray-900 dark:text-white';

const String _kDefaultCaretClassName = 'w-[1px] h-7 bg-gray-900 dark:bg-white';

final RegExp _notADigit = RegExp('[^0-9]');

/// **A Utility-First One-Time Code Input**
///
/// `WCodeInput` draws a code as one box per digit, over a single real text
/// field. The field takes the keyboard, the paste, the platform's one-time-code
/// autofill and the screen reader; the boxes only draw what its controller
/// holds. It is digits only (`0` to `9`), capped at [length].
///
/// The insertion point is always at the end, so the next digit goes where the
/// caret is drawn and Backspace removes the last one. The one selection kept is
/// that of the whole code, which the next key replaces or clears. Inserting at
/// least [length] digits at once (a paste, an autofill) replaces the code with
/// the first [length] of them. The field paints nothing; its long-press menu
/// (paste, select all) still shows. The boxes read left to right in every
/// locale.
///
/// Like [WInput], drive it with [value] and [onChanged] or with a [controller],
/// never both. A code set from outside redraws the boxes, its digits only and
/// up to [length] of them, without calling [onChanged] or [onCompleted].
///
/// ```dart
/// WCodeInput(
///   controller: code,
///   semanticLabel: 'Verification code',
///   invalid: refused,
///   onCompleted: verify,
/// )
/// ```
class WCodeInput extends StatefulWidget {
  /// The code, when no [controller] is given.
  final String? value;

  /// Called with the code after each edit the user makes.
  final ValueChanged<String>? onChanged;

  /// Called when an edit by the user fills the last box, typed or pasted.
  ///
  /// Not called for the code already there, which changes nothing, nor for
  /// deleting from a code set from outside that was longer than [length].
  final ValueChanged<String>? onCompleted;

  /// A controller the caller owns and disposes.
  final TextEditingController? controller;

  /// A focus node the caller owns and disposes.
  final FocusNode? focusNode;

  /// Whether to take focus on mount.
  final bool autofocus;

  /// The number of boxes, and the most digits the field takes.
  final int length;

  /// The field's name for screen readers, such as `'Verification code'`.
  final String? semanticLabel;

  /// Turns the `error:` state on for every box and its content.
  final bool invalid;

  /// Turns the `disabled:` state on and blocks focus and typing.
  final bool disabled;

  /// Classes for the row of boxes.
  ///
  /// Defaults to `'flex flex-row w-full gap-2'`.
  final String? className;

  /// Classes for each box.
  ///
  /// `focus:` is on for the box that takes the next digit while the field has
  /// focus (the last box when all are full, the first while the whole code is
  /// selected). A box without a height is as tall as its content, so an empty
  /// one collapses.
  ///
  /// Defaults to a 60 px tall bordered box sharing the row, with `focus:`,
  /// `error:` and `disabled:` looks and their dark peers.
  final String? boxClassName;

  /// Classes for the digit in a box. A digit too large for its box is scaled
  /// down to fit.
  ///
  /// Defaults to `'font-mono text-[28px] font-medium text-gray-900
  /// dark:text-white'`.
  final String? digitClassName;

  /// Classes for the caret in the empty box that takes the next digit. It does
  /// not blink unless a class such as `animate-pulse` asks for it.
  ///
  /// Defaults to `'w-[1px] h-7 bg-gray-900 dark:bg-white'`.
  final String? caretClassName;

  /// Creates a code input of [length] boxes.
  const WCodeInput({
    super.key,
    this.value,
    this.onChanged,
    this.onCompleted,
    this.controller,
    this.focusNode,
    this.autofocus = false,
    this.length = 6,
    this.semanticLabel,
    this.invalid = false,
    this.disabled = false,
    this.className,
    this.boxClassName,
    this.digitClassName,
    this.caretClassName,
  }) : assert(length > 0, 'WCodeInput needs at least one box.'),
       assert(
         value == null || controller == null,
         'WCodeInput: pass value (controlled) or controller (external), not '
         'both; value is ignored when controller is set.',
       );

  @override
  State<WCodeInput> createState() => _WCodeInputState();
}

class _WCodeInputState extends State<WCodeInput> {
  TextEditingController? _ownedController;
  FocusNode? _ownedFocusNode;

  /// The digits the edit being reported may only have cut down.
  String _digitsBefore = '';

  TextEditingController get _controller =>
      widget.controller ?? _ownedController!;

  FocusNode get _focusNode =>
      widget.focusNode ?? (_ownedFocusNode ??= FocusNode());

  @override
  void initState() {
    super.initState();
    _attachController();
  }

  @override
  void didUpdateWidget(WCodeInput oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (widget.controller != oldWidget.controller) {
      (oldWidget.controller ?? _ownedController)?.removeListener(
        _pinSelectionToEnd,
      );
      _ownedController?.dispose();
      _ownedController = null;
      _attachController();
    } else if (widget.controller == null &&
        widget.value != oldWidget.value &&
        widget.value != _controller.text) {
      _controller.text = widget.value ?? '';
    }

    if (widget.focusNode != null) {
      _ownedFocusNode?.dispose();
      _ownedFocusNode = null;
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_pinSelectionToEnd);
    _ownedController?.dispose();
    _ownedFocusNode?.dispose();
    super.dispose();
  }

  void _attachController() {
    if (widget.controller == null) {
      _ownedController = TextEditingController(text: widget.value ?? '');
    }
    _controller.addListener(_pinSelectionToEnd);

    // After the frame: a caller's controller notifies the caller's listeners,
    // which may call setState and so must not run during this build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _pinSelectionToEnd();
    });
  }

  /// Keeps the insertion point after the last digit, whatever moved it (a tap,
  /// an arrow key, the keyboard), so the caret the boxes draw is where the next
  /// key lands. A selection of the whole code stays, or "Select all" would do
  /// nothing.
  void _pinSelectionToEnd() {
    final int end = _controller.text.length;
    final TextSelection selection = _controller.selection;
    final bool allOrNone = selection.start == 0 || selection.start == end;
    if (allOrNone && selection.end == end) return;

    _controller.selection = TextSelection.collapsed(offset: end);
  }

  /// Replaces the field with a whole code inserted into it, as a paste or the
  /// platform's autofill does, where the length limiter would cut its end off.
  TextEditingValue _takeWholeCode(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    // 1. A replaced selection holds nothing old, so the limiter cuts it right.
    final String before = oldValue.text.replaceAll(_notADigit, '');
    final String after = newValue.text;
    _digitsBefore = before;
    if (!oldValue.selection.isCollapsed ||
        after.length - before.length < widget.length) {
      return newValue;
    }

    // 2. Look from the end, where the insertion point is: text that repeats
    // would also match further left.
    for (int at = before.length; at >= 0; at--) {
      if (!after.startsWith(before.substring(0, at)) ||
          !after.endsWith(before.substring(at))) {
        continue;
      }
      final String code = after.substring(at, at + widget.length);
      _digitsBefore = '';

      return TextEditingValue(
        text: code,
        selection: TextSelection.collapsed(offset: code.length),
      );
    }

    return newValue;
  }

  void _handleChanged(String code) {
    widget.onChanged?.call(code);
    // Only a user edit reaches here, and one that changed the text, so a full
    // field has just been completed, unless it was cut down from a longer code
    // set from outside.
    final bool wasCutDown =
        _digitsBefore.length > widget.length && _digitsBefore.startsWith(code);
    if (code.length == widget.length && !wasCutDown) {
      widget.onCompleted?.call(code);
    }
  }

  /// Whether [row] scrolls along its main axis, which leaves a flex child no
  /// bound to share. `WDiv` decides the same from the same fields.
  static bool _scrolls(WindStyle row) {
    bool scrolling(WindOverflow? overflow) =>
        overflow == WindOverflow.auto || overflow == WindOverflow.scroll;

    return scrolling(row.overflow) ||
        scrolling(
          row.flexDirection == Axis.vertical ? row.overflowY : row.overflowX,
        );
  }

  /// Gives [child] the flex share [style] asks for, at this level of the tree,
  /// unless the flex around it [scrolls] and so has none to give.
  ///
  /// With [rowShrinks] given, a [child] that asks for none takes the loose
  /// share the row gives its children, or holds a zero one, so a class that
  /// turns on or off never mounts the field again ([WindInputFlexScope]). A
  /// hidden one with a flex class holds a zero share for the same reason.
  ///
  /// A `WDiv` adds its `Expanded` around its own box, which may sit under a
  /// render object (the stack here) where no flex can read it; the scope tells
  /// the `WDiv` to leave it to us.
  Widget _withFlex(
    WindStyle style,
    Widget child, {
    required bool scrolls,
    bool? rowShrinks,
  }) {
    final WindStyle? own = wActiveFlex(style);
    final bool holds =
        rowShrinks != null ||
        (style.isHidden &&
            style.positionType != WindPositionType.absolute &&
            (style.flex != null || style.flexFit != null));
    if (scrolls || (own == null && !holds)) return child;

    final int looseFlex = own == null
        ? (rowShrinks ?? false ? 1 : 0)
        : own.flexLooseWeight ?? 1;

    // Never an `Expanded`: another widget type would mount the field again.
    return Flexible(
      flex: own?.flex ?? looseFlex,
      fit: own?.flex != null ? FlexFit.tight : own?.flexFit ?? FlexFit.loose,
      child: WindFlexOverflowScope(skipExpanded: true, child: child),
    );
  }

  Widget _buildBox(BuildContext context, int index, {required bool scrolls}) {
    // A code set from outside may hold anything; the boxes draw its digits.
    final String digits = _controller.text.replaceAll(_notADigit, '');
    // The next key replaces a selected code, from the first box.
    final int next = _controller.selection.isCollapsed
        ? math.min(digits.length, widget.length - 1)
        : 0;
    final bool active =
        !widget.disabled && _focusNode.hasFocus && index == next;
    final Set<String> states = <String>{
      if (widget.invalid) 'error',
      if (widget.disabled) 'disabled',
      if (active) 'focus',
    };

    final WindStyle style = WindParser.parse(
      widget.boxClassName ?? _kDefaultBoxClassName,
      context,
      states: states,
    );

    Widget content = const SizedBox.shrink();
    if (index < digits.length) {
      content = WText(
        digits[index],
        className: widget.digitClassName ?? _kDefaultDigitClassName,
        states: states,
      );
    } else if (active) {
      content = WDiv(
        className: widget.caretClassName ?? _kDefaultCaretClassName,
        states: states,
      );
    }

    // The box takes a parsed style and not a className: a `focus:` className
    // would wrap it in an anchor of its own, with a focus node and a Tab stop,
    // and the state is decided here, not by focus on the box.
    return _withFlex(
      style,
      WDiv(
        style: style,
        child: Center(
          heightFactor: 1,
          child: FittedBox(fit: BoxFit.scaleDown, child: content),
        ),
      ),
      scrolls: scrolls,
    );
  }

  /// The row of boxes, hidden from the screen reader and the focus order.
  Widget _buildBoxes() {
    // A code reads left to right in every locale.
    return Directionality(
      textDirection: TextDirection.ltr,
      child: ExcludeSemantics(
        child: ExcludeFocus(
          child: ListenableBuilder(
            listenable: Listenable.merge(<Listenable>[_controller, _focusNode]),
            builder: (BuildContext context, Widget? child) {
              final String row = widget.className ?? _kDefaultClassName;
              // Read from the class and not from the scope the row publishes:
              // a `Builder` below it would hide each box's `Flexible` from a
              // row that clips, which would then add one of its own.
              final bool scrolls = _scrolls(WindParser.parse(row, context));

              return WDiv(
                className: row,
                children: <Widget>[
                  for (int index = 0; index < widget.length; index++)
                    _buildBox(context, index, scrolls: scrolls),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  /// The real field, stretched over the boxes.
  ///
  /// A colour filter keeps none of what it paints (text, carets, the floating
  /// cursor, the border). Not `Opacity(0)`: that skips painting, and with it
  /// the layer the paste menu is anchored to. The selection handles paint in
  /// the overlay, past the filter, and take their colour from the style here.
  Widget _buildField() {
    return ColorFiltered(
      colorFilter: const ColorFilter.mode(Color(0x00000000), BlendMode.dstIn),
      child: DefaultSelectionStyle.merge(
        cursorColor: const Color(0x00000000),
        child: WInput(
          controller: _controller,
          focusNode: _focusNode,
          autofocus: widget.autofocus,
          enabled: !widget.disabled,
          type: InputType.number,
          keyboardType: TextInputType.number,
          autofillHints: const <String>[AutofillHints.oneTimeCode],
          inputFormatters: <TextInputFormatter>[
            FilteringTextInputFormatter.deny(_notADigit),
            TextInputFormatter.withFunction(_takeWholeCode),
            LengthLimitingTextInputFormatter(
              widget.length,
              maxLengthEnforcement: MaxLengthEnforcement.enforced,
            ),
          ],
          onChanged: _handleChanged,
          semanticLabel: widget.semanticLabel,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    WindPerfCounters.recordWidgetBuild('WCodeInput');

    return _withFlex(
      WindParser.parse(widget.className ?? _kDefaultClassName, context),
      Stack(
        alignment: Alignment.topLeft,
        fit: StackFit.passthrough,
        children: <Widget>[
          _buildBoxes(),
          Positioned.fill(child: _buildField()),
        ],
      ),
      scrolls: WindFlexOverflowScope.maybeOf(context)?.skipExpanded ?? false,
      rowShrinks: WindInputFlexScope.shrinksOf(context, widget),
    );
  }
}

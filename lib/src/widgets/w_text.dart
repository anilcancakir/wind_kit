import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart'
    show PointerEnterEventListener, PointerExitEventListener;
import 'package:material_ui/material_ui.dart';

import '../parser/wind_class_facts.dart';
import '../parser/wind_parser.dart';
import '../parser/wind_style.dart';
import '../state/wind_anchor_state.dart';
import '../state/wind_anchor_state_provider.dart';
import '../state/wind_flex_overflow_scope.dart';
import '../utils/wind_helpers.dart';
import '../utils/wind_logger.dart';
import '../utils/wind_perf_counters.dart';
import 'w_span.dart';
import 'wind_backdrop_filter.dart';
import 'wind_flex_child.dart';
import 'wind_fraction_width.dart';
import 'wind_paint_order.dart';
import 'wind_percent_padding.dart';
import 'wind_self_placement.dart';

/// **The Utility-First Text Component**
///
/// `WText` is the specialized widget for rendering typography in the Wind framework.
/// It applies the "Intelligent Composition" philosophy to text, separating
/// typography styles (font, color, line-height) from layout styles (padding, margin, flex).
///
/// It acts as a "Controller", delegating parsing to [WindParser] and
/// rendering to specialized private builders.
///
/// ### Supported Features:
/// - **Typography:** `text-lg`, `font-bold`, `uppercase`, `text-center`
/// - **Colors:** `text-blue-500`, `text-opacity-50`, `text-[#FF0000]`
/// - **Formatting:** `truncate`, `line-clamp-2`, `leading-loose`, `tracking-wide`
/// - **Decoration:** `underline`, `line-through`
/// - **Layout:** `p-4`, `m-2`, `w-full`, `w-32`, `max-w-md`, `flex-1` (when
///   inside Flex)
///
/// ### Example Usage:
///
/// ```dart
/// WText(
///   'Hello World',
///   className: 'text-xl text-blue-500 font-bold text-center p-4 uppercase',
/// )
/// ```
///
/// [WText.rich] draws one paragraph whose parts carry their own className,
/// and a [WSpan.onTap] makes one of them a link.
///
/// See also:
///
///  * [WDiv], which is the primary container for composing layouts around `WText` nodes.
///  * [WAnchor], which wraps `WText` when interactive states (hover, focus) are needed.
class WText extends StatelessWidget {
  /// The text string to display; for a [WText.rich] the texts of all its
  /// [spans] in one string, the `hidden` ones included.
  String get data => _data ?? spans!.map((WSpan span) => span.text).join();

  final String? _data;

  /// The parts of a [WText.rich]; null for a plain text.
  final List<WSpan>? spans;

  /// The string of Tailwind-like utility classes.
  ///
  /// Supports:
  /// - **Font:** `font-sans`, `font-bold`, `italic`
  /// - **Size:** `text-xs`, `text-xl`, `text-4xl`
  /// - **Color:** `text-white`, `text-slate-500`
  /// - **Align:** `text-center`, `text-right`
  /// - **Spacing:** `p-2`, `m-4` (applied to container)
  ///
  /// Example:
  /// ```dart
  /// className: "text-lg font-semibold text-gray-800 p-2"
  /// ```
  final String? className;

  /// An explicit WindStyle object to serve as the base style.
  final WindStyle? style;

  /// Explicit TextStyle to merge with the parsed styles.
  ///
  /// **Usage:**
  /// Use this when you want to inherit from standard Flutter themes or
  /// apply dynamic TextStyle properties not available in utility classes.
  ///
  /// *Note: `className` styles take precedence over this textStyle.*
  final TextStyle? textStyle;

  /// Whether the text should be selectable.
  /// If true, renders [SelectableText] instead of [Text].
  final bool selectable;

  /// Custom states for dynamic state styling (e.g., 'loading', 'selected').
  final Set<String>? states;

  /// Inline text color for **runtime-dynamic** values (e.g. a user-picked
  /// brand color).
  ///
  /// Use `className: 'text-*'` for static design tokens. Reach for this prop
  /// only when the color is a runtime value that would otherwise bloat the
  /// parser cache via `text-[#\$hex]` interpolation.
  ///
  /// When non-null, this overrides any `text-*` / `dark:text-*` resolved
  /// from [className]. Does NOT participate in the parser cache key.
  final Color? foregroundColor;

  /// An alternative label for assistive technology, spoken in place of
  /// [data], as [Text.semanticsLabel] does.
  ///
  /// Use it when the visible string reads badly aloud (`3 min` for
  /// `3 minutes`). Forwarded to both [Text] and [SelectableText]; a hidden
  /// `WText` renders nothing and publishes no label.
  final String? semanticsLabel;

  const WText(
    String data, {
    super.key,
    this.className,
    this.style,
    this.textStyle,
    this.selectable = false,
    this.states,
    this.foregroundColor,
    this.semanticsLabel,
  }) : _data = data,
       spans = null;

  /// One paragraph of [spans], each drawn in the style of this text with its
  /// own className merged over it.
  ///
  /// Every parameter means what it means on a plain [WText] and covers the
  /// whole paragraph. A span resolves its className with the same [states] and
  /// the same anchor, and its `text-*` wins over [foregroundColor], which is
  /// the paragraph's base colour. Without a [semanticsLabel] the paragraph
  /// reads as one string.
  ///
  /// A span with a [WSpan.onTap] is a link and a stop of its own for a screen
  /// reader, between the text before and after it. A [semanticsLabel] on the
  /// paragraph replaces the links too, so put a label on the span instead.
  ///
  /// ```dart
  /// WText.rich(
  ///   [
  ///     WSpan('Stir for '),
  ///     WSpan('6 minutes', className: 'font-bold whitespace-nowrap'),
  ///   ],
  ///   className: 'text-lg text-gray-800 dark:text-gray-100',
  /// )
  /// ```
  const WText.rich(
    List<WSpan> this.spans, {
    super.key,
    this.className,
    this.style,
    this.textStyle,
    this.selectable = false,
    this.states,
    this.foregroundColor,
    this.semanticsLabel,
  }) : _data = null;

  @override
  Widget build(BuildContext context) {
    // Only a link needs a State, which owns its recognizer.
    if (spans?.any((WSpan span) => span.onTap != null) ?? false) {
      return _LinkedText(this);
    }

    return _compose(context);
  }

  /// The whole widget; [links] holds the link of each tappable span by its
  /// index in [spans].
  Widget _compose(
    BuildContext context, {
    Map<int, _SpanLink> links = const {},
  }) {
    // The equivalent of WDiv's counting site.
    WindPerfCounters.recordWTextBuild();
    WindPerfCounters.recordWidgetBuild('WText');

    // 1. CALL THE "ORCHESTRATOR": Style Resolution final
    WindStyle styles = className != null
        ? WindParser.parse(
            className!,
            context,
            baseStyle: style,
            states: states,
          )
        : style ?? const WindStyle();

    // 2. INITIALIZE DEBUGGER
    final WindLogger? logger = styles.debug
        ? WindLogger(debug: true, widgetName: runtimeType.toString())
        : null;

    if (styles.debug) {
      logger?.logStep("ClassName", "'$className'");
      logger?.logStep("Data", "'$data'");
      logger?.setFinalStyles(styles);
    }

    // 3. VISIBILITY CHECK
    if (styles.isHidden) {
      logger?.logStep("Visibility", "Hidden (returning SizedBox.shrink)");
      logger?.printFinalCode();
      return const SizedBox.shrink();
    }

    // 4. DELEGATE CORE CONTENT CREATION (SRP)
    // Builds the Text widget with correct typography.
    final Widget coreContent = _buildCoreContent(
      context: context,
      styles: styles,
      logger: logger,
      links: links,
    );

    // 5. DELEGATE COMPOSITION PIPELINE (SRP)
    // Wraps the text in layout widgets (Padding, Container, Expanded, etc.)
    final bool skipFlexWrap =
        WindFlexOverflowScope.maybeOf(context)?.skipExpanded ?? false;

    final Widget finalWidget = _buildCompositionPipeline(
      context: context,
      styles: styles,
      content: coreContent,
      logger: logger,
      skipFlexWrap: skipFlexWrap,
    );

    // 6. FINALIZE
    logger?.printFinalCode();
    return finalWidget;
  }

  /// (HELPER 1) Core Typography Builder
  ///
  /// Constructs the Text or SelectableText widget and applies
  /// all typography-related styles (color, font, align, transform).
  ///
  /// Guarantees two baseline requirements when no Material/Scaffold ancestor
  /// is present so Flutter's debug yellow-underline fallback never appears:
  ///   1. A non-null text color (brightness-aware fallback: [Colors.white] on
  ///      dark platforms, [Colors.black] on light).
  ///   2. A [Directionality] ancestor (defaults to [TextDirection.ltr]).
  Widget _buildCoreContent({
    required BuildContext context,
    required WindStyle styles,
    required WindLogger? logger,
    required Map<int, _SpanLink> links,
  }) {
    // A. Build TextStyle from className tokens.
    // This style contains `null` for properties not set in the className.
    // An em `tracking-*` resolves against the size this text renders at: the
    // `textStyle` prop's size wins over a `text-*` class (it is merged on top
    // below), and with neither the text inherits its size from above.
    final double? textStyleFontSize = textStyle?.fontSize;
    final WindStyle sizedStyles = textStyleFontSize == null
        ? styles
        : styles.copyWith(fontSize: textStyleFontSize);
    final TextStyle windTextStyle = sizedStyles.toTextStyle(
      inheritedFontSize: sizedStyles.needsInheritedFontSize
          ? wInheritedFontSize(context)
          : null,
    );

    // Merge with the explicit `textStyle` prop so callers can supply
    // additional Flutter-native properties (e.g. letterSpacing).
    TextStyle finalTextStyle = windTextStyle.merge(textStyle);

    // `TextStyle.merge` swaps a non-null feature list for the other one, and
    // so does the `Text` against its `DefaultTextStyle`. The numeric tokens
    // compose by tag instead: what the ancestors set stays, the className's
    // groups replace theirs, and a `textStyle` feature wins for its own tag.
    // A `textStyle` with `inherit: false` already replaced the whole style in
    // the merge above, and opts out of the ambient one, so it is left alone.
    if (textStyle?.inherit != false &&
        (sizedStyles.needsInheritedFontFeatures ||
            textStyle?.fontFeatures != null)) {
      finalTextStyle = finalTextStyle.copyWith(
        fontFeatures: sizedStyles.resolveFontFeatures(
          inherited: wInheritedFontFeatures(context),
          explicit: textStyle?.fontFeatures,
        ),
      );
    }

    // Inline foregroundColor wins over any parsed text-* / dark:text-*.
    if (foregroundColor != null) {
      finalTextStyle = finalTextStyle.copyWith(color: foregroundColor);
    }

    // Color resolution when className, foregroundColor, and textStyle leave
    // the color unset, in CSS-cascade order:
    //   1. Inherit an ancestor DefaultTextStyle color when one exists. A parent
    //      `WDiv` with a `text-*` class publishes one (via DefaultTextStyle.merge),
    //      and so does a Material ancestor. Leaving the color null lets Flutter's
    //      Text merge that ancestor color, exactly like text color cascades in CSS.
    //      Without this, a colorless WText inside a styled container (e.g. a
    //      secondary button whose text color lives on the container) was painted
    //      with the platform-brightness fallback instead of the container color,
    //      so it vanished whenever the app theme disagreed with the OS theme.
    //   2. Only when no ancestor supplies a color (bare text with no Material
    //      ancestor, which would otherwise render Flutter's debug yellow
    //      underline) fall back to a brightness-aware neutral so the text stays
    //      legible. Explicitly supplied colors always win.
    if (finalTextStyle.color == null) {
      final Color? ancestorColor = DefaultTextStyle.of(context).style.color;
      WindPerfCounters.recordInheritedRead(WindInheritedRead.defaultTextStyle);
      if (ancestorColor == null) {
        final isDark =
            MediaQuery.maybePlatformBrightnessOf(context) == Brightness.dark;
        WindPerfCounters.recordInheritedRead(
          WindInheritedRead.mediaQueryBrightness,
        );
        finalTextStyle = finalTextStyle.copyWith(
          color: isDark ? Colors.white : Colors.black,
        );
      }
    }

    // Check if 'selectable' class is present in addition to the prop
    final bool isSelectable =
        selectable ||
        (className != null && WindClassFacts.of(className!).mentionsSelectable);

    // B. Apply Text Transformation (uppercase, lowercase), per span in a
    // rich text.
    final TextSpan? paragraph = spans == null
        ? null
        : _buildParagraph(
            context: context,
            styles: styles,
            textStyle: finalTextStyle,
            links: links,
            isSelectable: isSelectable,
          );
    final String transformedData =
        paragraph?.toPlainText(includeSemanticsLabels: false) ??
        _applyTextTransform(context, data, styles.textTransform);

    // C. Determine Text Widget Type
    Widget textWidget;
    if (isSelectable) {
      logger?.setCoreWidget("SelectableText('$transformedData')");
      // SelectableText doesn't support overflow directly in the same way
      textWidget = paragraph == null
          ? SelectableText(
              transformedData,
              style: finalTextStyle,
              textAlign: styles.textAlign,
              maxLines: styles.maxLines,
              semanticsLabel: semanticsLabel,
            )
          : SelectableText.rich(
              paragraph,
              style: finalTextStyle,
              textAlign: styles.textAlign,
              maxLines: styles.maxLines,
              semanticsLabel: semanticsLabel,
            );
    } else {
      logger?.setCoreWidget("Text('$transformedData')");
      textWidget = paragraph == null
          ? Text(
              transformedData,
              style: finalTextStyle,
              textAlign: styles.textAlign,
              overflow: styles.textOverflow,
              maxLines: styles.maxLines,
              softWrap: styles.softWrap,
              semanticsLabel: semanticsLabel,
            )
          : Text.rich(
              paragraph,
              style: finalTextStyle,
              textAlign: styles.textAlign,
              overflow: styles.textOverflow,
              maxLines: styles.maxLines,
              softWrap: styles.softWrap,
              semanticsLabel: semanticsLabel,
            );
    }

    // D. Directionality guarantee: provide a default TextDirection.ltr when
    // no ancestor supplies one, so bare usages outside MaterialApp/WidgetsApp
    // do not throw "No Directionality widget found".
    if (Directionality.maybeOf(context) == null) {
      WindPerfCounters.recordWrapperEmission('Directionality');
      return Directionality(
        textDirection: TextDirection.ltr,
        child: textWidget,
      );
    }

    return textWidget;
  }

  /// The [spans] as one [TextSpan] to draw in [textStyle], the resolved style
  /// of this text, whose class styles are [styles].
  ///
  /// Each child carries only what its own className sets: Flutter merges the
  /// rest from [textStyle], as it does from the ambient style.
  TextSpan _buildParagraph({
    required BuildContext context,
    required WindStyle styles,
    required TextStyle textStyle,
    required Map<int, _SpanLink> links,
    required bool isSelectable,
  }) {
    // Read only by a class that resolves against what the span inherits, so
    // the other spans register no dependency on the ambient style.
    late final TextStyle inherited = _withAmbientStyle(context, textStyle);
    final List<TextSpan> children = [];
    String before = '';

    for (final (int index, WSpan span) in spans!.indexed) {
      final String? spanClassName = span.className;
      final _SpanLink? link = links[index];
      // A selectable text starts over, its selection gone, whenever a span in
      // it changes, so a link in one keeps a single look.
      link?.followsPointer =
          !isSelectable && _namesPointerState(context, spanClassName);
      WindStyle parse(String classes) =>
          _parseSpan(context, classes, link: link);

      final WindStyle spanStyles = spanClassName == null
          ? const WindStyle()
          : parse(spanClassName);
      if (spanStyles.isHidden) continue;

      final String text = _applyTextTransform(
        context,
        span.text,
        spanStyles.textTransform ?? styles.textTransform,
        before: before,
      );
      before += span.text;

      final String drawn =
          _keepsTogether(context, spanClassName, spanStyles, parse)
          ? _joinWords(text)
          : text;
      final TextStyle? spanTextStyle = spanClassName == null
          ? null
          : _spanTextStyle(spanStyles, () => inherited);
      final String? spokenText = drawn == text ? null : text;
      if (link == null && span.semanticsLabel == null) {
        children.add(
          TextSpan(
            text: drawn,
            style: spanTextStyle,
            semanticsLabel: spokenText,
          ),
        );
        continue;
      }

      // The style sits on a span around the words: there Flutter still applies
      // the text spacing of the system, which it skips on a subclass, and a
      // hover that restyles the link leaves the span under the mouse as it is.
      children.add(
        TextSpan(
          style: spanTextStyle,
          children: [
            _LabelledSpan(
              text: drawn,
              semanticsLabel: span.semanticsLabel ?? spokenText,
              recognizer: link?.attach(),
              onEnter: link?.onEnter,
              onExit: link?.onExit,
            ),
          ],
        ),
      );
    }

    return TextSpan(children: children);
  }

  /// Whether [spanClassName], its aliases included, names a state the pointer
  /// on a link switches.
  bool _namesPointerState(BuildContext context, String? spanClassName) {
    if (spanClassName == null) return false;
    final WindClassFacts facts = WindClassFacts.of(
      wExpandThemeAliases(context, spanClassName)!,
    );

    return facts.mentionsHover || facts.mentionsActive;
  }

  /// The style of [classes] on a span. A [link] answers `hover:` and `active:`
  /// itself, so the anchor around the text gives it only the other states.
  WindStyle _parseSpan(
    BuildContext context,
    String classes, {
    required _SpanLink? link,
  }) {
    if (link == null) {
      return WindParser.parse(classes, context, states: states);
    }
    final WindAnchorState? anchor = WindAnchorStateProvider.restingOf(context);

    return WindParser.parseBlind(
      classes,
      context,
      states: {
        ...?states,
        if (anchor?.isFocused ?? false) 'focus',
        if (anchor?.isDisabled ?? false) 'disabled',
        if (link.isHovering) 'hover',
        if (link.isPressed) 'active',
      },
    );
  }

  /// [textStyle] over the ambient [DefaultTextStyle], as the `Text` below
  /// merges them.
  TextStyle _withAmbientStyle(BuildContext context, TextStyle textStyle) {
    if (!textStyle.inherit) return textStyle;
    WindPerfCounters.recordInheritedRead(WindInheritedRead.defaultTextStyle);

    return DefaultTextStyle.of(context).style.merge(textStyle);
  }

  /// The [TextStyle] a span's [styles] set over the paragraph's, which
  /// [inherited] answers.
  TextStyle _spanTextStyle(WindStyle styles, TextStyle Function() inherited) {
    // An em tracking and a pixel leading are stored against a font size: the
    // span's own, else the one it is drawn at.
    final bool needsFontSize =
        styles.needsInheritedFontSize ||
        (styles.heightLine != null && styles.fontSize == null);
    final WindStyle sizedStyles = needsFontSize
        ? styles.copyWith(fontSize: inherited().fontSize ?? kDefaultFontSize)
        : styles;

    return sizedStyles
        .toTextStyle(
          inheritedFontFeatures: styles.needsInheritedFontFeatures
              ? inherited().fontFeatures
              : null,
        )
        .copyWith(backgroundColor: styles.decoration?.color);
  }

  /// Whether a span of [spanClassName] turns wrapping off with
  /// `whitespace-nowrap` or `text-nowrap`.
  ///
  /// `truncate` turns it off as well, for the one line it cuts, and a span
  /// ignores it. The parsed style cannot tell the two apart, so only a span
  /// that names `truncate` is asked again without it, through [parse].
  bool _keepsTogether(
    BuildContext context,
    String? spanClassName,
    WindStyle spanStyles,
    WindStyle Function(String classes) parse,
  ) {
    if (spanStyles.softWrap != false) return false;
    final String expanded = wExpandThemeAliases(context, spanClassName)!;
    final String kept = WindClassFacts.of(expanded).withoutTruncate;
    if (kept == expanded) return true;

    return parse(kept).softWrap == false;
  }

  /// The places inside a text where a line may break without a plain space:
  /// behind a hyphen, a slash, a dash, a pipe, `?`, `!`, `}`, an ellipsis, a tab
  /// and the other spaces, and in front of an em dash. A combining mark stays on
  /// its character, and the ends of the text do not count, since the break there
  /// belongs to the paragraph.
  static final RegExp _breakBetween = RegExp(
    r'(?<=[\-/|?!}\t\u00AD\u2002-\u2006\u2008-\u200A\u2010\u2012-\u2014\u2026\u3000])'
    r'(?=.)(?!\p{M})|(?<=.)(?=\u2014)',
    unicode: true,
  );

  /// [text] without its break opportunities: Flutter has no wrap switch for a
  /// part of a paragraph, so the spaces become no-break spaces, and a word
  /// joiner, which draws nothing, holds the rest together. A letter spacing
  /// counts the joiner as a character, so it adds one more step there.
  static String _joinWords(String text) => text
      .replaceAll(' ', '\u00A0')
      .replaceAll('\u200B', '\u2060')
      .replaceAll(_breakBetween, '\u2060');

  /// (HELPER 2) Composition Pipeline
  ///
  /// Wraps the core Text widget with layout and decoration widgets.
  /// Order: Padding > Container (Bg) > Margin > Alignment > Flex.
  Widget _buildCompositionPipeline({
    required BuildContext context,
    required WindStyle styles,
    required Widget content,
    required WindLogger? logger,
    bool skipFlexWrap = false,
  }) {
    // Step A: Decoration (Background Color / Border)
    // Text can have a background color via `bg-` classes.
    // Decided from the text and the base style where a fixed width and a
    // fraction meet (`w-32 md:w-full`): dropping the box there would remount
    // the text.
    final String? expanded = wExpandThemeAliases(context, className);
    final WindClassFacts? facts = expanded == null
        ? null
        : WindClassFacts.of(expanded);
    final bool holdsFraction =
        style?.widthFactor != null || (facts?.hasWidthFraction ?? false);
    final bool holdsWidth =
        holdsFraction &&
        (style?.width != null || (facts?.hasFixedWidth ?? false));
    // Step B + C: Padding and margin. A percentage padding or limit needs the
    // containing block's size, so only a className naming one builds the
    // spacing under a LayoutBuilder, outside the margin as in WDiv; a limit
    // brings the box above with it.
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
    Widget box(WindStyle at, WindLogger? boxLogger) => _wrapBox(
      content,
      at,
      boxLogger,
      holdsWidth: holdsWidth,
      holdsFraction: holdsFraction,
      holdLimits: percentLimits,
    );
    final Widget? outsideLayout = percentLimits ? null : box(styles, logger);
    Widget widgetToBuild;
    if (percentPadding || percentLimits) {
      widgetToBuild = wPercentLayout(
        styles: styles,
        logger: logger,
        builder: (_, WindStyle resolved, WindLogger? layoutLogger) =>
            _wrapSpacing(
              outsideLayout ?? box(resolved, layoutLogger),
              resolved,
              layoutLogger,
              holdPadding: percentPadding,
            ),
      );
    } else {
      widgetToBuild = _wrapSpacing(outsideLayout!, styles, logger);
    }

    // Step D: Self placement (`self-*`, `justify-self-*`, `place-self-*`)
    widgetToBuild = wPlaceSelf(
      context,
      owner: this,
      styles: styles,
      child: widgetToBuild,
      logger: logger,
    );

    // The paint order inside a `relative` parent, below the flex wrapper, which
    // has to stay the direct child of its flex.
    final WindPlaceBox? place = WindPaintPlace.of(
      context,
      owner: this,
      className: className,
      style: style,
    );
    if (place != null) {
      logger?.wrapWith("WindPaintPlace", "zIndex: ${styles.zIndex}");
      widgetToBuild = place(widgetToBuild, styles: styles);
    }

    // Step E: Flex (Expanded/Flexible), skipped inside a scrollable main axis
    // and where an anchor around this text or its flex already carries it.
    if (!skipFlexWrap &&
        (styles.flex != null || styles.flexFit != null) &&
        !WindFlexTakenScope.covers(context, this)) {
      widgetToBuild = wFlexWrap(styles, widgetToBuild, logger: logger);
    }

    return widgetToBuild;
  }

  /// Wraps [content] in its decoration and size, then in a width fraction.
  /// [holdLimits] keeps the constraint layers for a percentage limit that is
  /// off (see [wPercentLayout]).
  Widget _wrapBox(
    Widget content,
    WindStyle styles,
    WindLogger? logger, {
    required bool holdsWidth,
    required bool holdsFraction,
    required bool holdLimits,
  }) {
    Widget widgetToBuild = content;
    final bool needsContainer =
        holdsWidth ||
        holdLimits ||
        styles.decoration != null ||
        styles.width != null ||
        styles.height != null ||
        styles.constraints != null;

    if (needsContainer) {
      // Combine constraints: the limits cut the size (`w-96 max-w-10`).
      final BoxConstraints? constraints =
          styles.width != null || styles.height != null
          ? (styles.constraints ?? const BoxConstraints()).tighten(
              width: styles.width,
              height: styles.height,
            )
          : styles.constraints ??
                (holdsWidth || holdLimits ? const BoxConstraints() : null);

      logger?.wrapWith("Container", "decoration: ${styles.decoration}");
      WindPerfCounters.recordWrapperEmission('Container');
      widgetToBuild = Container(
        decoration: styles.decoration,
        constraints: constraints,
        child: widgetToBuild,
      );
    }
    widgetToBuild = wrapWithBackdropFilter(
      styles: styles,
      child: widgetToBuild,
    );

    // A fraction of the parent (`w-full`, `w-1/2`), inside the padding and the
    // margin, which take their room from it. Without it a `w-full text-center`
    // had only its own width to centre in (#446).
    //
    // Decided as above, so `md:w-full` keeps the box on both sides of the
    // breakpoint: adding it there would remount a selectable text.
    if (holdsFraction) {
      final double? widthFactor = styles.widthFactor;
      logger?.wrapWith("WindFractionWidthBox", "factor: $widthFactor");
      WindPerfCounters.recordWrapperEmission('WindFractionWidthBox');
      widgetToBuild = WindFractionWidthBox(
        widthFactor: widthFactor,
        limits: styles.constraints ?? const BoxConstraints(),
        child: widgetToBuild,
      );
    }

    return widgetToBuild;
  }

  /// Wraps [box] in the padding of [styles], then its margin. [holdPadding]
  /// emits a zero padding too, for a percentage that resolves to 0 at some
  /// widths (see [wPercentLayout]).
  Widget _wrapSpacing(
    Widget box,
    WindStyle styles,
    WindLogger? logger, {
    bool holdPadding = false,
  }) {
    Widget widgetToBuild = box;
    if (holdPadding ||
        (styles.padding != null && styles.padding != EdgeInsets.zero)) {
      logger?.wrapWith("Padding", "padding: ${styles.padding}");
      WindPerfCounters.recordWrapperEmission('Padding');
      widgetToBuild = Padding(
        padding: styles.padding ?? EdgeInsets.zero,
        child: widgetToBuild,
      );
    }

    if (styles.margin != null && styles.margin != EdgeInsets.zero) {
      logger?.wrapWith("Padding (Margin)", "padding: ${styles.margin}");
      WindPerfCounters.recordWrapperEmission('Padding');
      widgetToBuild = Padding(padding: styles.margin!, child: widgetToBuild);
    }

    return widgetToBuild;
  }

  /// The language codes whose usual alphabet distinguishes a dotted from a
  /// dotless `i`, and whose casing therefore cannot go through Dart's
  /// locale-independent `String.toUpperCase` / `toLowerCase`.
  ///
  /// Matched on `languageCode` alone, so Azerbaijani in Cyrillic script
  /// (`az-Cyrl`, which has no dotless `i`) takes this path too. That is not a
  /// defect and is why the set is not narrowed by `scriptCode`: Cyrillic text
  /// contains no `i` or `ı` for the swaps to find, so the result is identical to
  /// the locale-independent one. Only Latin-script loanwords inside otherwise
  /// Cyrillic copy would differ, and a locale that mixes them is better served
  /// by the Turkish mapping than by neither.
  static const Set<String> _dottedIlanguages = <String>{'tr', 'az'};

  /// Applies text transformations (uppercase, lowercase, capitalize) under the
  /// AMBIENT locale's casing rules.
  ///
  /// `String.toUpperCase()` is locale-independent and maps `i` to `I`. In
  /// Turkish and Azerbaijani the uppercase of `i` is `İ` and the uppercase of
  /// `ı` is `I`, so `uppercase` on a Turkish heading produced `IZLEYICILER` and
  /// `GÜVENLIK`, which are not words. This is user COPY rather than a wire
  /// token, so it is the one casing site in this package that must follow the
  /// locale; every other `toUpperCase` / `toLowerCase` here normalises a class
  /// name or a key and must stay locale-independent.
  ///
  /// [Localizations.maybeLocaleOf] rather than `localeOf`, so a widget pumped
  /// with no `Localizations` ancestor (which every bare widget test does) keeps
  /// today's behaviour instead of throwing.
  ///
  /// [before] is the text in front of [text] in the same paragraph, which
  /// decides whether its first letter opens a word.
  String _applyTextTransform(
    BuildContext context,
    String text,
    WindTextTransform? transform, {
    String before = '',
  }) {
    if (transform == null || transform == WindTextTransform.none) return text;

    final String? language = Localizations.maybeLocaleOf(context)?.languageCode;
    final bool dottedI = _dottedIlanguages.contains(language);

    switch (transform) {
      case WindTextTransform.uppercase:
        return dottedI ? _upperTr(text) : text.toUpperCase();
      case WindTextTransform.lowercase:
        return dottedI ? _lowerTr(text) : text.toLowerCase();
      case WindTextTransform.capitalize:
        return _capitalizeWords(text, dottedI: dottedI, before: before);
      case WindTextTransform.none:
        return text;
    }
  }

  /// A letter that opens a word: any letter not preceded by a character that
  /// keeps the previous word going.
  ///
  /// The class is what browsers do rather than what the spec reads like,
  /// measured in Chromium over 32 strings. A letter, a digit, connector
  /// punctuation and an apostrophe continue a word, so the letter behind one
  /// stays as typed: `3rd party` is `3rd Party`, `wind_ui` is `Wind_ui` and
  /// `l'orange` is `L'orange`. Everything else separates, so the quote in
  /// `"quoted words"` and the hyphen, slash, period and plus in `well-known`,
  /// `read/write`, `u.s.a.` and `a+b=c` all open a new word.
  ///
  /// The `[\p{M}\p{Cf}]*` run is what lets a combining mark or an invisible
  /// format character ATTACH to the word in front of it. A decomposed `naive`
  /// is `n a i U+0308 v e`, so without it the `v` reads as a word initial and
  /// NFD text capitalises mid-word; macOS hands back NFD and Flutter does not
  /// normalise, so it takes no unusual input to hit. The run sits INSIDE the
  /// lookbehind and after a word character on purpose: an invisible character
  /// standing on its own after a space must not swallow the next capital, and
  /// `hello ` + U+200F + `world` is `Hello World` in a browser.
  ///
  /// U+200B is the one format character excluded from the run, because it is
  /// the one browsers break a word on: `co` + U+200B + `operate` renders
  /// `CoOperate`, while `a` + U+200D + `b` renders `Ab` and `co` + U+00AD +
  /// `operate` renders `Cooperate`.
  ///
  /// The match is the letter alone, so whitespace never enters the replacement
  /// and the original spacing survives untouched.
  static final RegExp _wordInitialPattern = RegExp(
    r"(?<![\p{L}\p{N}\p{Pc}'\u2019](?:(?!\u200B)[\p{M}\p{Cf}])*)\p{L}",
    unicode: true,
  );

  /// Uppercases the first letter of every word, leaving the rest as typed.
  ///
  /// This is what CSS `text-transform: capitalize` does, and the word is the
  /// unit rather than the string: `the HTTP client` becomes `The HTTP Client`,
  /// with the acronym the caller typed intact. [_wordInitialPattern] carries
  /// what counts as a word here.
  ///
  /// [dottedI] routes each word initial through the Turkish mapping, so
  /// `izleyici ışıkları` capitalises to `İzleyici Işıkları` rather than
  /// `Izleyici Işıkları`.
  ///
  /// [before] is read and not returned: a word that began in it goes on in
  /// [text], as it does across the inline elements of a browser.
  static String _capitalizeWords(
    String text, {
    required bool dottedI,
    required String before,
  }) {
    return '$before$text'
        .replaceAllMapped(_wordInitialPattern, (Match match) {
          final String letter = match[0]!;
          if (match.start < before.length) return letter;

          return dottedI ? _upperTr(letter) : letter.toUpperCase();
        })
        .substring(before.length);
  }

  /// Uppercases under Turkish rules.
  ///
  /// Measured, because only one of the two mappings is actually missing:
  /// `'izleyici'.toUpperCase()` is `IZLEYICI` (wrong, the fix), while
  /// `'Kullanılan'.toUpperCase()` is already `KULLANILAN` (right, so the `ı`
  /// arm is belt-and-braces for a mixed string rather than a correction).
  /// Every other Turkish letter (`ş`, `ğ`, `ö`, `ü`, `ç`) casts correctly on its
  /// own, and `İ` survives the second pass unchanged.
  static String _upperTr(String text) =>
      text.replaceAll('i', 'İ').replaceAll('ı', 'I').toUpperCase();

  /// Lowercases under Turkish rules.
  ///
  /// `I` is the mapping that is missing: Dart lowers it to `i` where Turkish
  /// needs `ı`. The swap therefore has to run BEFORE `toLowerCase`, or the `I`
  /// is already an `i` by the time it is looked for. `'İZLEYİCİ'.toLowerCase()`
  /// is measured to give a clean `izleyici` with no combining dot, so that arm
  /// is the belt-and-braces one here.
  static String _lowerTr(String text) =>
      text.replaceAll('I', 'ı').replaceAll('İ', 'i').toLowerCase();
}

/// Holds the links of a [text] with a tappable span.
class _LinkedText extends StatefulWidget {
  const _LinkedText(this.text);

  final WText text;

  @override
  State<_LinkedText> createState() => _LinkedTextState();
}

class _LinkedTextState extends State<_LinkedText> {
  /// The link of every span with an `onTap`, the hidden ones included, by its
  /// index in the list.
  Map<int, _SpanLink> _links = {};

  /// The number of spans in the last build, plain ones included.
  int _spanCount = 0;

  @override
  Widget build(BuildContext context) {
    _links = _matched(widget.text.spans!);
    for (final _SpanLink link in _links.values) {
      link._isDrawn = false;
    }
    final Widget built = widget.text._compose(context, links: _links);
    // What is hidden is known only now: it depends on the classes.
    for (final _SpanLink link in _links.values) {
      if (!link._isDrawn) link.release();
    }

    return built;
  }

  /// The links of [spans], each one kept for the span it was for, so a press
  /// that a rebuild interrupts does not end on other words elsewhere in the
  /// text. Links with the same words and label cannot be told apart once they
  /// move.
  Map<int, _SpanLink> _matched(List<WSpan> spans) {
    final Map<int, _SpanLink> free = {..._links};
    final Map<int, _SpanLink> matched = {};
    final List<int> tappable = [
      for (final (int index, WSpan span) in spans.indexed)
        if (span.onTap != null) index,
    ];

    // 1. What reads the same in the same place, before a twin elsewhere can
    // claim it.
    for (final int index in tappable) {
      if (free[index]?.readsAs(spans[index]) ?? false) {
        matched[index] = free.remove(index)!;
      }
    }

    // 2. What reads the same and moved in the list.
    for (final int index in tappable) {
      if (matched.containsKey(index)) continue;
      for (final MapEntry(key: int previous, value: _SpanLink link)
          in free.entries) {
        if (link.readsAs(spans[index])) {
          matched[index] = link;
          free.remove(previous);
          break;
        }
      }
    }

    // 3. By place, for words that changed under the finger (a countdown). With
    // a span more or less, the place says nothing.
    final bool keepsPlaces = spans.length == _spanCount;
    _spanCount = spans.length;
    for (final int index in tappable) {
      final _SpanLink link = matched[index] ??=
          (keepsPlaces ? free.remove(index) : null) ??
          _SpanLink(spans[index], _onPointerChanged);
      link.span = spans[index];
    }

    // 4. The rest lost their span or its `onTap`.
    for (final _SpanLink link in free.values) {
      link.release();
    }

    return matched;
  }

  void _onPointerChanged() => setState(() {});

  @override
  void dispose() {
    for (final _SpanLink link in _links.values) {
      link.release();
    }
    super.dispose();
  }
}

/// A tappable span of a paragraph: its recognizer and the pointer on it.
class _SpanLink {
  _SpanLink(this.span, this._onPointerChanged);

  /// The span of the last build, whose `onTap` a tap calls.
  WSpan span;

  /// Rebuilds the paragraph.
  final VoidCallback _onPointerChanged;

  TapGestureRecognizer? _recognizer;

  /// Whether the build in progress drew the span.
  bool _isDrawn = false;

  bool _isHovering = false;
  bool _isPressed = false;
  bool _followsPointer = false;

  bool get isHovering => _isHovering;
  bool get isPressed => _isPressed;

  /// Whether [other] has the words and the label of this link.
  bool readsAs(WSpan other) =>
      span.text == other.text && span.semanticsLabel == other.semanticsLabel;

  /// Whether the pointer restyles the link. Without it no hover and no press
  /// rebuilds the paragraph.
  set followsPointer(bool value) {
    _followsPointer = value;
    if (!value) _isHovering = _isPressed = false;
  }

  PointerEnterEventListener? get onEnter => _followsPointer ? _enter : null;
  PointerExitEventListener? get onExit => _followsPointer ? _exit : null;

  /// The recognizer of the span, marked as drawn. Its callback stays the same
  /// one, because semantics keeps the callback it saw first.
  TapGestureRecognizer attach() {
    _isDrawn = true;
    final TapGestureRecognizer recognizer = _recognizer ??=
        TapGestureRecognizer(debugOwner: this)..onTap = _tap;

    return recognizer
      ..onTapDown = _followsPointer ? _pressDown : null
      ..onTapUp = _followsPointer ? _pressUp : null
      ..onTapCancel = _followsPointer ? _pressEnd : null;
  }

  /// Disposes the recognizer, which also ends a press in progress.
  void release() {
    // Disposing reports a cancel, and this can run inside a build.
    _recognizer
      ?..onTapCancel = null
      ..dispose();
    _recognizer = null;
    _isHovering = _isPressed = false;
  }

  void _tap() => span.onTap!();

  void _enter(PointerEnterEvent event) => _setHovering(true);
  void _exit(PointerExitEvent event) => _setHovering(false);
  void _pressDown(TapDownDetails details) => _setPressed(true);
  void _pressUp(TapUpDetails details) => _setPressed(false);
  void _pressEnd() => _setPressed(false);

  void _setHovering(bool value) {
    if (_isHovering == value) return;
    _isHovering = value;
    _onPointerChanged();
  }

  void _setPressed(bool value) {
    if (_isPressed == value) return;
    _isPressed = value;
    _onPointerChanged();
  }
}

/// A [TextSpan] whose new [semanticsLabel], [onEnter] and [onExit] reach the
/// paragraph: [TextSpan.compareTo] leaves them out, so the old span stayed
/// when nothing else changed.
class _LabelledSpan extends TextSpan {
  const _LabelledSpan({
    super.text,
    super.semanticsLabel,
    super.recognizer,
    super.onEnter,
    super.onExit,
  });

  @override
  RenderComparison compareTo(InlineSpan other) {
    final RenderComparison comparison = super.compareTo(other);
    if (other is! _LabelledSpan) return comparison;

    // `metadata` would do for the label of a link, but a paragraph without one
    // refreshes the label it holds from `paint` on.
    final RenderComparison least = other.semanticsLabel != semanticsLabel
        ? RenderComparison.paint
        : other.onEnter != onEnter || other.onExit != onExit
        ? RenderComparison.metadata
        : RenderComparison.identical;

    return comparison.index < least.index ? least : comparison;
  }
}

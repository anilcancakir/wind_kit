import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals, setEquals;
import 'package:material_ui/material_ui.dart';

enum WindDisplayType { block, flex, grid, wrap }

enum WindTextTransform { none, uppercase, lowercase, capitalize }

/// Overflow behavior types
enum WindOverflow { visible, hidden, scroll, auto }

/// Animation types for animate-* classes
enum WindAnimationType { spin, ping, pulse, bounce, none }

/// Position types for positioned elements e.g., relative, absolute
enum WindPositionType { relative, absolute }

/// The unit [WindStyle.letterSpacing] is written in.
///
/// [em] is a multiple of the font size of the text it applies to (named
/// `tracking-*` and `tracking-[0.1em]`), [px] is logical pixels
/// (`tracking-[1px]` and a bare `tracking-[1]`).
enum WindLetterSpacingUnit { px, em }

/// Where a box sits on one axis of the slot its parent gives it, from
/// `self-*`, `justify-self-*` and `place-self-*`.
enum WindSelfPlacement {
  start(-1),
  center(0),
  end(1),

  /// Fills a bounded axis.
  stretch(0),

  /// Leaves the axis to the parent. Kept rather than dropped, so a later
  /// `justify-self-auto` resets the horizontal axis a `place-self-*` set
  /// instead of letting it fall back to the `self-*` value.
  auto(0);

  const WindSelfPlacement(this.offset);

  /// The `AlignmentDirectional` component this value places at; moot for
  /// [stretch] and [auto], which never align.
  final double offset;
}

/// Where the second child of a `flex-stack-tight` row stands once it has moved
/// under the first.
enum WindTightStack {
  /// At the far end of the row: `flex-stack-tight`.
  end,

  /// At the start of the row: `flex-stack-tight-start`.
  start,
}

/// **The Immutable Style Object**
///
/// `WindStyle` represents a resolved set of style properties derived from
/// utility classes. It is the "Output" of the `WindParser`.
///
/// It aggregates properties from all specialized parsers (Typography, Spacing,
/// Layout, etc.) into a single, flattening data structure that can be easily
/// consumed by widgets like `WDiv` or `WText`.
///
/// ### Characteristics:
/// - **Immutable:** Once created, it cannot be changed (use `copyWith`).
/// - **Comprehensive:** Covers all supported CSS-like properties.
/// - **Null-safe:** Properties are null if not specified by a utility class.
@immutable
class WindStyle {
  /// `hidden` property e.g., hidden
  final bool isHidden;

  /// `display` property e.g., block, flex, grid
  final WindDisplayType? displayType;

  /// `width` property e.g., w-100, w-lg, w-[200px]
  final double? width;

  /// `height` property e.g., h-100, h-lg, h-[200px]
  final double? height;

  /// `widthFactor` property e.g., w-1/2
  final double? widthFactor;

  /// `heightFactor` property e.g., h-1/2
  final double? heightFactor;

  /// `decoration` property e.g., bg-red-500, bg-url(...)
  final BoxDecoration? decoration;

  /// `constraints` property e.g., min-w-100, max-h-200
  final BoxConstraints? constraints;

  /// `min-w-[N%]` as a fraction of the containing block's width. A limit set
  /// by a percentage is unset in [constraints] (0 or infinity); resolve both
  /// with [resolvePercentLimits].
  final double? minWidthFraction;

  /// `max-w-[N%]`, as [minWidthFraction].
  final double? maxWidthFraction;

  /// `min-h-[N%]` as a fraction of the containing block's height.
  final double? minHeightFraction;

  /// `max-h-[N%]`, as [minHeightFraction].
  final double? maxHeightFraction;

  /// `padding` property e.g., p-4, px-2, py-3
  final EdgeInsets? padding;

  /// The percentage part of the padding, as fractions of the containing
  /// block's WIDTH on every side (0.1 for `p-[10%]`), as CSS resolves both
  /// axes. A side set by a percentage is 0 in [padding] and a side set by a
  /// length is 0 here, so the resolved padding is their sum. Null when no
  /// side is a percentage, which keeps the `LayoutBuilder` off the common
  /// path; resolve it with [resolvePercentPadding].
  final EdgeInsets? paddingFraction;

  /// `margin` property e.g., m-4, mx-2, my-3
  final EdgeInsets? margin;

  /// Whether horizontal margin is auto (mx-auto) for centering
  final bool marginXAuto;

  /// Whether the top margin is auto (mt-auto): in a flex column the free
  /// height goes above the element.
  final bool marginTopAuto;

  /// Flex direction for flex display type e.g., flex-row, flex-col
  final Axis? flexDirection;

  /// Justify content for flex display type e.g., justify-center, justify-between
  final MainAxisAlignment? mainAxisAlignment;

  /// Align items for flex display type e.g., items-center, items-start
  final CrossAxisAlignment? crossAxisAlignment;

  /// Wrap alignment for flex display type e.g., align-content-start, align-content-center
  final WrapAlignment? runAlignment;

  /// Gap between items in flex or grid display type e.g., gap-4, gap-x-2, gap-y-3
  final double? gapX;

  /// Gap between rows in flex or grid display type e.g., gap-4, gap-x-2, gap-y-3
  final double? gapY;

  /// Main axis size for flex display type e.g., axis-min, axis-max
  final MainAxisSize? mainAxisSize;

  /// Flex properties for flex display type e.g., flex-1, flex-grow
  final int? flex;

  /// Flex fit for flex display type e.g., flex-auto, flex-none
  final FlexFit? flexFit;

  /// The weight of a loose flex share, from `flex-loose-5`; read only while
  /// [flex] is null and [flexFit] is set, where null counts as 1.
  final int? flexLooseWeight;

  /// Fractional flex-basis along the parent's MAIN axis e.g., `basis-1/2`,
  /// `basis-full`. Resolved by the parent flex (`WDiv`) into a width factor
  /// (row) or height factor (column). This approximates CSS `flex-basis`: it
  /// sets the initial main-axis size and ignores grow/shrink interplay.
  final double? basisFactor;

  /// Fixed flex-basis along the parent's MAIN axis e.g., `basis-[120px]`.
  /// Resolved by the parent flex (`WDiv`) into a fixed width (row) or height
  /// (column). Like [basisFactor], this approximates CSS `flex-basis` and
  /// ignores grow/shrink interplay.
  final double? basisSize;

  /// Where the box sits on its parent's cross axis, from `self-*`,
  /// `align-self-*` and `place-self-*`: vertical in a row and a grid cell,
  /// horizontal in a column. Outside a flex parent or a grid it is the
  /// vertical axis, and the horizontal one too unless [justifySelf] is set.
  final WindSelfPlacement? alignSelf;

  /// Where the box sits horizontally, from `justify-self-*` and
  /// `place-self-*`. Read in a grid cell and outside a flex parent; a flex
  /// parent ignores it, as CSS does.
  final WindSelfPlacement? justifySelf;

  /// Where the content of the box sits inside it, from `place-items-*`: the
  /// `Stack.alignment` of a `relative` box, the `Container.alignment` of any
  /// other.
  final AlignmentGeometry? contentAlignment;

  /// Text baseline for baseline alignment (required when using items-baseline)
  final TextBaseline? textBaseline;

  /// Number of grid columns for grid display type e.g., grid-cols-3
  final int? gridCols;

  /// Sentinel for `col-span-full`. Far above any real column count, so the
  /// grid's `1..cols` clamp turns it into a span of every column.
  static const int gridColSpanFull = 1 << 30;

  /// Columns a grid child spans e.g., col-span-2; [gridColSpanFull] for
  /// `col-span-full`. Stored unclamped: the grid owns the `1..cols` clamp.
  final int? gridColSpan;

  /// Child order for flex reordering e.g., order-1, order-first, order-[5].
  /// Children without an `order-*` class default to `0` during stable sort.
  final int? order;

  /// Whether the flex main axis should be mirrored (flex-row-reverse /
  /// flex-col-reverse). Applied by the parent at layout time.
  final bool flexReverse;

  /// The `flex-stack-tight` class of a two-child row, or null without one.
  final WindTightStack? tightStack;

  /// Text color e.g., text-red-500
  final Color? color;

  /// Text size e.g., text-sm, text-lg, text-[20px]
  final double? fontSize;

  /// Font weight e.g., font-bold, font-light
  final FontWeight? fontWeight;

  /// Font style e.g., italic, not-italic
  final FontStyle? fontStyle;

  /// Text letter spacing e.g., tracking-wide, tracking-[1px], read in
  /// [letterSpacingUnit]. [toTextStyle] turns it into logical pixels.
  final double? letterSpacing;

  /// The unit [letterSpacing] is written in. Named `tracking-*` and
  /// `tracking-[Nem]` are [WindLetterSpacingUnit.em]; `tracking-[Npx]` and a
  /// bare number are [WindLetterSpacingUnit.px], the default.
  final WindLetterSpacingUnit letterSpacingUnit;

  /// Text line height e.g., leading-[15px]
  final double? heightLine;

  /// Text line height factor e.g., leading-1.5
  final double? heightLineFactor;

  /// Text decoration e.g., underline, line-through
  final TextDecoration? textDecoration;

  /// Text decoration color e.g., decoration-red-500
  final Color? textDecorationColor;

  /// Text decoration style e.g., decoration-dashed, decoration-dotted
  final TextDecorationStyle? textDecorationStyle;

  /// Text decoration thickness e.g., decoration-2, decoration-4
  final double? textDecorationThickness;

  /// Text align e.g., text-left, text-center, text-right
  final TextAlign? textAlign;

  /// Text overflow e.g., truncate, overflow-ellipsis
  final TextOverflow? textOverflow;

  /// Max lines e.g., line-clamp-3
  final int? maxLines;

  /// White space e.g., whitespace-normal, whitespace-nowrap
  final bool? softWrap;

  /// Text transform e.g., uppercase, lowercase, capitalize
  final WindTextTransform? textTransform;

  /// Font family e.g., font-sans, font-serif
  final String? fontFamily;

  /// OpenType features this style sets e.g., tabular-nums, slashed-zero.
  ///
  /// Not the whole list a text draws with: [resolveFontFeatures] composes it
  /// with the features the text inherits, so a nested style adds to them.
  /// Unmodifiable once it went through [copyWith], as the parser's cached
  /// styles do.
  final List<FontFeature>? fontFeatures;

  /// The OpenType tags [resolveFontFeatures] drops from the inherited features
  /// before it adds [fontFeatures]: every tag of each numeric group a token
  /// set (`tabular-nums` clears `tnum` and `pnum`), or all numeric tags for
  /// `normal-nums`. Kept apart from [fontFeatures] because the inherited ones
  /// are only known where the text is built.
  final Set<String>? replacedFontFeatureTags;

  /// Box shadow e.g., shadow-sm, shadow-xl
  final List<BoxShadow>? boxShadow;

  /// Shadow color e.g., shadow-red-500
  final Color? shadowColor;

  /// Enable debug mode to log style details
  final bool debug;

  /// Widget opacity e.g., opacity-50, opacity-[0.5]
  final double? opacity;

  /// Factor the box is painted at around its centre, 1.0 being its own size,
  /// e.g., scale-95, scale-[0.97]. Paint only: the layout size is unchanged.
  final double? scale;

  /// How much colour the element is drawn without, from 0 (its own colours) to
  /// 1 (grey), e.g., grayscale, grayscale-0, grayscale-[0.5]. It is 0, not
  /// null, while the prefix of a grayscale class is off.
  final double? grayscale;

  /// The Gaussian standard deviation the backdrop is blurred with, e.g.,
  /// `backdrop-blur-md`. It is 0, not null, while the prefix of a backdrop
  /// class is off.
  final double? backdropBlur;

  /// The CSS `saturate()` factor of the backdrop, 1 being its own colours,
  /// e.g., `backdrop-saturate-150`.
  final double? backdropSaturate;

  /// Z-index for Stack ordering e.g., z-10, z-[100]
  final int? zIndex;

  /// Overflow behavior e.g., overflow-hidden
  final WindOverflow? overflow;

  /// Horizontal overflow behavior e.g., overflow-x-hidden
  final WindOverflow? overflowX;

  /// Vertical overflow behavior e.g., overflow-y-hidden
  final WindOverflow? overflowY;

  /// Clip behavior for overflow-hidden
  final Clip? clipBehavior;

  /// Aspect ratio e.g., aspect-square, aspect-video, aspect-[4/3]
  final double? aspectRatio;

  /// Transition duration e.g., duration-300, duration-[500ms]
  final Duration? transitionDuration;

  /// Transition curve e.g., ease-in, ease-out, ease-in-out
  final Curve? transitionCurve;

  /// Ring shadow e.g., ring, ring-2
  final List<BoxShadow>? ringShadow;

  /// Ring color e.g., ring-blue-500
  final Color? ringColor;

  /// Ring width e.g., ring-2, ring-4
  final double? ringWidth;

  /// Ring offset e.g., ring-offset-2
  final double? ringOffset;

  /// Ring inset e.g., ring-inset
  final bool? ringInset;

  // ============== SVG PROPERTIES ==============

  /// SVG fill color e.g., fill-red-500, fill-current
  final Color? fillColor;

  /// SVG stroke color e.g., stroke-blue-500, stroke-current
  final Color? strokeColor;

  /// When true, no [ColorFilter] is applied to the SVG; the widget renders
  /// with its own embedded colors unchanged. Use `preserve-colors` in className.
  /// Ideal for QR codes, logos, and multi-colour illustrations.
  final bool preserveColors;

  // ============== ANIMATION PROPERTIES ==============

  /// Animation type e.g., animate-spin, animate-pulse, animate-bounce
  final WindAnimationType? animationType;

  // ============== INTERACTION PROPERTIES ==============

  /// Mouse cursor for hover regions e.g., cursor-pointer, cursor-not-allowed.
  /// Applied by [WDiv] through a `MouseRegion` on web/desktop targets.
  final MouseCursor? mouseCursor;

  // ============== POSITIONING PROPERTIES ==============

  /// Position type e.g., relative, absolute
  final WindPositionType? positionType;

  /// Top offset for positioned elements e.g., top-4, top-[10px]
  final double? positionTop;

  /// Right offset for positioned elements e.g., right-4, right-[10px]
  final double? positionRight;

  /// Bottom offset for positioned elements e.g., bottom-4, bottom-[10px]
  final double? positionBottom;

  /// Left offset for positioned elements e.g., left-4, left-[10px]
  final double? positionLeft;

  /// Top offset as a fraction of the `relative` box's height, e.g.
  /// `top-[25%]` is 0.25. A side carries either this or [positionTop].
  final double? positionTopFraction;

  /// Right offset as a fraction of the `relative` box's width.
  final double? positionRightFraction;

  /// Bottom offset as a fraction of the `relative` box's height.
  final double? positionBottomFraction;

  /// Left offset as a fraction of the `relative` box's width.
  final double? positionLeftFraction;

  /// How far an `absolute` box is moved right, as a fraction of its own width:
  /// `-translate-x-1/2` is -0.5.
  final double? translateXFraction;

  /// How far an `absolute` box is moved down, as a fraction of its own height.
  final double? translateYFraction;

  /// `keep-inside`: an `absolute` box never leaves its `relative` parent.
  final bool keepInside;

  const WindStyle({
    this.isHidden = false,
    this.displayType = WindDisplayType.block,
    this.decoration,
    this.width,
    this.height,
    this.widthFactor,
    this.heightFactor,
    this.constraints,
    this.minWidthFraction,
    this.maxWidthFraction,
    this.minHeightFraction,
    this.maxHeightFraction,
    this.padding,
    this.paddingFraction,
    this.margin,
    this.marginXAuto = false,
    this.marginTopAuto = false,
    this.flexDirection,
    this.mainAxisAlignment,
    this.crossAxisAlignment,
    this.runAlignment,
    this.gapX,
    this.gapY,
    this.mainAxisSize,
    this.flex,
    this.flexFit,
    this.flexLooseWeight,
    this.basisFactor,
    this.basisSize,
    this.alignSelf,
    this.justifySelf,
    this.contentAlignment,
    this.textBaseline,
    this.gridCols,
    this.gridColSpan,
    this.order,
    this.flexReverse = false,
    this.tightStack,
    this.color,
    this.fontSize,
    this.fontWeight,
    this.fontStyle,
    this.letterSpacing,
    this.letterSpacingUnit = WindLetterSpacingUnit.px,
    this.heightLine,
    this.heightLineFactor,
    this.textDecoration,
    this.textDecorationColor,
    this.textDecorationStyle,
    this.textDecorationThickness,
    this.textAlign,
    this.textOverflow,
    this.maxLines,
    this.softWrap,
    this.textTransform,
    this.fontFamily,
    this.fontFeatures,
    this.replacedFontFeatureTags,
    this.boxShadow,
    this.shadowColor,
    this.debug = false,
    this.opacity,
    this.scale,
    this.grayscale,
    this.backdropBlur,
    this.backdropSaturate,
    this.zIndex,
    this.overflow,
    this.overflowX,
    this.overflowY,
    this.clipBehavior,
    this.aspectRatio,
    this.transitionDuration,
    this.transitionCurve,
    this.ringShadow,
    this.ringColor,
    this.ringWidth,
    this.ringOffset,
    this.ringInset,
    this.fillColor,
    this.strokeColor,
    this.animationType,
    this.preserveColors = false,
    this.mouseCursor,
    this.positionType,
    this.positionTop,
    this.positionRight,
    this.positionBottom,
    this.positionLeft,
    this.positionTopFraction,
    this.positionRightFraction,
    this.positionBottomFraction,
    this.positionLeftFraction,
    this.translateXFraction,
    this.translateYFraction,
    this.keepInside = false,
  });

  /// Copies this style; a null argument keeps the current value.
  ///
  /// [padding] and [paddingFraction] are one value split in two, so passing
  /// either replaces both: `p-4` over a `p-[10%]` base drops the percentage.
  /// Each side's length and fraction pair the same way, and so do [width] with
  /// [widthFactor] and [height] with [heightFactor]. [constraints] and the
  /// limit fractions are one value too: passing any replaces all five.
  WindStyle copyWith({
    bool? isHidden,
    WindDisplayType? displayType,
    BoxDecoration? decoration,
    double? width,
    double? height,
    double? widthFactor,
    double? heightFactor,
    BoxConstraints? constraints,
    double? minWidthFraction,
    double? maxWidthFraction,
    double? minHeightFraction,
    double? maxHeightFraction,
    EdgeInsets? padding,
    EdgeInsets? paddingFraction,
    EdgeInsets? margin,
    bool? marginXAuto,
    bool? marginTopAuto,
    Axis? flexDirection,
    MainAxisAlignment? mainAxisAlignment,
    CrossAxisAlignment? crossAxisAlignment,
    WrapAlignment? runAlignment,
    double? gapX,
    double? gapY,
    MainAxisSize? mainAxisSize,
    int? flex,
    FlexFit? flexFit,
    int? flexLooseWeight,
    double? basisFactor,
    double? basisSize,
    WindSelfPlacement? alignSelf,
    WindSelfPlacement? justifySelf,
    AlignmentGeometry? contentAlignment,
    TextBaseline? textBaseline,
    int? gridCols,
    int? gridColSpan,
    int? order,
    bool? flexReverse,
    WindTightStack? tightStack,
    Color? color,
    double? fontSize,
    FontWeight? fontWeight,
    FontStyle? fontStyle,
    double? letterSpacing,
    WindLetterSpacingUnit? letterSpacingUnit,
    double? heightLine,
    double? heightLineFactor,
    TextDecoration? textDecoration,
    Color? textDecorationColor,
    TextDecorationStyle? textDecorationStyle,
    double? textDecorationThickness,
    TextAlign? textAlign,
    TextOverflow? textOverflow,
    int? maxLines,
    bool? softWrap,
    WindTextTransform? textTransform,
    String? fontFamily,
    List<FontFeature>? fontFeatures,
    Set<String>? replacedFontFeatureTags,
    List<BoxShadow>? boxShadow,
    Color? shadowColor,
    bool? debug,
    double? opacity,
    double? scale,
    double? grayscale,
    double? backdropBlur,
    double? backdropSaturate,
    int? zIndex,
    WindOverflow? overflow,
    WindOverflow? overflowX,
    WindOverflow? overflowY,
    Clip? clipBehavior,
    double? aspectRatio,
    Duration? transitionDuration,
    Curve? transitionCurve,
    List<BoxShadow>? ringShadow,
    Color? ringColor,
    double? ringWidth,
    double? ringOffset,
    bool? ringInset,
    Color? fillColor,
    Color? strokeColor,
    WindAnimationType? animationType,
    bool? preserveColors,
    MouseCursor? mouseCursor,
    WindPositionType? positionType,
    double? positionTop,
    double? positionRight,
    double? positionBottom,
    double? positionLeft,
    double? positionTopFraction,
    double? positionRightFraction,
    double? positionBottomFraction,
    double? positionLeftFraction,
    double? translateXFraction,
    double? translateYFraction,
    bool? keepInside,
  }) {
    final bool replacesWidth = width != null || widthFactor != null;
    final bool replacesHeight = height != null || heightFactor != null;
    final bool replacesLimits =
        constraints != null ||
        minWidthFraction != null ||
        maxWidthFraction != null ||
        minHeightFraction != null ||
        maxHeightFraction != null;
    final bool replacesPadding = padding != null || paddingFraction != null;
    final bool replacesTop = positionTop != null || positionTopFraction != null;
    final bool replacesRight =
        positionRight != null || positionRightFraction != null;
    final bool replacesBottom =
        positionBottom != null || positionBottomFraction != null;
    final bool replacesLeft =
        positionLeft != null || positionLeftFraction != null;

    // Preserve null when neither side carries a decoration. Fabricating an
    // empty BoxDecoration here would flip the `decoration != null` gate that
    // widgets use to decide whether to wrap a Container, so a padding-only or
    // text-only style would needlessly wrap one. Only build a merged
    // decoration when the incoming copyWith actually supplies one.
    final BoxDecoration? updatedDecoration = decoration == null
        ? this.decoration
        : (this.decoration ?? const BoxDecoration()).copyWith(
            color: decoration.color,
            image: decoration.image,
            border: decoration.border,
            borderRadius: decoration.borderRadius,
            boxShadow: decoration.boxShadow,
            gradient: decoration.gradient,
            backgroundBlendMode: decoration.backgroundBlendMode,
            shape: decoration.shape,
          );

    return WindStyle(
      isHidden: isHidden ?? this.isHidden,
      displayType: displayType ?? this.displayType,
      decoration: updatedDecoration,
      width: replacesWidth ? width : this.width,
      height: replacesHeight ? height : this.height,
      widthFactor: replacesWidth ? widthFactor : this.widthFactor,
      heightFactor: replacesHeight ? heightFactor : this.heightFactor,
      constraints: replacesLimits ? constraints : this.constraints,
      minWidthFraction: replacesLimits
          ? minWidthFraction
          : this.minWidthFraction,
      maxWidthFraction: replacesLimits
          ? maxWidthFraction
          : this.maxWidthFraction,
      minHeightFraction: replacesLimits
          ? minHeightFraction
          : this.minHeightFraction,
      maxHeightFraction: replacesLimits
          ? maxHeightFraction
          : this.maxHeightFraction,
      padding: replacesPadding ? padding : this.padding,
      paddingFraction: replacesPadding ? paddingFraction : this.paddingFraction,
      margin: margin ?? this.margin,
      marginXAuto: marginXAuto ?? this.marginXAuto,
      marginTopAuto: marginTopAuto ?? this.marginTopAuto,
      flexDirection: flexDirection ?? this.flexDirection,
      mainAxisAlignment: mainAxisAlignment ?? this.mainAxisAlignment,
      crossAxisAlignment: crossAxisAlignment ?? this.crossAxisAlignment,
      runAlignment: runAlignment ?? this.runAlignment,
      gapX: gapX ?? this.gapX,
      gapY: gapY ?? this.gapY,
      mainAxisSize: mainAxisSize ?? this.mainAxisSize,
      flex: flex ?? this.flex,
      flexFit: flexFit ?? this.flexFit,
      flexLooseWeight: flexLooseWeight ?? this.flexLooseWeight,
      basisFactor: basisFactor ?? this.basisFactor,
      basisSize: basisSize ?? this.basisSize,
      alignSelf: alignSelf ?? this.alignSelf,
      justifySelf: justifySelf ?? this.justifySelf,
      contentAlignment: contentAlignment ?? this.contentAlignment,
      textBaseline: textBaseline ?? this.textBaseline,
      gridCols: gridCols ?? this.gridCols,
      gridColSpan: gridColSpan ?? this.gridColSpan,
      order: order ?? this.order,
      flexReverse: flexReverse ?? this.flexReverse,
      tightStack: tightStack ?? this.tightStack,
      color: color ?? this.color,
      fontSize: fontSize ?? this.fontSize,
      fontWeight: fontWeight ?? this.fontWeight,
      fontStyle: fontStyle ?? this.fontStyle,
      letterSpacing: letterSpacing ?? this.letterSpacing,
      letterSpacingUnit: letterSpacingUnit ?? this.letterSpacingUnit,
      heightLine: heightLine ?? this.heightLine,
      heightLineFactor: heightLineFactor ?? this.heightLineFactor,
      textDecoration: textDecoration ?? this.textDecoration,
      textDecorationColor: textDecorationColor ?? this.textDecorationColor,
      textDecorationStyle: textDecorationStyle ?? this.textDecorationStyle,
      textDecorationThickness:
          textDecorationThickness ?? this.textDecorationThickness,
      textAlign: textAlign ?? this.textAlign,
      textOverflow: textOverflow ?? this.textOverflow,
      maxLines: maxLines ?? this.maxLines,
      softWrap: softWrap ?? this.softWrap,
      textTransform: textTransform ?? this.textTransform,
      fontFamily: fontFamily ?? this.fontFamily,
      fontFeatures: fontFeatures == null
          ? this.fontFeatures
          : List.unmodifiable(fontFeatures),
      replacedFontFeatureTags: replacedFontFeatureTags == null
          ? this.replacedFontFeatureTags
          : Set.unmodifiable(replacedFontFeatureTags),
      boxShadow: boxShadow ?? this.boxShadow,
      shadowColor: shadowColor ?? this.shadowColor,
      debug: debug ?? this.debug,
      opacity: opacity ?? this.opacity,
      scale: scale ?? this.scale,
      grayscale: grayscale ?? this.grayscale,
      backdropBlur: backdropBlur ?? this.backdropBlur,
      backdropSaturate: backdropSaturate ?? this.backdropSaturate,
      zIndex: zIndex ?? this.zIndex,
      overflow: overflow ?? this.overflow,
      overflowX: overflowX ?? this.overflowX,
      overflowY: overflowY ?? this.overflowY,
      clipBehavior: clipBehavior ?? this.clipBehavior,
      aspectRatio: aspectRatio ?? this.aspectRatio,
      transitionDuration: transitionDuration ?? this.transitionDuration,
      transitionCurve: transitionCurve ?? this.transitionCurve,
      ringShadow: ringShadow ?? this.ringShadow,
      ringColor: ringColor ?? this.ringColor,
      ringWidth: ringWidth ?? this.ringWidth,
      ringOffset: ringOffset ?? this.ringOffset,
      ringInset: ringInset ?? this.ringInset,
      fillColor: fillColor ?? this.fillColor,
      strokeColor: strokeColor ?? this.strokeColor,
      animationType: animationType ?? this.animationType,
      preserveColors: preserveColors ?? this.preserveColors,
      mouseCursor: mouseCursor ?? this.mouseCursor,
      positionType: positionType ?? this.positionType,
      positionTop: replacesTop ? positionTop : this.positionTop,
      positionRight: replacesRight ? positionRight : this.positionRight,
      positionBottom: replacesBottom ? positionBottom : this.positionBottom,
      positionLeft: replacesLeft ? positionLeft : this.positionLeft,
      positionTopFraction: replacesTop
          ? positionTopFraction
          : this.positionTopFraction,
      positionRightFraction: replacesRight
          ? positionRightFraction
          : this.positionRightFraction,
      positionBottomFraction: replacesBottom
          ? positionBottomFraction
          : this.positionBottomFraction,
      positionLeftFraction: replacesLeft
          ? positionLeftFraction
          : this.positionLeftFraction,
      translateXFraction: translateXFraction ?? this.translateXFraction,
      translateYFraction: translateYFraction ?? this.translateYFraction,
      keepInside: keepInside ?? this.keepInside,
    );
  }

  /// Whether any offset is a percentage, which only the size of the
  /// `relative` box can resolve.
  bool get hasPositionFraction =>
      positionTopFraction != null ||
      positionRightFraction != null ||
      positionBottomFraction != null ||
      positionLeftFraction != null;

  /// This style with [paddingFraction] resolved against [width], the
  /// containing block's width in logical pixels, and folded into [padding].
  WindStyle resolvePercentPadding(double width) {
    final EdgeInsets fraction = paddingFraction ?? EdgeInsets.zero;
    return copyWith(padding: (padding ?? EdgeInsets.zero) + fraction * width);
  }

  /// Whether any `min-*` or `max-*` is a percentage.
  bool get hasPercentLimit =>
      minWidthFraction != null ||
      maxWidthFraction != null ||
      minHeightFraction != null ||
      maxHeightFraction != null;

  /// This style with the limit fractions resolved against the containing
  /// block's [width] and [height] and folded into [constraints]. An unbounded
  /// [height] leaves its limits out, and a minimum above its maximum wins.
  WindStyle resolvePercentLimits(double width, double height) {
    final BoxConstraints limits = constraints ?? const BoxConstraints();
    double share(double? fraction, double of, double otherwise) =>
        fraction != null && of.isFinite ? fraction * of : otherwise;

    final double minWidth = share(minWidthFraction, width, limits.minWidth);
    final double minHeight = share(minHeightFraction, height, limits.minHeight);

    return copyWith(
      constraints: BoxConstraints(
        minWidth: minWidth,
        maxWidth: math.max(
          minWidth,
          share(maxWidthFraction, width, limits.maxWidth),
        ),
        minHeight: minHeight,
        maxHeight: math.max(
          minHeight,
          share(maxHeightFraction, height, limits.maxHeight),
        ),
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is WindStyle &&
          runtimeType == other.runtimeType &&
          isHidden == other.isHidden &&
          displayType == other.displayType &&
          decoration == other.decoration &&
          width == other.width &&
          height == other.height &&
          widthFactor == other.widthFactor &&
          heightFactor == other.heightFactor &&
          constraints == other.constraints &&
          minWidthFraction == other.minWidthFraction &&
          maxWidthFraction == other.maxWidthFraction &&
          minHeightFraction == other.minHeightFraction &&
          maxHeightFraction == other.maxHeightFraction &&
          padding == other.padding &&
          paddingFraction == other.paddingFraction &&
          margin == other.margin &&
          marginXAuto == other.marginXAuto &&
          marginTopAuto == other.marginTopAuto &&
          flexDirection == other.flexDirection &&
          mainAxisAlignment == other.mainAxisAlignment &&
          crossAxisAlignment == other.crossAxisAlignment &&
          runAlignment == other.runAlignment &&
          gapX == other.gapX &&
          gapY == other.gapY &&
          mainAxisSize == other.mainAxisSize &&
          flex == other.flex &&
          flexFit == other.flexFit &&
          flexLooseWeight == other.flexLooseWeight &&
          basisFactor == other.basisFactor &&
          basisSize == other.basisSize &&
          alignSelf == other.alignSelf &&
          justifySelf == other.justifySelf &&
          contentAlignment == other.contentAlignment &&
          textBaseline == other.textBaseline &&
          gridCols == other.gridCols &&
          gridColSpan == other.gridColSpan &&
          order == other.order &&
          flexReverse == other.flexReverse &&
          tightStack == other.tightStack &&
          color == other.color &&
          fontSize == other.fontSize &&
          fontWeight == other.fontWeight &&
          fontStyle == other.fontStyle &&
          letterSpacing == other.letterSpacing &&
          letterSpacingUnit == other.letterSpacingUnit &&
          heightLine == other.heightLine &&
          heightLineFactor == other.heightLineFactor &&
          textDecoration == other.textDecoration &&
          textDecorationColor == other.textDecorationColor &&
          textDecorationStyle == other.textDecorationStyle &&
          textDecorationThickness == other.textDecorationThickness &&
          textAlign == other.textAlign &&
          textOverflow == other.textOverflow &&
          maxLines == other.maxLines &&
          softWrap == other.softWrap &&
          textTransform == other.textTransform &&
          fontFamily == other.fontFamily &&
          listEquals(fontFeatures, other.fontFeatures) &&
          setEquals(replacedFontFeatureTags, other.replacedFontFeatureTags) &&
          boxShadow == other.boxShadow &&
          shadowColor == other.shadowColor &&
          debug == other.debug &&
          opacity == other.opacity &&
          scale == other.scale &&
          grayscale == other.grayscale &&
          backdropBlur == other.backdropBlur &&
          backdropSaturate == other.backdropSaturate &&
          zIndex == other.zIndex &&
          overflow == other.overflow &&
          overflowX == other.overflowX &&
          overflowY == other.overflowY &&
          clipBehavior == other.clipBehavior &&
          aspectRatio == other.aspectRatio &&
          transitionDuration == other.transitionDuration &&
          transitionCurve == other.transitionCurve &&
          ringShadow == other.ringShadow &&
          ringColor == other.ringColor &&
          ringWidth == other.ringWidth &&
          ringOffset == other.ringOffset &&
          ringInset == other.ringInset &&
          fillColor == other.fillColor &&
          strokeColor == other.strokeColor &&
          animationType == other.animationType &&
          preserveColors == other.preserveColors &&
          mouseCursor == other.mouseCursor &&
          positionType == other.positionType &&
          positionTop == other.positionTop &&
          positionRight == other.positionRight &&
          positionBottom == other.positionBottom &&
          positionLeft == other.positionLeft &&
          positionTopFraction == other.positionTopFraction &&
          positionRightFraction == other.positionRightFraction &&
          positionBottomFraction == other.positionBottomFraction &&
          positionLeftFraction == other.positionLeftFraction &&
          translateXFraction == other.translateXFraction &&
          translateYFraction == other.translateYFraction &&
          keepInside == other.keepInside;

  @override
  int get hashCode =>
      isHidden.hashCode ^
      displayType.hashCode ^
      decoration.hashCode ^
      width.hashCode ^
      height.hashCode ^
      widthFactor.hashCode ^
      heightFactor.hashCode ^
      constraints.hashCode ^
      Object.hash(
        minWidthFraction,
        maxWidthFraction,
        minHeightFraction,
        maxHeightFraction,
      ) ^
      padding.hashCode ^
      paddingFraction.hashCode ^
      margin.hashCode ^
      marginXAuto.hashCode ^
      marginTopAuto.hashCode ^
      flexDirection.hashCode ^
      mainAxisAlignment.hashCode ^
      crossAxisAlignment.hashCode ^
      runAlignment.hashCode ^
      gapX.hashCode ^
      gapY.hashCode ^
      mainAxisSize.hashCode ^
      flex.hashCode ^
      flexFit.hashCode ^
      flexLooseWeight.hashCode ^
      basisFactor.hashCode ^
      basisSize.hashCode ^
      alignSelf.hashCode ^
      justifySelf.hashCode ^
      contentAlignment.hashCode ^
      textBaseline.hashCode ^
      gridCols.hashCode ^
      gridColSpan.hashCode ^
      order.hashCode ^
      flexReverse.hashCode ^
      tightStack.hashCode ^
      color.hashCode ^
      fontSize.hashCode ^
      fontWeight.hashCode ^
      fontStyle.hashCode ^
      letterSpacing.hashCode ^
      letterSpacingUnit.hashCode ^
      heightLine.hashCode ^
      heightLineFactor.hashCode ^
      textDecoration.hashCode ^
      textDecorationColor.hashCode ^
      textDecorationStyle.hashCode ^
      textDecorationThickness.hashCode ^
      textAlign.hashCode ^
      textOverflow.hashCode ^
      maxLines.hashCode ^
      softWrap.hashCode ^
      textTransform.hashCode ^
      fontFamily.hashCode ^
      (fontFeatures == null ? 0 : Object.hashAll(fontFeatures!)) ^
      (replacedFontFeatureTags == null
          ? 0
          : Object.hashAllUnordered(replacedFontFeatureTags!)) ^
      boxShadow.hashCode ^
      shadowColor.hashCode ^
      debug.hashCode ^
      opacity.hashCode ^
      scale.hashCode ^
      grayscale.hashCode ^
      backdropBlur.hashCode ^
      backdropSaturate.hashCode ^
      zIndex.hashCode ^
      overflow.hashCode ^
      overflowX.hashCode ^
      overflowY.hashCode ^
      clipBehavior.hashCode ^
      aspectRatio.hashCode ^
      transitionDuration.hashCode ^
      transitionCurve.hashCode ^
      ringShadow.hashCode ^
      ringColor.hashCode ^
      ringWidth.hashCode ^
      ringOffset.hashCode ^
      ringInset.hashCode ^
      fillColor.hashCode ^
      strokeColor.hashCode ^
      animationType.hashCode ^
      preserveColors.hashCode ^
      mouseCursor.hashCode ^
      positionType.hashCode ^
      positionTop.hashCode ^
      positionRight.hashCode ^
      positionBottom.hashCode ^
      positionLeft.hashCode ^
      positionTopFraction.hashCode ^
      positionRightFraction.hashCode ^
      positionBottomFraction.hashCode ^
      positionLeftFraction.hashCode ^
      translateXFraction.hashCode ^
      translateYFraction.hashCode ^
      keepInside.hashCode;

  /// Calculates the effective line height as a multiplier for TextStyle.height.
  ///
  /// Flutter's TextStyle.height is a multiplier (e.g., 1.5 means 1.5x font size).
  /// - `heightLine` is stored as pixels, so we divide by fontSize to get multiplier
  /// - `heightLineFactor` is already a multiplier (e.g., from `leading-loose`)
  double? get effectiveLineHeight {
    if (heightLine != null && fontSize != null && fontSize! > 0) {
      // Convert pixel value to multiplier: 36px / 24px = 1.5
      return heightLine! / fontSize!;
    } else if (heightLineFactor != null) {
      // Already a factor like 1.5
      return heightLineFactor;
    }
    return null;
  }

  /// The `ring-*` outline as a decoration to paint in the FOREGROUND of the
  /// element's box, or null when it carries no ring (or `ring-0`).
  ///
  /// Tailwind's ring is a box-shadow, and a browser clips a box-shadow to the
  /// outside of its element, so what a reader sees is an outline. A Flutter
  /// [BoxShadow] is not clipped, which filled every element without a
  /// background with the ring colour, so widgets paint this instead: a stroke
  /// [ringWidth] wide outside the box, or inside it for `ring-inset`, on the
  /// box's own corner radius. A `ring-offset-*` moves the stroke that far out
  /// and leaves the gap unpainted, since Wind has no `ring-offset-color`.
  ///
  /// `strokeAlign` 1 puts the stroke wholly outside the edge; each further
  /// `2 / width` moves it one logical pixel out, which is how the offset is
  /// expressed without a second box.
  BoxDecoration? get ringOutline {
    final double width = ringWidth ?? 0;
    final Color? color = ringColor;
    if (width <= 0 || color == null || (ringShadow?.isEmpty ?? true)) {
      return null;
    }

    final double offset = ringOffset ?? 0;
    final double strokeAlign = (ringInset ?? false)
        ? BorderSide.strokeAlignInside
        : BorderSide.strokeAlignOutside + 2 * offset / width;

    return BoxDecoration(
      borderRadius: decoration?.borderRadius,
      border: Border.all(color: color, width: width, strokeAlign: strokeAlign),
    );
  }

  /// Whether an em [letterSpacing] has no [fontSize] of its own to resolve
  /// against, so [toTextStyle] needs the font size the text inherits.
  ///
  /// Widgets read it to skip the `DefaultTextStyle.of` lookup (and the
  /// rebuild dependency it registers) whenever the answer is not needed.
  bool get needsInheritedFontSize =>
      letterSpacing != null &&
      letterSpacingUnit == WindLetterSpacingUnit.em &&
      fontSize == null;

  /// The letter spacing in logical pixels, the unit Flutter's
  /// [TextStyle.letterSpacing] takes.
  ///
  /// An em value is multiplied by [fontSize], else by [inheritedFontSize],
  /// else by [kDefaultFontSize], the size Flutter paints a style with no font
  /// size at. CSS computes `letter-spacing` the same way: against the font
  /// size of the element that declares it, and descendants inherit the
  /// resulting length rather than the em.
  double? effectiveLetterSpacing({double? inheritedFontSize}) {
    if (letterSpacing == null ||
        letterSpacingUnit == WindLetterSpacingUnit.px) {
      return letterSpacing;
    }

    return letterSpacing! * (fontSize ?? inheritedFontSize ?? kDefaultFontSize);
  }

  /// Whether this style sets or clears OpenType features, so the features the
  /// text inherits matter to [resolveFontFeatures].
  ///
  /// Widgets read it to skip the `DefaultTextStyle.of` lookup (and the
  /// rebuild dependency it registers) whenever the answer is not needed.
  bool get needsInheritedFontFeatures =>
      fontFeatures != null || replacedFontFeatureTags != null;

  /// The OpenType features a text draws with: the [inherited] ones, minus the
  /// tags in [replacedFontFeatureTags], plus [fontFeatures], plus the
  /// [explicit] ones of a `TextStyle` the caller passed in.
  ///
  /// Each layer replaces the previous one per tag, never wholesale: Flutter's
  /// `TextStyle.merge` and `DefaultTextStyle.merge` swap a non-null feature
  /// list for the other one, which made a `slashed-zero` inside a
  /// `tabular-nums` element lose the tabular figures, and `normal-nums` lose
  /// an unrelated `ss01`. An explicit `FontFeature.disable('tnum')` therefore
  /// wins over a `tabular-nums` of the className.
  List<FontFeature> resolveFontFeatures({
    List<FontFeature>? inherited,
    List<FontFeature>? explicit,
  }) {
    final Set<String> replaced = replacedFontFeatureTags ?? const {};
    final Map<String, FontFeature> byTag = {
      for (final FontFeature feature in inherited ?? const <FontFeature>[])
        if (!replaced.contains(feature.feature)) feature.feature: feature,
      for (final FontFeature feature in fontFeatures ?? const <FontFeature>[])
        feature.feature: feature,
      for (final FontFeature feature in explicit ?? const <FontFeature>[])
        feature.feature: feature,
    };

    return List.unmodifiable(byTag.values);
  }

  /// Converts the typography properties of this `WindStyle` into a
  /// Flutter `TextStyle`.
  ///
  /// This allows `WDiv` to pass these styles down to its children via
  /// `DefaultTextStyle`, enabling CSS-like inheritance.
  ///
  /// [inheritedFontSize] is the font size the text renders at when this
  /// style sets none; only an em letter spacing reads it (see
  /// [needsInheritedFontSize] and [effectiveLetterSpacing]).
  ///
  /// [inheritedFontFeatures] are the features the text inherits; the style's
  /// own compose with them (see [needsInheritedFontFeatures] and
  /// [resolveFontFeatures]).
  TextStyle toTextStyle({
    double? inheritedFontSize,
    List<FontFeature>? inheritedFontFeatures,
  }) {
    return TextStyle(
      color: color,
      fontSize: fontSize,
      fontWeight: fontWeight,
      fontStyle: fontStyle,
      letterSpacing: effectiveLetterSpacing(
        inheritedFontSize: inheritedFontSize,
      ),
      height: effectiveLineHeight,
      decoration: textDecoration,
      decorationColor: textDecorationColor,
      decorationStyle: textDecorationStyle,
      decorationThickness: textDecorationThickness,
      fontFamily: fontFamily,
      fontFeatures: needsInheritedFontFeatures
          ? resolveFontFeatures(inherited: inheritedFontFeatures)
          : null,
    );
  }

  @override
  String toString() {
    return 'WindStyle{'
        'isHidden: $isHidden, '
        'displayType: $displayType, '
        'decoration: $decoration, '
        'width: $width, '
        'height: $height, '
        'widthFactor: $widthFactor, '
        'heightFactor: $heightFactor, '
        'constraints: $constraints, '
        'minWidthFraction: $minWidthFraction, '
        'maxWidthFraction: $maxWidthFraction, '
        'minHeightFraction: $minHeightFraction, '
        'maxHeightFraction: $maxHeightFraction, '
        'padding: $padding, '
        'paddingFraction: $paddingFraction, '
        'margin: $margin, '
        'marginXAuto: $marginXAuto, '
        'marginTopAuto: $marginTopAuto, '
        'flexDirection: $flexDirection, '
        'mainAxisAlignment: $mainAxisAlignment, '
        'crossAxisAlignment: $crossAxisAlignment, '
        'runAlignment: $runAlignment, '
        'gapX: $gapX, '
        'gapY: $gapY, '
        'mainAxisSize: $mainAxisSize, '
        'flex: $flex, '
        'flexFit: $flexFit, '
        'flexLooseWeight: $flexLooseWeight, '
        'basisFactor: $basisFactor, '
        'basisSize: $basisSize, '
        'alignSelf: $alignSelf, '
        'justifySelf: $justifySelf, '
        'contentAlignment: $contentAlignment, '
        'textBaseline: $textBaseline, '
        'gridCols: $gridCols, '
        'gridColSpan: $gridColSpan, '
        'order: $order, '
        'flexReverse: $flexReverse, '
        'tightStack: $tightStack, '
        'color: $color, '
        'fontSize: $fontSize, '
        'fontWeight: $fontWeight, '
        'fontStyle: $fontStyle, '
        'letterSpacing: $letterSpacing, '
        'letterSpacingUnit: $letterSpacingUnit, '
        'heightLine: $heightLine, '
        'heightLineFactor: $heightLineFactor, '
        'textDecoration: $textDecoration, '
        'textDecorationColor: $textDecorationColor, '
        'textDecorationStyle: $textDecorationStyle, '
        'textDecorationThickness: $textDecorationThickness, '
        'textAlign: $textAlign, '
        'textOverflow: $textOverflow, '
        'maxLines: $maxLines, '
        'softWrap: $softWrap, '
        'textTransform: $textTransform, '
        'fontFamily: $fontFamily, '
        'fontFeatures: $fontFeatures, '
        'replacedFontFeatureTags: $replacedFontFeatureTags, '
        'boxShadow: $boxShadow, '
        'shadowColor: $shadowColor, '
        'debug: $debug, '
        'opacity: $opacity, '
        'scale: $scale, '
        'grayscale: $grayscale, '
        'backdropBlur: $backdropBlur, '
        'backdropSaturate: $backdropSaturate, '
        'zIndex: $zIndex, '
        'overflow: $overflow, '
        'overflowX: $overflowX, '
        'overflowY: $overflowY, '
        'clipBehavior: $clipBehavior, '
        'aspectRatio: $aspectRatio, '
        'transitionDuration: $transitionDuration, '
        'transitionCurve: $transitionCurve, '
        'ringShadow: $ringShadow, '
        'ringColor: $ringColor, '
        'ringWidth: $ringWidth, '
        'ringOffset: $ringOffset, '
        'ringInset: $ringInset, '
        'fillColor: $fillColor, '
        'strokeColor: $strokeColor, '
        'animationType: $animationType, '
        'preserveColors: $preserveColors, '
        'mouseCursor: $mouseCursor, '
        'positionType: $positionType, '
        'positionTop: $positionTop, '
        'positionRight: $positionRight, '
        'positionBottom: $positionBottom, '
        'positionLeft: $positionLeft, '
        'positionTopFraction: $positionTopFraction, '
        'positionRightFraction: $positionRightFraction, '
        'positionBottomFraction: $positionBottomFraction, '
        'positionLeftFraction: $positionLeftFraction, '
        'translateXFraction: $translateXFraction, '
        'translateYFraction: $translateYFraction, '
        'keepInside: $keepInside'
        '}';
  }
}

import 'package:flutter/painting.dart';

import 'class_tokens.dart';
import 'parsers/flexbox_grid_parser.dart';
import 'parsers/padding_parser.dart';
import 'parsers/position_parser.dart';
import 'parsers/sizing_parser.dart';

/// What a widget decides from the text of a className rather than from its
/// parsed style, resolved once per distinct string.
///
/// A flex asks these of every child on every build, so splitting the text
/// there cost more than the cached parse beside it. The answers depend on the
/// string alone: no theme, state or breakpoint, so an alias counts only in a
/// className that was expanded first.
class WindClassFacts {
  WindClassFacts._(this._className);

  static final Map<String, WindClassFacts> _cache = {};

  /// The facts of [className], from the cache after the first call.
  static WindClassFacts of(String className) =>
      _cache[className] ??= WindClassFacts._(className);

  /// Drops every entry.
  static void clearCache() => _cache.clear();

  final String _className;

  late final _TokenFacts _tokens = _TokenFacts(_className);

  /// Whether a token makes the widget wrap itself in `Expanded` or `Flexible`,
  /// under any prefix.
  bool get selfWrapsInFlex => _tokens.selfWrapsInFlex;

  /// Whether [selfWrapsInFlex] holds through tokens behind `hover:`, `focus:`
  /// or `active:` alone.
  bool get flexesOnlyInteracting =>
      _tokens.selfWrapsInFlex && !_tokens.flexesAtRest;

  /// Whether an unprefixed token takes a share of a row's free space.
  bool get growsUnprefixed => _tokens.growsUnprefixed;

  /// Whether a `justify-between`, `justify-around` or `justify-evenly` is
  /// present behind a prefix.
  bool get spreadsUnderPrefix => _tokens.spreadsUnderPrefix;

  /// Whether one of them is present without a prefix.
  bool get spreadsUnprefixed => _tokens.spreadsUnprefixed;

  /// Whether an `items-*` is present behind a prefix.
  bool get alignsItemsUnderPrefix => _tokens.alignsItemsUnderPrefix;

  /// Whether `shrink-0` or `flex-none` is present, under any prefix.
  bool get neverShrinks => _tokens.neverShrinks;

  /// Whether an unprefixed `w-full` is present.
  bool get hasBareFullWidth => _tokens.hasBareFullWidth;

  /// Whether an unprefixed `absolute` is present.
  bool get hasBareAbsolute => _tokens.hasBareAbsolute;

  /// Whether a width class is present, under any prefix.
  bool get setsCrossWidth => _tokens.setsCrossWidth;

  /// Whether a width that is a share of the parent (`w-full`, `size-1/2`,
  /// `w-[50%]`) is present, under any prefix.
  bool get hasWidthFraction => _tokens.hasWidthFraction;

  /// Whether a share of the parent on either axis (`w-full`, `h-1/2`,
  /// `size-[50%]`) is present, under any prefix.
  bool get hasFraction => _tokens.hasFraction;

  /// Whether a width that is no such share (`w-32`, `size-4`, `w-screen`) is
  /// present, under any prefix.
  bool get hasFixedWidth => _tokens.hasFixedWidth;

  /// The prefixes of each prefixed [hasWidthFraction] class that a state can
  /// turn on, without those of the device and text size, which a parse reads
  /// from the context; a class with no other prefix is left out. A breakpoint
  /// stays in and is no state either: a parse reads it from the window.
  List<Set<String>> get stateWidthFractions => _tokens.stateWidthFractions;

  /// The last unprefixed text alignment, as in the text parser.
  TextAlign? get textAlign => _tokens.textAlign;

  /// The text alignments behind a state or a breakpoint; null without one.
  Set<TextAlign>? get prefixedTextAligns => _tokens.prefixedTextAligns;

  /// Whether the text names `absolute`.
  late final bool isAbsolute = _className.contains('absolute');

  // The `mentions*` facts search the text, not its tokens: false rules a class
  // out, true can be another class around the same letters (`inactive:p-2`
  // mentions `active:`), so the parse still decides.

  /// Whether a class that gives or takes a flex share is behind a prefix.
  bool get switchesFlex => _tokens.switchesFlex;

  /// The same, leaving out a child that `hidden` or `absolute` takes away: a
  /// share that starts or ends while the child stays in the flow.
  bool get switchesFlexInFlow => _tokens.switchesFlexInFlow;

  /// Whether the text names the `hover:` prefix.
  late final bool mentionsHover = _className.contains('hover:');

  /// Whether the text names the `focus:` prefix.
  late final bool mentionsFocus = _className.contains('focus:');

  /// Whether the text names the `active:` prefix.
  late final bool mentionsActive = _className.contains('active:');

  /// Whether the text names the `tv:` prefix.
  late final bool mentionsTv = _className.contains('tv:');

  /// Whether the text names the `large-text:` prefix.
  late final bool mentionsLargeText = _className.contains('large-text:');

  /// Whether the text names a `self-*`, `justify-self-*` or `place-self-*`.
  late final bool mentionsSelf = _className.contains('self-');

  /// Whether the text names a `col-span-*`.
  late final bool mentionsColSpan = _className.contains('col-span-');

  /// Whether the text names a `basis-*`.
  late final bool mentionsBasis = _className.contains('basis-');

  /// Whether the text names a `-space-x-*` or `-space-y-*`.
  late final bool mentionsOverlap =
      _className.contains('-space-') && _overlapClass.hasMatch(_className);

  /// At the start of a token only: `bg-space-900` is a colour called `space`.
  static final RegExp _overlapClass = RegExp(r'(?<![^\s:])-space-[xy]-');

  /// Whether the text names `hidden`, under any prefix or in another class
  /// (`overflow-hidden`): the parse decides.
  late final bool mentionsHidden = _className.contains('hidden');

  /// Whether the text names `mt-auto`.
  late final bool mentionsAutoTopMargin = _className.contains('mt-auto');

  /// Whether the text names a class that may set a height (`h-*`, `size-*`);
  /// `min-h-*` counts too.
  late final bool mentionsHeight =
      _className.contains('h-') || _className.contains('size-');

  /// Whether the text names an `order-*`; a `border-*` counts too.
  late final bool mentionsOrder = _className.contains('order-');

  /// Whether the text names `selectable`.
  late final bool mentionsSelectable = _className.contains('selectable');

  /// Whether the text names an arbitrary percentage (`p-[4%]`).
  late final bool mentionsPercent = _className.contains('%]');

  /// The className without the classes behind a `tv:` prefix.
  late final String withoutTv = classTokens(_className)
      .where((String token) {
        final List<String> parts = token.split(':');
        return !parts.sublist(0, parts.length - 1).contains('tv');
      })
      .join(' ');

  /// The className without `truncate`, under any prefix.
  late final String withoutTruncate = classTokens(_className)
      .where((String token) => token.split(':').last != 'truncate')
      .join(' ');

  /// Whether a percentage padding is present, under any prefix.
  late final bool hasPercentPadding = PaddingParser.hasPercentToken(_className);

  /// Whether a percentage `min-*` or `max-*` is present, under any prefix.
  late final bool hasPercentLimit = SizingParser.hasPercentLimitToken(
    _className,
  );

  /// Whether the text names a `min-*` or `max-*` size, under any prefix.
  late final bool mentionsLimit =
      _className.contains('min-w-') ||
      _className.contains('max-w-') ||
      _className.contains('min-h-') ||
      _className.contains('max-h-');

  /// Whether a percentage offset is present, under any prefix.
  late final bool hasPercentInset = PositionParser.hasPercentToken(_className);

  /// The classes a flex that stretches or shrinks its children picks their
  /// wrapper by, under any prefix, in the order written.
  late final String flexShape = _tokensMatching(_flexShapeClass);

  /// The same for the classes every flex picks a wrapper by.
  late final String sizeShape = _tokensMatching(_sizeShapeClass);

  /// The classes of a child that decide no wrapper: two that agree in these
  /// differ, at most, in what the flex wraps them by.
  late final String unshaped = classTokens(_className)
      .where(
        (String token) =>
            !_flexShapeClass.hasMatch(token) &&
            !_sizeShapeClass.hasMatch(token) &&
            !_widthClass.hasMatch(token) &&
            !_displayClass.hasMatch(token),
      )
      .join(' ');

  static final RegExp _displayClass = RegExp(
    r'(?:^|:)(?:hidden|flex|block|grid|wrap)$',
  );

  static final RegExp _widthClass = RegExp(r'(?:^|:)(?:w|size|min-w|max-w)-');

  String _tokensMatching(RegExp pattern) =>
      classTokens(_className).where(pattern.hasMatch).join(' ');

  static final RegExp _flexShapeClass = RegExp(
    r'(?:^|:)(?:flex(?:-(?!row|col|wrap|stack)[a-z0-9-]+)?|grow(?:-0)?|shrink(?:-0)?|absolute)$',
  );

  static final RegExp _sizeShapeClass = RegExp(r'(?:^|:)(?:w-full|basis-.+)$');

  /// Whether a `translate-*` or `keep-inside` is present, under any prefix.
  late final bool hasPlacement = PositionParser.hasPlacementToken(_className);

  /// Whether `relative` or a `z-*` is present, under any prefix.
  late final bool setsPaintOrder =
      (_className.contains('relative') || _className.contains('z-')) &&
      _paintOrderClass.hasMatch(_className);

  static final RegExp _paintOrderClass = RegExp(
    r'(?<![^\s:])(?:relative(?!\S)|z-)',
  );

  /// Whether a class resolves against the screen size, under any prefix.
  late final bool readsScreenSize =
      (_className.contains('-screen') || _className.contains('-full')) &&
      _screenClass.hasMatch(_className);

  /// The classes `SizingParser` resolves against the screen: the `*-screen`
  /// family, plus `min-w-full` / `min-h-full`, which fall back to its size.
  static final RegExp _screenClass = RegExp(
    r'(?<![^\s:])(?:(?:w|h|size|min-w|max-w|min-h|max-h)-screen|min-[wh]-full)(?!\S)',
  );
}

/// The facts that need the className split, read in one pass over its tokens.
class _TokenFacts {
  _TokenFacts(String className) {
    for (final String raw in classTokens(className)) {
      final int prefix = raw.lastIndexOf(':');
      final bool bare = prefix == -1;
      final String token = bare ? raw : raw.substring(prefix + 1);

      final bool grows =
          token == 'grow' ||
          token == 'flex-grow' ||
          token == 'flex-auto' ||
          _numericFlex.hasMatch(token);
      if (grows ||
          FlexboxGridParser.looseWeight(token) != null ||
          token == 'shrink' ||
          token == 'flex-shrink' ||
          token == 'flex-initial') {
        selfWrapsInFlex = true;
        if (!_interaction.hasMatch(raw)) flexesAtRest = true;
        if (!bare) switchesFlexInFlow = true;
      }
      if (grows && bare) growsUnprefixed = true;
      if (!bare && _leaves.contains(token)) switchesFlex = true;
      if (!bare && _flexOff.contains(token)) switchesFlexInFlow = true;
      if (raw == 'hidden') hasBareHidden = true;
      if (!bare && FlexboxGridParser.isDisplay(token)) showsUnderPrefix = true;
      if (!bare && token == 'relative') returnsUnderPrefix = true;
      if (_spreads.contains(token)) {
        bare ? spreadsUnprefixed = true : spreadsUnderPrefix = true;
      }
      if (!bare && token.startsWith('items-')) alignsItemsUnderPrefix = true;
      if (token == 'shrink-0' || token == 'flex-none') neverShrinks = true;
      if (raw == 'w-full') hasBareFullWidth = true;
      if (raw == 'absolute') hasBareAbsolute = true;
      if (token.startsWith('w-') ||
          token.startsWith('size-') ||
          token.startsWith('min-w-') ||
          token.startsWith('max-w-')) {
        setsCrossWidth = true;
      }
      if (_sizeFraction.hasMatch(token)) hasFraction = true;
      if (_widthFraction.hasMatch(token)) {
        hasWidthFraction = true;
        if (!bare) {
          final Set<String> prefixes = raw
              .substring(0, prefix)
              .split(':')
              .toSet();
          final Set<String> states = prefixes.difference(_devicePrefixes);
          if (states.isNotEmpty) stateWidthFractions.add(states);
        }
      } else if (token.startsWith('w-') || token.startsWith('size-')) {
        hasFixedWidth = true;
      }

      final TextAlign? align = _textAligns[token];
      if (align == null) continue;
      if (bare) {
        textAlign = align;
      } else {
        (prefixedTextAligns ??= <TextAlign>{}).add(align);
      }
    }
    // `hidden md:flex` and `absolute md:relative` bring a child, and the
    // share it claims, back.
    if (switchesFlexInFlow ||
        (hasBareHidden && showsUnderPrefix) ||
        (hasBareAbsolute && returnsUnderPrefix)) {
      switchesFlex = true;
    }
  }

  static const Set<String> _devicePrefixes = {
    'ios',
    'android',
    'macos',
    'windows',
    'linux',
    'web',
    'mobile',
    'tv',
    'large-text',
  };

  static const Set<String> _flexOff = {'grow-0', 'shrink-0', 'flex-none'};

  static const Set<String> _leaves = {'hidden', 'absolute'};

  static const Set<String> _spreads = {
    'justify-between',
    'justify-around',
    'justify-evenly',
  };

  static final RegExp _interaction = RegExp(r'(?:^|:)(?:hover|focus|active):');

  static final RegExp _numericFlex = RegExp(r'^flex-[0-9]+$');

  static final RegExp _widthFraction = RegExp(
    r'^(?:w|size)-(?:full|[0-9.]+/[0-9.]+|\[[0-9.]+%\])$',
  );

  static final RegExp _sizeFraction = RegExp(
    r'^(?:w|h|size)-(?:full|[0-9.]+/[0-9.]+|\[[0-9.]+%\])$',
  );

  static const Map<String, TextAlign> _textAligns = {
    'text-left': TextAlign.left,
    'text-start': TextAlign.start,
    'text-center': TextAlign.center,
    'text-right': TextAlign.right,
    'text-end': TextAlign.end,
    'text-justify': TextAlign.justify,
  };

  bool selfWrapsInFlex = false;
  bool flexesAtRest = false;
  bool switchesFlex = false;
  bool switchesFlexInFlow = false;
  bool hasBareHidden = false;
  bool showsUnderPrefix = false;
  bool returnsUnderPrefix = false;
  bool growsUnprefixed = false;
  bool spreadsUnderPrefix = false;
  bool spreadsUnprefixed = false;
  bool alignsItemsUnderPrefix = false;
  bool neverShrinks = false;
  bool hasBareFullWidth = false;
  bool hasBareAbsolute = false;
  bool setsCrossWidth = false;
  bool hasWidthFraction = false;
  bool hasFraction = false;
  bool hasFixedWidth = false;
  final List<Set<String>> stateWidthFractions = [];
  TextAlign? textAlign;
  Set<TextAlign>? prefixedTextAligns;
}

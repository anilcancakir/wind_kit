import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../core/platform_service.dart';
import '../theme/wind_theme.dart';
import '../theme/wind_theme_data.dart';
import '../utils/wind_perf_counters.dart';
import 'alias_expander.dart';
import 'class_tokens.dart';
import 'wind_class_facts.dart';
import 'parsers/animation_parser.dart';
import 'parsers/aspectratio_parser.dart';
import 'parsers/backdrop_parser.dart';
import 'parsers/background_parser.dart';
import 'parsers/border_parser.dart';
import 'parsers/cursor_parser.dart';
import 'parsers/debug_parser.dart';
import 'parsers/flexbox_grid_parser.dart';
import 'parsers/grayscale_parser.dart';
import 'parsers/margin_parser.dart';
import 'parsers/opacity_parser.dart';
import 'parsers/order_parser.dart';
import 'parsers/overflow_parser.dart';
import 'parsers/padding_parser.dart';
import 'parsers/position_parser.dart';
import 'parsers/ring_parser.dart';
import 'parsers/scale_parser.dart';
import 'parsers/shadow_parser.dart';
import 'parsers/sizing_parser.dart';
import 'parsers/svg_parser.dart';
import 'parsers/text_parser.dart';
import 'parsers/transition_parser.dart';
import 'parsers/wind_parser_interface.dart';
import 'parsers/zindex_parser.dart';
import 'wind_context.dart';
import 'wind_state_shape.dart';
import 'wind_style.dart';

/// **The Core Parsing Engine**
///
/// `WindParser` is responsible for converting utility class strings into
/// structured [WindStyle] objects. It acts as the central orchestrator that:
///
/// 1. **Parses:** Splits className strings and delegates to specialized parsers.
/// 2. **Resolves:** Handles responsive (`md:`), state (`hover:`), dark (`dark:`), platform (`ios:`) and text size (`large-text:`) prefixes.
/// 3. **Groups:** Uses first-match-wins strategy to assign classes to appropriate parsers.
/// 4. **Caches:** Memoizes results using context-sensitive cache keys.
///
/// ### Cache Key Composition
///
/// Cache keys are generated from the [WindContext.cacheKey] method and include:
/// - `className` - The input utility string
/// - `activeBreakpoint` - Current responsive breakpoint ('base', 'sm', 'md', etc.)
/// - `theme` - A number standing for the values of the [WindThemeData], brightness and `television` included
/// - `platform` - Current platform ('ios', 'android', 'web', etc.)
/// - `activeStates` - Sorted list of active states ('hover', 'focus', custom states, and 'large-text' for a className that names it)
/// - the screen size - only for a className with a class that reads it (`h-screen`, `min-w-full`)
///
/// ### Prefix Resolution
///
/// The parser resolves prefixed classes through [resolveClasses]:
/// - **Responsive:** `md:bg-blue-500` applies only on medium+ screens
/// - **State:** `hover:text-white` applies only when hovering
/// - **Dark mode:** `dark:bg-gray-900` applies only in dark theme
/// - **Platform:** `ios:rounded-lg` applies only on iOS
/// - **Television:** `tv:p-10` applies only when `WindThemeData.television` is set
/// - **Text size:** `large-text:grid-cols-2` applies from `WindThemeData.largeTextScale` up
/// - **Custom:** `loading:opacity-50` applies when 'loading' state is active
///
/// ### Parser Registration
///
/// Parsers are registered in [_parserMap] with unique keys:
/// ```dart
/// _parserMap = {
///   'background': BackgroundParser(),
///   'border': BorderParser(),
///   // ... other parsers
/// };
/// ```
///
/// Classes are grouped by the first parser that returns `true` from `canParse()`.
/// Multiple classes can be assigned to the same parser and are processed together.
///
/// ### Example Usage:
///
/// ```dart
/// final style = WindParser.parse(
///   "bg-red-500 md:bg-blue-500 hover:bg-green-500",
///   context,
///   states: {'loading'},
/// );
/// ```
class WindParser {
  /// Cache for parsed styles
  static final Map<String, WindStyle> _styleCache = {};

  /// Size-less cache key to the full key last stored for it, for the
  /// classNames whose key carries the screen size.
  static final Map<String, String> _screenKeyedEntries = {};

  /// The [WindContext.themeId]s the caches hold entries for.
  static final Set<int> _cachedThemes = {};

  /// Alias keys already warned about this session (debug-only).
  ///
  /// Both shadow warnings and cycle/cap warnings dedup through this set so a
  /// repeated render of the same offending className logs once, not per frame.
  static final Set<String> _warnedAliases = {};

  /// Shapes resolved by [parseWithShape], keyed by the className with no
  /// state and no screen size, so every state and window size of one
  /// className shares one entry; [_stateless] marks a className without a
  /// state variant.
  static final Map<String, WindStateShape> _shapeCache = {};

  /// The shape for a full [_styleCache] key, so a warm [parseWithShape] pays
  /// one map lookup on top of [parse]. A className with no state variant maps
  /// to [_stateless].
  static final Map<String, WindStateShape> _shapeByKey = {};

  /// Size-less key to the [_shapeByKey] key last stored for it, for the
  /// classNames whose key carries the screen size, as [_screenKeyedEntries]
  /// keeps one entry per className through a window drag.
  static final Map<String, String> _screenShapeKeys = {};

  /// Marks a [_shapeByKey] entry whose className names no state.
  static const WindStateShape _stateless = WindStateShape();

  /// The number of parses [parseWithShape] ran to resolve shapes since the
  /// last [clearCache], so a test can pin that a warm build resolves none.
  @visibleForTesting
  static int debugShapeParseCount = 0;

  /// Valid Wind tokens that no parser in [_parserMap] claims, so the
  /// unknown-token warning must NOT fire on them. Two groups:
  ///
  /// - Widget-consumed: `object-*` is read by `WImage._parseObjectFit` and
  ///   `WImage._parseObjectPosition`, not by a parser, yet the full className
  ///   still flows through here.
  /// - Deliberately inert compat tokens that Wind accepts as no-ops and that
  ///   Wind's own widget docstrings / the documented consumer contract emit
  ///   (e.g. `transition-colors` in `WButton`). Warning "ignored" on these is
  ///   a false positive: they are valid Tailwind tokens, not typos, so
  ///   silencing them keeps the warning aimed at genuine typos. Whole families
  ///   are listed (not cherry-picked members) so the set stays coherent.
  static const Set<String> _knownUnparsedTokens = {
    // object-fit (consumed by WImage)
    'object-cover', 'object-contain', 'object-fill', 'object-none',
    'object-scale-down',
    // object-position (consumed by WImage)
    'object-bottom', 'object-center', 'object-left', 'object-left-bottom',
    'object-left-top', 'object-right', 'object-right-bottom',
    'object-right-top', 'object-top',
    // inline display keywords (FlexboxGridParser claims flex/grid/block/hidden
    // but not the inline-* family; inline-flex is emitted by WBadge, and inline
    // display has no Flutter layout meaning so these are inert, not typos)
    'inline-flex', 'inline-block', 'inline',
    // transition shorthands (TransitionParser only claims duration-/ease-)
    'transition', 'transition-all', 'transition-colors', 'transition-transform',
    'transition-opacity', 'transition-shadow', 'transition-none',
    // font smoothing (inert)
    'antialiased', 'subpixel-antialiased',
    // screen-reader visibility (inert)
    'sr-only', 'not-sr-only',
  };

  /// Map of property names to their respective parsers
  static final Map<String, WindParserInterface> _parserMap = {
    'background': const BackgroundParser(),
    'border': const BorderParser(),
    'sizing': const SizingParser(),
    'padding': const PaddingParser(),
    'margin': const MarginParser(),
    'position': const PositionParser(),
    'order': const OrderParser(),
    'flexbox_grid': const FlexboxGridParser(),
    'text': const TextParser(),
    'debug': const DebugParser(),
    'shadow': const ShadowParser(),
    'opacity': const OpacityParser(),
    'scale': const ScaleParser(),
    'grayscale': const GrayscaleParser(),
    'backdrop': const BackdropParser(),
    'zindex': const ZIndexParser(),
    'overflow': const OverflowParser(),
    'aspectratio': const AspectRatioParser(),
    'transition': const TransitionParser(),
    'ring': const RingParser(),
    'svg': const SvgParser(),
    'animation': const AnimationParser(),
    'cursor': const CursorParser(),
  };

  /// Clears the entire style cache.
  ///
  /// Tests call it in `setUp`, because the cache outlives a test. An app does
  /// not need it: a changed theme has its own entries.
  static void clearCache() {
    _clearEntries();
    debugShapeParseCount = 0;
    _warnedAliases.clear();
    // The counters describe this cache's behaviour, so they only mean anything
    // against the cache they were measured on. Resetting here, rather than at
    // each call site, is also what keeps the counters out of every existing
    // test: the whole suite already calls clearCache() in setUp, and a count
    // that outlived the clear would leak into the next test in the file.
    WindPerfCounters.reset();
  }

  static void _clearEntries() {
    _ownerByClass.clear();
    _expandedByTheme.clear();
    WindClassFacts.clearCache();
    _styleCache.clear();
    _screenKeyedEntries.clear();
    _shapeCache.clear();
    _shapeByKey.clear();
    _screenShapeKeys.clear();
    _cachedThemes.clear();
  }

  /// Expanded classNames by theme and raw className. A widget needs the
  /// expansion before it can look up its style, so without this a warm build
  /// split and expanded every className of a theme with aliases again.
  static final Map<int, Map<String, String>> _expandedByTheme = {};

  /// [className] with the aliases of [theme] expanded, once per theme.
  @internal
  static String expandedClassName(String className, WindThemeData theme) {
    if (theme.aliases.isEmpty) return className;
    final Map<String, String> known =
        _expandedByTheme[WindContext.themeIdOf(theme)] ??= _newTheme(theme);

    return known[className] ??= expandThemeAliases(
      className,
      theme,
      // The pure expander stays Flutter-free; the kDebugMode gate and the
      // warn-once dedup live here, in the caller.
      onWarn: kDebugMode ? (message) => _warnAlias(className, message) : null,
    );
  }

  static Map<String, String> _newTheme(WindThemeData theme) {
    if (kDebugMode) _warnOnShadowedAliases(theme);
    // A parse on a base style takes no key, so [_keyFor] never sees its theme.
    if (_expandedByTheme.length >= WindContext.maxThemes) {
      _expandedByTheme.clear();
    }

    return {};
  }

  /// The cache key of [expanded] in [windContext].
  ///
  /// Drops every entry when a theme past [WindContext.maxThemes] arrives, so a
  /// theme whose values change each frame cannot grow the caches without end.
  /// The counters keep running: only [clearCache] resets them.
  static String _keyFor(String expanded, WindContext windContext) {
    if (_cachedThemes.add(windContext.themeId) &&
        _cachedThemes.length > WindContext.maxThemes) {
      _clearEntries();
      _cachedThemes.add(windContext.themeId);
    }

    return windContext.cacheKey(expanded);
  }

  /// The entries behind [expandedClassName], over all themes, and the classes
  /// whose parser is known.
  @visibleForTesting
  static ({int expansions, int owners}) get memoSizes => (
    expansions: _expandedByTheme.values.fold(
      0,
      (int sum, Map<String, String> known) => sum + known.length,
    ),
    owners: _ownerByClass.length,
  );

  /// Number of entries currently held in the style cache.
  ///
  /// Useful for tests that verify cache-key behavior (e.g. that inline
  /// render-time props do not create extra cache entries).
  static int get cacheSize => _styleCache.length;

  /// Whether a class of [className], an alias included, follows a press: the
  /// widgets it is false for sit a press of their anchor out.
  @internal
  static bool readsPress(String? className, BuildContext context) {
    if (className == null) return false;
    if (WindClassFacts.of(className).mentionsActive) return true;

    final WindThemeData? theme = WindTheme.maybeDataOf(context);
    if (theme == null) return false;

    // The theme is asked once, so an app whose aliases name no `active:` pays
    // no expansion here.
    final bool aliased = _aliasesReadPress[theme.aliases] ??= theme
        .aliases
        .values
        .any((String classes) => classes.contains('active:'));

    return aliased &&
        WindClassFacts.of(expandedClassName(className, theme)).mentionsActive;
  }

  static final Expando<bool> _aliasesReadPress = Expando<bool>();

  /// Parses a className string into a [WindStyle] object.
  ///
  /// This is the main entry point for style parsing. It builds a [WindContext]
  /// from the current [BuildContext], generates a cache key, and either returns
  /// a cached result or delegates to [_parseAndCache].
  ///
  /// Parameters:
  /// - [className]: Space-separated utility classes (e.g., "bg-red-500 p-4 hover:bg-blue-500")
  /// - [context]: Flutter BuildContext for accessing theme and media queries
  /// - [baseStyle]: Optional starting style to merge with parsed styles
  /// - [states]: Optional custom states to activate (e.g., {'loading', 'selected'})
  ///
  /// The [states] parameter allows custom state prefixes beyond the built-in
  /// `hover`, `focus`, and `disabled`. For example, passing `{'loading'}` enables
  /// classes like `loading:opacity-50` to apply when that state is active.
  ///
  /// Example:
  /// ```dart
  /// final style = WindParser.parse(
  ///   "bg-white loading:bg-gray-100 loading:opacity-50",
  ///   context,
  ///   states: isLoading ? {'loading'} : null,
  /// );
  /// ```
  static WindStyle parse(
    String className,
    BuildContext context, {
    WindStyle? baseStyle,
    Set<String>? states,
  }) {
    final (:String expanded, :WindContext windContext) = _resolve(
      className,
      context,
      states: states,
    );

    // A parse on a base style stays out of the cache, so it takes no key: its
    // theme would push the cached ones out.
    if (baseStyle != null) {
      WindPerfCounters.recordCacheBypass();
      return _parseClasses(expanded, windContext, baseStyle);
    }

    final cacheKey = _keyFor(expanded, windContext);

    return _styleFor(expanded, windContext, cacheKey, null);
  }

  /// The className and the context every parse starts from.
  ///
  /// The aliases expand BEFORE the cache key is computed so the key reflects
  /// the resolved tokens: two themes whose alias maps differ for the same raw
  /// className produce distinct keys, and every W-widget plus WDynamic shares
  /// this central expansion. They expand before the context is built too, so a
  /// widget depends on a press or on the text size only when a class that
  /// follows it is really there, an aliased one included. Without aliases the
  /// expander returns its input, so the hot path is untouched.
  static ({String expanded, WindContext windContext}) _resolve(
    String className,
    BuildContext context, {
    Set<String>? states,
    bool blind = false,
  }) {
    final String expanded = expandedClassName(
      className,
      WindTheme.dataOf(context),
    );
    final WindClassFacts facts = WindClassFacts.of(expanded);

    return (
      expanded: expanded,
      windContext: WindContext.build(
        context,
        states: states,
        readsPress: !blind && facts.mentionsActive,
        readsTextScale: facts.mentionsLargeText,
      ),
    );
  }

  /// [parse] with [states] as the only active ones besides the text size,
  /// whatever an enclosing anchor holds: for an answer that must not change
  /// with a press or a hover.
  @internal
  static WindStyle parseBlind(
    String className,
    BuildContext context, {
    required Set<String> states,
    WindStyle? baseStyle,
  }) {
    final resolved = _resolve(className, context, blind: true);
    final String expanded = resolved.expanded;
    final WindContext windContext = resolved.windContext.withStates({
      ...states,
      if (resolved.windContext.isLargeText) 'large-text',
    });
    if (baseStyle != null) {
      WindPerfCounters.recordCacheBypass();
      return _parseClasses(expanded, windContext, baseStyle);
    }

    return _styleFor(
      expanded,
      windContext,
      _keyFor(expanded, windContext),
      null,
    );
  }

  /// [parse], plus the wrappers some state of [className] can emit: null
  /// when the className carries no state variant (`hover:`, `focus:`,
  /// `disabled:`, `active:` or a custom state such as `selected:`).
  ///
  /// A widget that composes wrappers from a parsed style emits every wrapper
  /// the shape flags at every state, so a state change never changes the
  /// depth of its tree and its children keep their `State` and their focus
  /// (see [WindStateShape]). The shape covers every combination of the
  /// className's states (see [_resolveShape]), parsed in this context's
  /// breakpoint, brightness and platform and blind to the states an
  /// enclosing anchor holds right now, so it does not change as they do.
  ///
  /// It rides on the parse: the context, the alias expansion and the key are
  /// built once, and a warm call adds one map lookup. A [baseStyle] is not
  /// parsed into the shape: a base field holds its wrapper in every
  /// state (a className can override its value, never remove it), so the
  /// className's shape joined with the base's own flags covers it. The
  /// parses a cold shape runs are bookkeeping for the widget's own parse, so
  /// they stay out of [WindPerfCounters].
  @internal
  static ({WindStyle style, WindStateShape? shape}) parseWithShape(
    String className,
    BuildContext context, {
    WindStyle? baseStyle,
    Set<String>? states,
  }) {
    final (:String expanded, :WindContext windContext) = _resolve(
      className,
      context,
      states: states,
    );

    final cacheKey = _keyFor(expanded, windContext);
    final WindStyle style = _styleFor(
      expanded,
      windContext,
      cacheKey,
      baseStyle,
    );

    WindStateShape shape =
        _shapeByKey[cacheKey] ?? _storeShape(expanded, windContext, cacheKey);
    if (identical(shape, _stateless)) return (style: style, shape: null);
    if (baseStyle != null) shape = shape.withBase(baseStyle);

    return (style: style, shape: shape);
  }

  /// The style for [cacheKey], from the cache unless [baseStyle] is given.
  static WindStyle _styleFor(
    String expanded,
    WindContext windContext,
    String cacheKey,
    WindStyle? baseStyle,
  ) {
    // Cache key is composed from windContext + className only; it does NOT
    // include baseStyle. Reading from or writing into the cache when a caller
    // supplies a non-null baseStyle would either return a stale entry computed
    // against a different baseStyle (or no baseStyle at all), or poison the
    // cache for subsequent default-flag callers. Bypass the cache entirely
    // when baseStyle is provided.
    if (baseStyle == null) {
      final WindStyle? cached = _styleCache[cacheKey];
      if (cached != null) {
        WindPerfCounters.recordCacheHit();
        return cached;
      }
    }

    return _parseAndCache(expanded, windContext, cacheKey, baseStyle);
  }

  /// Resolves the shape for [cacheKey] on a [_shapeByKey] miss and stores it.
  static WindStateShape _storeShape(
    String expanded,
    WindContext windContext,
    String cacheKey,
  ) {
    final WindStateShape shape =
        _resolveShape(expanded, windContext) ?? _stateless;

    // A screen className's key carries the window size: keep only the latest
    // size's entry, as `_parseAndCache` does for the styles.
    if (WindContext.readsScreenSize(expanded)) {
      final String sizeless = windContext.cacheKey(expanded, screenSize: false);
      final String? previous = _screenShapeKeys[sizeless];
      if (previous != null) _shapeByKey.remove(previous);
      _screenShapeKeys[sizeless] = cacheKey;
    }
    _shapeByKey[cacheKey] = shape;

    return shape;
  }

  /// The shape of [expanded] in [windContext], or null without a state.
  ///
  /// The tokens with no state prefix are the base; the rest group by their
  /// exact set of state prefixes (`hover:focus:ring-2` joins `focus:hover:`,
  /// never `focus:`). The shape is the union of the base parsed with no state
  /// and of the base plus each group parsed with that group's states on, so
  /// the parses grow with the distinct stacks rather than with every
  /// combination of states. It covers every combination: each flag reads
  /// whether a field is set, and a field's value in any combination is the
  /// one its last token wrote, which comes from the base or from one group
  /// and lands the same way in that group's parse. A `hidden` token is
  /// dropped: a hidden div builds no wrapper, and a hidden parse stops early.
  static WindStateShape? _resolveShape(
    String expanded,
    WindContext windContext,
  ) {
    if (!expanded.contains(':')) return null;

    return WindPerfCounters.untracked(() {
      // 1. The context with no state: an enclosing anchor's hover or focus
      //    must not leak into the base parse. The shape reads which wrappers
      //    exist, never a size, so one entry serves every window size.
      final String shapeKey = windContext
          .withStates(const {})
          .cacheKey(expanded, screenSize: false);
      final WindStateShape? cached = _shapeCache[shapeKey];
      if (cached != null) return identical(cached, _stateless) ? null : cached;

      // 2. Each token's stack of state prefixes, classified as
      //    `resolveClasses` classifies them; null for a base token.
      final List<String> tokens = [];
      final List<String?> stackOf = [];
      final Map<String, Set<String>> stacks = {};
      for (final String token in classTokens(expanded)) {
        final List<String> parts = token.split(':');
        if (parts.last == 'hidden') continue;
        final List<String> states = [
          for (final String prefix in parts.sublist(0, parts.length - 1))
            if (_isStatePrefix(prefix, windContext)) prefix,
        ]..sort();
        final String? stack = states.isEmpty ? null : states.join(':');
        if (stack != null) stacks[stack] = states.toSet();
        tokens.add(token);
        stackOf.add(stack);
      }
      if (stacks.isEmpty) {
        _shapeCache[shapeKey] = _stateless;
        return null;
      }

      // 3. The base alone, then the base with each group, in token order so
      //    the last token of a field still wins.
      String classesOf(String? stack) => [
        for (int i = 0; i < tokens.length; i++)
          if (stackOf[i] == null || stackOf[i] == stack) tokens[i],
      ].join(' ');
      final WindStateShape shape = WindStateShape.union([
        _parseForShape(classesOf(null), windContext.withStates(const {})),
        for (final MapEntry<String, Set<String>> stack in stacks.entries)
          _parseForShape(
            classesOf(stack.key),
            windContext.withStates(stack.value),
          ),
      ]);
      _shapeCache[shapeKey] = shape;

      return shape;
    });
  }

  /// Whether [resolveClasses] reads [prefix] as a state, built-in or custom,
  /// rather than from the context: the one rule both share, so the shape
  /// names exactly the prefixes a state can switch. The built-in states come
  /// first, so a screen named `focus` does not hide `focus:`; a platform,
  /// `mobile` or `tv` that the device is not is a custom state, as
  /// `states: {'mobile'}` makes it.
  ///
  /// `large-text` is a state too, one the system text size switches: the shape
  /// then holds its wrappers (padding, box, margin and so on) on both sides of
  /// the boundary, so switching one of those does not remount the children. A
  /// changed layout widget (`flex-row large-text:flex-col`) still does.
  static bool _isStatePrefix(String prefix, WindContext context) {
    if (prefix == 'hover' ||
        prefix == 'focus' ||
        prefix == 'active' ||
        prefix == 'disabled') {
      return true;
    }
    if (_matchesDevice(prefix, context) || prefix == 'dark') return false;

    return !context.theme.screens.containsKey(prefix);
  }

  /// Whether [prefix] names the device the app runs on.
  static bool _matchesDevice(String prefix, WindContext context) =>
      prefix == context.platform ||
      (prefix == 'mobile' && context.isMobile) ||
      (prefix == 'tv' && context.isTelevision);

  /// [classes] parsed in [windContext] for a shape, outside the style cache:
  /// a shape parse is never a style a widget draws.
  static WindStyle _parseForShape(String classes, WindContext windContext) {
    debugShapeParseCount++;

    return _parseClasses(classes, windContext, null);
  }

  /// [className] with [theme]'s aliases expanded exactly as [parse] expands
  /// them, an opacity modifier (`card/50`) on a colour alias included.
  ///
  /// For a widget that reads the className text itself, so what it sees is
  /// what the parsers will see; [onWarn] receives the expander's diagnostics.
  static String expandThemeAliases(
    String className,
    WindThemeData theme, {
    void Function(String message)? onWarn,
  }) {
    return expandAliases(
      className,
      theme.aliases,
      onWarn: onWarn,
      isColorClass: (bareClass) => _isColorClass(bareClass, theme),
    );
  }

  /// The colour-bearing families (background, text, border, ring, shadow, svg
  /// fill and stroke, gradient stops, text decoration) with their colour
  /// grammar: a named colour with an optional shade, or an arbitrary `[#hex]`
  /// of 3, 4, 6 or 8 digits.
  ///
  /// Keep this a superset of each family parser's own colour grammar: a colour
  /// the parser reads but this misses would silently lose its alias `/N`.
  static final RegExp _colorClassRegex = RegExp(
    r'^(?:bg|text|border|ring|shadow|fill|stroke|from|via|to|decoration)-'
    r'(?:(?<color>[a-zA-Z0-9]+)-?(?<shade>[0-9]*)'
    r'|\[#(?:[0-9a-fA-F]{3}|[0-9a-fA-F]{4}|[0-9a-fA-F]{6}|[0-9a-fA-F]{8})\])$',
  );

  /// Whether [bareClass], with its prefixes and own `/N` already stripped, is a
  /// colour the parsers would paint (`bg-red-500`, `text-[#fff]`) rather than a
  /// size, alignment or other token sharing the family prefix (`text-lg`).
  ///
  /// The alias expander asks this to decide which classes of an alias take the
  /// `/N` of `<alias>/<N>`. A colour name without a shade reads as shade 500,
  /// as the colour parsers do, and a `shadow-*` token naming a `theme.shadows`
  /// preset is that preset, as in `ShadowParser`, and a `ring-*` token naming a
  /// `theme.ringWidths` key is that width, as in `RingParser`, never a colour.
  static bool _isColorClass(String bareClass, WindThemeData theme) {
    final match = _colorClassRegex.firstMatch(bareClass);
    if (match == null) return false;

    final colorName = match.namedGroup('color');
    if (colorName == null) return true;

    if (bareClass.startsWith('shadow-') &&
        theme.shadows.containsKey(bareClass.substring('shadow-'.length))) {
      return false;
    }

    if (bareClass.startsWith('ring-') &&
        theme.ringWidths.containsKey(bareClass.substring('ring-'.length))) {
      return false;
    }

    final shadeText = match.namedGroup('shade')!;
    final shade = shadeText.isEmpty ? 500 : int.tryParse(shadeText);
    return shade != null && theme.isValidColor(colorName, shade: shade);
  }

  /// Emits a debug-only expander warning (cycle, depth cap, budget or an
  /// ignored opacity), deduped per session.
  ///
  /// Keyed by the offending [className] and the [message] so a repeated render
  /// of the same input logs once, while two different problems on one className
  /// both surface. The diagnostic comes from the alias expander.
  static void _warnAlias(String className, String message) {
    if (_warnedAliases.add('expand:$className:$message')) {
      debugPrint(message);
    }
  }

  /// Emits a debug-only warning for any alias key that shadows a built-in
  /// token, deduped per session.
  ///
  /// Gated behind `kDebugMode` at the call site, so release builds never run
  /// it. A key is marked only when it was warned about: another theme may define
  /// the token this one lacks.
  static void _warnOnShadowedAliases(WindThemeData theme) {
    final platformService = WindPlatformService();
    final windContext = WindContext(
      theme: theme,
      activeBreakpoint: 'base',
      screenWidth: 0,
      screenHeight: 0,
      platform: platformService.platform,
      isMobile: platformService.isMobile,
    );

    for (final MapEntry(:key, :value) in theme.aliases.entries) {
      if (_warnedAliases.contains('shadow:$key')) continue;
      if (_namesAThemeColor(key, value, theme)) continue;
      if (!_hidesToken(key, windContext)) continue;

      _warnedAliases.add('shadow:$key');
      debugPrint(
        "Wind alias '$key' shadows a built-in token; "
        'the built-in is now unreachable.',
      );
    }
  }

  /// Tokens that leave a style unchanged when parsed alone: they mean the
  /// default, or only cancel an earlier class.
  static const Set<String> _defaultTokens = {
    'block',
    'fixed',
    'sticky',
    'grow-0',
    'shrink-0',
    'flex-none',
    'border-none',
    'border-solid',
  };

  /// Whether [key] is a token by itself, which it is when it styles something.
  ///
  /// `canParse` alone does not say so: it matches the family prefix, and would
  /// call every semantic name (`bg-surface`, `text-fg`) a hidden token. A key
  /// with an arbitrary value (`border-[-1px]`) is no name a theme or Wind gives,
  /// and Flutter may assert on the value, so it is not parsed.
  static bool _hidesToken(String key, WindContext windContext) {
    if (key.contains('[')) return false;
    if (_defaultTokens.contains(key)) return true;

    final parser = _parserMap[_ownerOf(key)];
    if (parser == null) return false;

    final style = parser.parse(const WindStyle(), [key], windContext);

    // Any `font-<word>` parses as a family of that name; only the theme's own
    // families are tokens.
    final family = style.fontFamily;
    if (family != null && key == 'font-$family') {
      return windContext.theme.fontFamilies.containsKey(family);
    }

    // A shadow colour paints nothing until a second class adds a shadow.
    return style != WindStyle(shadowColor: style.shadowColor);
  }

  /// Whether [key] gives a colour of the theme its light and dark shades
  /// (`bg-primary: bg-primary-600 dark:bg-primary-400`).
  ///
  /// A design system does this on purpose, and Wind's own `primary` would make
  /// every one of them warn.
  static bool _namesAThemeColor(String key, String value, WindThemeData theme) {
    final int dash = key.indexOf('-');
    // The second check leaves out a shadow preset or ring width of that name.
    if (dash < 1 ||
        !theme.colors.containsKey(key.substring(dash + 1)) ||
        !_isColorClass(key, theme)) {
      return false;
    }

    final String prefix = key.substring(0, dash + 1);

    return classTokens(expandThemeAliases(value, theme)).any((token) {
      final String bareClass = token.split(':').last.split('/').first;

      return bareClass.startsWith(prefix) && _isColorClass(bareClass, theme);
    });
  }

  /// Internal method to parse and cache the style.
  /// Assumes the style is not already cached.
  /// Skips the cache write when [baseStyle] is provided (per-call style;
  /// cache slot is reserved for the default-flag path).
  static WindStyle _parseAndCache(
    String className,
    WindContext windContext,
    String cacheKey,
    WindStyle? baseStyle,
  ) {
    final WindStyle parsedStyle = _parseClasses(
      className,
      windContext,
      baseStyle,
    );

    // Only cache the default-flag result. When baseStyle is non-null, the
    // computed style is per-call and would pollute the cache for callers
    // using the default flow.
    //
    // This branch is also where the two non-hit outcomes part: a default-flag
    // parse is a MISS (it fills the slot it just failed to find), while a
    // baseStyle parse is a BYPASS that never looked at the cache at all and
    // will pay the same cost on every rebuild.
    if (baseStyle == null) {
      if (WindContext.readsScreenSize(className)) {
        // A window drag visits many sizes: keep the latest entry per size-less
        // key so a screen className never holds more than one slot.
        final sizelessKey = windContext.cacheKey(className, screenSize: false);
        final previousKey = _screenKeyedEntries[sizelessKey];
        if (previousKey != null) _styleCache.remove(previousKey);
        _screenKeyedEntries[sizelessKey] = cacheKey;
      }
      _styleCache[cacheKey] = parsedStyle;
      WindPerfCounters.recordCacheMiss();
    } else {
      WindPerfCounters.recordCacheBypass();
    }
    return parsedStyle;
  }

  /// [className] parsed in [windContext] onto [baseStyle], touching no cache.
  static WindStyle _parseClasses(
    String className,
    WindContext windContext,
    WindStyle? baseStyle,
  ) {
    final classesByProperty = findAndGroupClasses(className, windContext);
    WindStyle parsedStyle = baseStyle ?? const WindStyle();

    for (final entry in classesByProperty.entries) {
      final property = entry.key;
      final classes = entry.value;

      if (classes.isNotEmpty) {
        final parser = _parserMap[property];
        if (parser != null) {
          parsedStyle = parser.parse(parsedStyle, classes, windContext);

          // The parsed style is hidden, we can stop further parsing
          if (parsedStyle.isHidden) {
            break;
          }
        }
      }
    }

    // A grayscale class behind a prefix that is off reads as 0, so the widget
    // keeps the filter's place in the tree and a prefix that switches on, a
    // breakpoint and `dark:` included, does not remount the children.
    if (parsedStyle.grayscale == null && GrayscaleParser.isNamedIn(className)) {
      parsedStyle = parsedStyle.copyWith(grayscale: 0);
    }

    // The same for a backdrop filter, which the widget's wrapper holds.
    if (parsedStyle.backdropBlur == null &&
        parsedStyle.backdropSaturate == null &&
        BackdropParser.isNamedIn(className)) {
      parsedStyle = parsedStyle.copyWith(backdropBlur: 0);
    }

    return parsedStyle;
  }

  /// Groups classes by their designated parser using first-match-wins strategy.
  ///
  /// This method splits the className string, resolves prefixed classes through
  /// [resolveClasses], then assigns each class to the first parser that returns
  /// `true` from its `canParse()` method.
  ///
  /// The grouping process:
  /// 1. Split className by whitespace and remove empty strings
  /// 2. Resolve prefixes (responsive, state, dark, platform) via [resolveClasses]
  /// 3. For each resolved class, find the first parser that can handle it
  /// 4. Group classes by parser key for batch processing
  ///
  /// Example:
  /// ```dart
  /// // Input
  /// className: "bg-red-500 text-lg md:bg-blue-500 hover:text-white"
  ///
  /// // After prefix resolution (assuming md breakpoint and not hovering)
  /// resolvedClasses: ["bg-red-500", "text-lg", "bg-blue-500"]
  ///
  /// // Output grouping
  /// {
  ///   "background": ["bg-red-500", "bg-blue-500"],
  ///   "text": ["text-lg"]
  /// }
  /// ```
  static Map<String, List<String>> findAndGroupClasses(
    String? className,
    WindContext windContext,
  ) {
    final Map<String, List<String>> map = {};
    // Preserve duplicates (no .toSet()) so the parser's last-class-wins
    // contract holds for inputs like `top-8 top-4 top-8`, where the final
    // `top-8` must override the intermediate `top-4`. Deduping with a Set
    // would drop the trailing occurrence and pick `top-4` instead.
    final resolvedClasses = resolveClasses(
      classTokens(className ?? ''),
      windContext,
    );

    for (final cls in resolvedClasses) {
      final String owner = _ownerByClass[cls] ??= _ownerOf(cls);
      final bool claimed = owner.isNotEmpty;
      if (claimed) (map[owner] ??= []).add(cls);

      // An unclaimed class is still dropped (no parser owns it), but the
      // developer is told once per unique token so a typo does not silently
      // no-op forever. Tokens that are valid Wind vocabulary yet handled
      // outside the parser map (widget-consumed or deliberately inert) are
      // exempt so the warning stays aimed at genuine typos.
      if (!claimed && kDebugMode && !_knownUnparsedTokens.contains(cls)) {
        _warnUnknownToken(cls);
      }
    }

    return map;
  }

  /// The [_parserMap] key that claims each class, empty when none does. The
  /// answer depends on the class alone, and an app repeats its classes across
  /// classNames, so each is offered to the parsers once.
  static final Map<String, String> _ownerByClass = {};

  static String _ownerOf(String cls) {
    for (final entry in _parserMap.entries) {
      if (entry.value.canParse(cls)) return entry.key;
    }

    return '';
  }

  /// Emits a debug-only warning for a className no parser recognizes,
  /// deduped per unique token this session.
  ///
  /// The token is still dropped from output; this only surfaces the drop.
  static void _warnUnknownToken(String className) {
    if (!_warnedAliases.add('unknown:$className')) return;

    final weight = _shrinkFactorRegex.firstMatch(className)?.group(1);
    final hint = weight == null
        ? ''
        : ' Flutter has no shrink factor; for a share of the free space that '
              "a child may leave unused, write 'flex-loose-$weight' (a larger "
              'number is a larger share).';
    debugPrint("Wind: unknown className '$className' was ignored.$hint");
  }

  /// Tailwind's `shrink-5` and `shrink-[5]`.
  static final RegExp _shrinkFactorRegex = RegExp(
    r'^shrink-\[?([1-9][0-9]*)\]?$',
  );

  /// Resolves prefixed classes based on the current [WindContext].
  ///
  /// This method filters classes by evaluating their prefixes against the active
  /// context (breakpoint, states, theme brightness, platform, television, text size). Only classes whose
  /// prefixes match the current context are returned, with prefixes stripped.
  ///
  /// ### Prefix Types and Resolution:
  ///
  /// **Responsive prefixes** (`sm:`, `md:`, `lg:`, `xl:`, `2xl:`):
  /// - Applied when current breakpoint matches or exceeds the prefix breakpoint
  /// - Example: `md:bg-blue-500` applies on 'md', 'lg', 'xl', '2xl' breakpoints
  ///
  /// **State prefixes** (`hover:`, `focus:`, `disabled:`, custom):
  /// - Applied when the state exists in [WindContext.activeStates]
  /// - Built-in: `hover`, `focus`, `disabled`
  /// - Custom: Any state passed via `states` parameter (e.g., `loading:`, `selected:`)
  ///
  /// **Dark mode prefix** (`dark:`):
  /// - Applied when [WindContext.theme.brightness] is `Brightness.dark`
  ///
  /// **Platform prefixes** (`ios:`, `android:`, `web:`, `mobile:`):
  /// - Applied when [WindContext.platform] or [WindContext.isMobile] matches
  ///
  /// **Television prefix** (`tv:`):
  /// - Applied when [WindContext.isTelevision] is true; stacks with the others
  ///   (`tv:focus:`, `tv:dark:`, `tv:lg:`)
  ///
  /// **Text size prefix** (`large-text:`):
  /// - Applied when [WindContext.isLargeText] is true: a state the system text
  ///   size switches on, which a caller can also pass itself
  ///
  /// ### Examples:
  ///
  /// ```dart
  /// // Input classes
  /// ["bg-red-500", "md:bg-blue-500", "hover:bg-green-500", "dark:bg-gray-900"]
  ///
  /// // Context: breakpoint='md', not hovering, light mode
  /// // Output: ["bg-red-500", "bg-blue-500"]
  ///
  /// // Context: breakpoint='md', hovering, dark mode
  /// // Output: ["bg-red-500", "bg-blue-500", "bg-green-500", "bg-gray-900"]
  /// ```
  ///
  /// Returns a list of unprefixed class names that apply to the current context.
  static List<String> resolveClasses(
    List<String>? classes,
    WindContext context,
  ) {
    if (classes == null || classes.isEmpty) {
      return [];
    }

    final List<String> applicableClasses = [];

    final activeBreakpoints = ['base'];
    if (context.activeBreakpoint != 'base') {
      bool breakpointReached = false;
      for (final entry in WindContext.sortedScreensOf(context.theme)) {
        if (breakpointReached) break;
        activeBreakpoints.add(entry.key);
        if (entry.key == context.activeBreakpoint) breakpointReached = true;
      }
    }

    for (final cls in classes) {
      if (!cls.contains(':')) {
        applicableClasses.add(cls);
        continue;
      }

      final parts = cls.split(':');
      final prefixes = parts.sublist(0, parts.length - 1);

      bool isActive = true;

      for (final prefix in prefixes) {
        if (_isStatePrefix(prefix, context)) {
          // A built-in or custom state: live only while it is active.
          if (!context.activeStates.contains(prefix)) isActive = false;
        } else if (_matchesDevice(prefix, context)) {
          // The platform, mobile or television matches, do nothing
        } else if (prefix == 'dark') {
          if (context.theme.brightness != Brightness.dark) isActive = false;
        } else if (!activeBreakpoints.contains(prefix)) {
          // A screen the window has not reached
          isActive = false;
        }
      }

      if (isActive) {
        applicableClasses.add(parts.last);
      }
    }

    return applicableClasses;
  }
}

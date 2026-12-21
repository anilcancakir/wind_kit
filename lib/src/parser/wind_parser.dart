import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/wind_theme.dart';
import '../theme/wind_theme_data.dart';
import '../utils/wind_perf_counters.dart';
import 'alias_expander.dart';
import 'parsers/animation_parser.dart';
import 'parsers/aspectratio_parser.dart';
import 'parsers/background_parser.dart';
import 'parsers/border_parser.dart';
import 'parsers/cursor_parser.dart';
import 'parsers/debug_parser.dart';
import 'parsers/flexbox_grid_parser.dart';
import 'parsers/margin_parser.dart';
import 'parsers/opacity_parser.dart';
import 'parsers/order_parser.dart';
import 'parsers/overflow_parser.dart';
import 'parsers/padding_parser.dart';
import 'parsers/position_parser.dart';
import 'parsers/ring_parser.dart';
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
/// 2. **Resolves:** Handles responsive (`md:`), state (`hover:`), dark (`dark:`), and platform (`ios:`) prefixes.
/// 3. **Groups:** Uses first-match-wins strategy to assign classes to appropriate parsers.
/// 4. **Caches:** Memoizes results using context-sensitive cache keys.
///
/// ### Cache Key Composition
///
/// Cache keys are generated from the [WindContext.cacheKey] method and include:
/// - `className` - The input utility string
/// - `activeBreakpoint` - Current responsive breakpoint ('base', 'sm', 'md', etc.)
/// - `brightness` - Theme brightness (light/dark mode)
/// - `platform` - Current platform ('ios', 'android', 'web', etc.)
/// - `television` - Whether the theme says the app runs on a television
/// - `activeStates` - Sorted list of active states ('hover', 'focus', custom states)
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

  /// Alias keys already warned about this session (debug-only).
  ///
  /// Both shadow warnings and cycle/cap warnings dedup through this set so a
  /// repeated render of the same offending className logs once, not per frame.
  static final Set<String> _warnedAliases = {};

  /// Shapes resolved by [stateShape], keyed as [_styleCache] is with no state.
  static final Map<String, WindStateShape> _shapeCache = {};

  /// Every prefix an expanded className names, keyed by that className.
  ///
  /// Theme-free, so one entry serves every theme; which of the prefixes are
  /// states depends on the theme's screens and is read per call.
  static final Map<String, Set<String>> _prefixCache = {};

  /// Prefixes [resolveClasses] answers from the context rather than from a
  /// state: brightness and the platform names `WindPlatformService.platform`
  /// reports. The theme's screens join them per call. `tv` is not among them:
  /// off a television it is a state an enclosing anchor can switch at run
  /// time, and on one it is always live, so treating it as a state costs
  /// nothing there.
  static const Set<String> _environmentPrefixes = {
    'dark',
    'mobile',
    'web',
    'ios',
    'android',
    'linux',
    'macos',
    'windows',
    'unknown',
  };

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
  /// Use this when theme data changes or during testing to force
  /// re-parsing of all cached styles. The cache is automatically
  /// invalidated per unique context, so manual clearing is rarely needed.
  static void clearCache() {
    _styleCache.clear();
    _screenKeyedEntries.clear();
    _shapeCache.clear();
    _prefixCache.clear();
    _warnedAliases.clear();
    // The counters describe this cache's behaviour, so they only mean anything
    // against the cache they were measured on. Resetting here, rather than at
    // each call site, is also what keeps the counters out of every existing
    // test: the whole suite already calls clearCache() in setUp, and a count
    // that outlived the clear would leak into the next test in the file.
    WindPerfCounters.reset();
  }

  /// Number of entries currently held in the style cache.
  ///
  /// Useful for tests that verify cache-key behavior (e.g. that inline
  /// render-time props do not create extra cache entries).
  static int get cacheSize => _styleCache.length;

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
    final windContext = WindContext.build(context, states: states);

    // Expand user-defined aliases BEFORE the cache key is computed so the key
    // reflects the resolved tokens: two themes whose alias maps differ for the
    // same raw className produce distinct keys, and every W-widget plus
    // WDynamic shares this central expansion. The expander returns the input
    // unchanged when no aliases are configured, so the hot path is untouched.
    final expanded = expandThemeAliases(
      className,
      windContext.theme,
      // The pure expander stays Flutter-free; the kDebugMode gate and the
      // warn-once dedup live here, in the caller.
      onWarn: kDebugMode ? (message) => _warnAlias(className, message) : null,
    );

    if (kDebugMode) {
      _warnOnShadowedAliases(windContext.theme.aliases);
    }

    final cacheKey = windContext.cacheKey(expanded);

    // Cache key is composed from windContext + className only; it does NOT
    // include baseStyle. Reading from or writing into the cache when a caller
    // supplies a non-null baseStyle would either return a stale entry computed
    // against a different baseStyle (or no baseStyle at all), or poison the
    // cache for subsequent default-flag callers. Bypass the cache entirely
    // when baseStyle is provided.
    if (baseStyle == null && _styleCache.containsKey(cacheKey)) {
      WindPerfCounters.recordCacheHit();
      return _styleCache[cacheKey]!;
    }

    return _parseAndCache(expanded, windContext, cacheKey, baseStyle);
  }

  /// The wrappers some state of [className] can emit, or null when the
  /// className carries no state variant (`hover:`, `focus:`, `disabled:`,
  /// `active:` or a custom state such as `selected:`).
  ///
  /// A widget that composes wrappers from a parsed style emits every wrapper
  /// the shape flags at every state, so a state change never changes the
  /// depth of its tree and its children keep their `State` and their focus
  /// (see [WindStateShape]). The shape is the union of the styles the
  /// className takes in every combination of its states (see
  /// [_stateCombinations]), parsed in this context's breakpoint, brightness
  /// and platform and blind to the states an enclosing anchor holds right
  /// now, so it does not change as they do. It is cached beside the styles
  /// unless [baseStyle] is given or the className reads the screen size.
  ///
  /// The parses it runs are bookkeeping for the widget's own parse, so they
  /// stay out of [WindPerfCounters].
  @internal
  static WindStateShape? stateShape(
    String className,
    BuildContext context, {
    WindStyle? baseStyle,
  }) {
    // 1. Most classNames name no state; tell them apart without a context.
    final WindThemeData theme = WindTheme.dataOf(context);
    final String expanded = expandThemeAliases(className, theme);
    final Set<String> states = _statesNamed(expanded, theme);
    if (states.isEmpty) return null;

    return WindPerfCounters.untracked(() {
      // 2. The context with no state at all: an enclosing anchor's hover or
      //    focus must not leak into the stateless member of the union.
      final WindContext live = WindContext.build(context);
      WindContext withStates(Set<String> active) => WindContext(
        theme: live.theme,
        activeBreakpoint: live.activeBreakpoint,
        screenWidth: live.screenWidth,
        screenHeight: live.screenHeight,
        platform: live.platform,
        isMobile: live.isMobile,
        activeStates: active,
      );
      final WindContext bare = withStates(const {});
      final bool cacheable =
          baseStyle == null && !WindContext.readsScreenSize(expanded);
      final String shapeKey = bare.cacheKey(expanded);
      if (cacheable) {
        final WindStateShape? cached = _shapeCache[shapeKey];
        if (cached != null) return cached;
      }

      // 3. The union over every combination of the states the className
      //    names, so a stacked prefix (`hover:focus:ring-2`) counts however
      //    another state hides the div.
      final WindStateShape shape = WindStateShape.union([
        for (final Set<String> active in _stateCombinations(
          states,
          (Set<String> active) =>
              _parseIn(expanded, withStates(active), baseStyle).isHidden,
        ))
          _parseIn(expanded, withStates(active), baseStyle),
      ]);
      if (cacheable) _shapeCache[shapeKey] = shape;

      return shape;
    });
  }

  /// The most states [_stateCombinations] takes every combination of.
  static const int _exhaustiveStateLimit = 5;

  /// The state sets [stateShape] parses a className in.
  ///
  /// Every subset of [states] up to [_exhaustiveStateLimit] of them (32
  /// parses, each cached). Past that, no state, each state alone, each pair,
  /// and every state on except those that [hides] on their own: a hidden
  /// parse stops early and would drop the wrappers its stacked prefixes add.
  static List<Set<String>> _stateCombinations(
    Set<String> states,
    bool Function(Set<String> active) hides,
  ) {
    final List<String> names = states.toList();
    if (names.length <= _exhaustiveStateLimit) {
      return [
        for (int mask = 0; mask < 1 << names.length; mask++)
          {
            for (int bit = 0; bit < names.length; bit++)
              if (mask & (1 << bit) != 0) names[bit],
          },
      ];
    }

    return [
      const <String>{},
      for (int first = 0; first < names.length; first++) ...[
        {names[first]},
        for (int second = first + 1; second < names.length; second++)
          {names[first], names[second]},
      ],
      {
        for (final String state in names)
          if (!hides({state})) state,
      },
    ];
  }

  /// The prefixes of [expanded] that [resolveClasses] reads as states.
  static Set<String> _statesNamed(String expanded, WindThemeData theme) {
    if (!expanded.contains(':')) return const {};

    final Set<String> prefixes = _prefixCache.putIfAbsent(expanded, () {
      final Set<String> found = {};
      for (final String token in expanded.split(RegExp(r'\s+'))) {
        final List<String> parts = token.split(':');
        found.addAll(parts.sublist(0, parts.length - 1));
      }

      return found;
    });

    return {
      for (final String prefix in prefixes)
        if (!_environmentPrefixes.contains(prefix) &&
            !theme.screens.containsKey(prefix))
          prefix,
    };
  }

  /// [expanded] parsed in [windContext], through the style cache unless
  /// [baseStyle] is given, as [parse] does.
  static WindStyle _parseIn(
    String expanded,
    WindContext windContext,
    WindStyle? baseStyle,
  ) {
    final String cacheKey = windContext.cacheKey(expanded);
    final WindStyle? cached = baseStyle == null ? _styleCache[cacheKey] : null;

    return cached ?? _parseAndCache(expanded, windContext, cacheKey, baseStyle);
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
  /// An alias whose key a real parser would `canParse` makes that built-in
  /// token unreachable, so the developer is told once. This walks the alias map
  /// against every parser and is gated behind `kDebugMode` at the call site, so
  /// release builds never run it.
  static void _warnOnShadowedAliases(Map<String, String> aliases) {
    for (final key in aliases.keys) {
      if (!_warnedAliases.add('shadow:$key')) continue;

      final shadowsBuiltIn = _parserMap.values.any(
        (parser) => parser.canParse(key),
      );
      if (shadowsBuiltIn) {
        debugPrint(
          "Wind alias '$key' shadows a built-in token; "
          'the built-in is now unreachable.',
        );
      }
    }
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
    final classes =
        className?.split(RegExp(r'\s+')).where((s) => s.isNotEmpty).toList() ??
        <String>[];
    final resolvedClasses = resolveClasses(classes, windContext);

    for (final cls in resolvedClasses) {
      bool claimed = false;
      for (final entry in _parserMap.entries) {
        final checkClass = cls.contains(':') ? cls.split(':').last : cls;
        if (entry.value.canParse(checkClass)) {
          map.putIfAbsent(entry.key, () => []).add(cls);
          claimed = true;
          break;
        }
      }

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

  /// Emits a debug-only warning for a className no parser recognizes,
  /// deduped per unique token this session.
  ///
  /// The token is still dropped from output; this only surfaces the drop.
  static void _warnUnknownToken(String className) {
    if (_warnedAliases.add('unknown:$className')) {
      debugPrint("Wind: unknown className '$className' was ignored.");
    }
  }

  /// Resolves prefixed classes based on the current [WindContext].
  ///
  /// This method filters classes by evaluating their prefixes against the active
  /// context (breakpoint, states, theme brightness, platform, television). Only classes whose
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
      final sortedScreens = context.theme.screens.entries.toList()
        ..sort((a, b) => a.value.compareTo(b.value));

      for (final entry in sortedScreens) {
        if (breakpointReached) break;
        activeBreakpoints.add(entry.key);
        if (entry.key == context.activeBreakpoint) breakpointReached = true;
      }
    }

    for (final cls in classes) {
      final parts = cls.split(':');
      final prefixes = parts.length > 1
          ? parts.sublist(0, parts.length - 1)
          : <String>[];

      bool isActive = true;

      for (final prefix in prefixes) {
        // State prefixes (hover, focus, disabled, + custom)
        // All states are now in activeStates set
        if (prefix == 'hover' || prefix == 'focus' || prefix == 'disabled') {
          if (!context.activeStates.contains(prefix)) isActive = false;
        } else if (prefix == context.platform) {
          // platform matches, do nothing
        } else if (prefix == 'mobile' && context.isMobile) {
          // mobile matches, do nothing
        } else if (prefix == 'tv' && context.isTelevision) {
          // television matches, do nothing
        } else if (prefix == 'dark') {
          if (context.theme.brightness != Brightness.dark) isActive = false;
        } else if (context.theme.screens.containsKey(prefix)) {
          if (!activeBreakpoints.contains(prefix)) {
            isActive = false;
          }
        } else if (context.activeStates.contains(prefix)) {
          // Custom state is active, do nothing
        } else {
          // Unknown prefix -> not active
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

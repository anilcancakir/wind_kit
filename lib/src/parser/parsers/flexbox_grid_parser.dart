import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../wind_context.dart';
import '../wind_style.dart';
import 'wind_parser_interface.dart';

/// **Layout Parser (Flex & Grid)**
///
/// Handles Flexbox and Grid layout properties. This parser is responsible for
/// translating utility classes into [WindStyle] properties that affect how
/// [WDiv] and other layout-aware widgets arrange their children.
///
/// ### Supported Utility Classes:
/// - **Display:** `flex`, `grid`, `wrap` (also aliased from `flex-wrap`), `block`, `hidden`
/// - **Direction:** `flex-row`, `flex-col`
/// - **Tight Row:** `flex-stack-tight`, `flex-stack-tight-start`: a two-child row moves the second under a squeezed first
/// - **Justify Content:** `justify-start`, `justify-end`, `justify-center`, `justify-between`, `justify-around`, `justify-evenly`
/// - **Align Items:** `items-start`, `items-end`, `items-center`, `items-baseline`, `items-stretch`
/// - **Align Content (Wrap only):** `align-content-start`, `align-content-end`, `align-content-center`, `align-content-between`, `align-content-around`, `align-content-evenly`, `align-content-stretch`
/// - **Gap & Spacing:** `gap-*`, `gap-x-*`, `gap-y-*`, `space-x-*`, `space-y-*` (Supports theme values and arbitrary `-[...]`)
/// - **Overlap:** `-space-x-*`, `-space-y-*` set a negative gap, which a flex and a block draw as each child over the one before it; a wrap or a grid drops them
/// - **Flex:** `flex-*` (numeric), `flex-1`, `flex-grow`, `grow`, `grow-0`, `flex-auto`, `flex-initial`, `flex-none`
/// - **Flex Basis:** `basis-1/2`, `basis-1/3`, `basis-1/4`, `basis-full`, `basis-[Npx]` (approximates CSS `flex-basis`: initial MAIN-axis size, ignores grow/shrink interplay)
/// - **Loose Flex:** `flex-loose-*` (numeric): a share of that weight the child may leave partly unused
/// - **Flex Sizing:** `shrink`, `shrink-0`, `flex-shrink`
/// - **Align Self:** `align-self-start`, `align-self-end`, `align-self-center`, `align-self-stretch`, `align-self-auto`
///   plus the Tailwind shorthand `self-start`, `self-end`, `self-center`, `self-stretch`, `self-auto`
/// - **Justify / Place Self:** `justify-self-*` and `place-self-*` with the same five values
/// - **Place Items:** `place-items-start`, `place-items-center`, `place-items-end`
/// - **Grid:** `grid-cols-*` (numeric values only), `col-span-N`, `col-span-full`
/// - **Axis Size:** `axis-min`, `axis-max` (Custom Wind utilities)
///
/// ### Prefixes:
/// Prefixes such as `md:`, `hover:`, `dark:`, and `ios:` are resolved by the core parser
/// before classes reach this parser.
///
/// Returns a [WindStyle] affecting layout properties like `mainAxisAlignment`, `crossAxisAlignment`, etc.
class FlexboxGridParser implements WindParserInterface {
  const FlexboxGridParser();

  /// Whether the `flex-wrap` -> `wrap` alias hint has already been printed
  /// this session (debug-only, dedup to one line regardless of how many
  /// `flex-wrap` occurrences are parsed).
  static bool _warnedFlexWrapAlias = false;

  /// Emits a one-time debug hint pointing callers at the canonical `wrap`
  /// token, mirroring the `_warnedAliases` dedup pattern in `WindParser`.
  static void _warnFlexWrapAlias() {
    if (_warnedFlexWrapAlias) return;
    _warnedFlexWrapAlias = true;
    debugPrint(
      "Wind: 'flex-wrap' is aliased to 'wrap'; prefer 'wrap' directly.",
    );
  }

  /// The negative space classes already hinted about this session.
  static final Set<String> _warnedOverlaps = {};

  static void _warnOverlap(String className) {
    if (!_warnedOverlaps.add(className)) return;
    debugPrint(
      "Wind: '$className' does nothing in a wrap or a grid and was ignored.",
    );
  }

  /// Resets the one-time debug hints (test-only).
  ///
  /// Mirrors `WindParser.clearCache()` resetting `_warnedAliases`, so a test
  /// asserting the hint fires is not order-dependent on earlier tests that
  /// already parsed `flex-wrap`.
  @visibleForTesting
  static void resetWarnings() {
    _warnedFlexWrapAlias = false;
    _warnedOverlaps.clear();
  }

  /// Matches theme-based gap classes (e.g., `gap-4`, `gap-x-2`, `gap-y-1/2`)
  /// Also matches space-x and space-y as aliases (Tailwind's margin-based spacing)
  static final RegExp _themeGapRegex = RegExp(
    r'^(?<root>gap|gap-x|gap-y|space-x|space-y)-(?<value>[a-zA-Z0-9./]+)$',
  );

  /// Matches arbitrary gap classes (e.g., `gap-[10px]`)
  static final RegExp _arbitraryGapRegex = RegExp(
    r'^(?<root>gap|gap-x|gap-y|space-x|space-y)-\[(?<value>[0-9.]+(?:px)?)\]$',
  );

  /// Matches the negative space classes (e.g., `-space-x-2`,
  /// `-space-y-[6px]`). Tailwind has no negative `gap-*`, so neither is there.
  static final RegExp _negativeSpaceRegex = RegExp(
    r'^-space-(?<axis>[xy])-(?:\[(?<arbitrary>[0-9.]+)(?:px)?\]|(?<value>[a-zA-Z0-9./]+))$',
  );

  /// Matches theme-based flex classes (e.g., `flex-1`, `flex-2`)
  static final RegExp _flexValueRegex = RegExp(r'^flex-(?<value>[0-9]+)$');

  /// Matches weighted loose shares (e.g., `flex-loose-5`)
  static final RegExp _flexLooseRegex = RegExp(
    r'^flex-loose-(?<value>[0-9]+)$',
  );

  /// Whether [token] sets a display that shows a `hidden` element again.
  static bool isDisplay(String token) =>
      _displayMap.containsKey(token) || token == 'flex-wrap';

  /// The weight a `flex-loose-N` class carries, or null for any other class.
  ///
  /// `WindClassFacts` asks this too: a class the parser turns into a `Flexible`
  /// must count there as one, or a parent wraps the child a second time.
  static int? looseWeight(String className) {
    final match = _flexLooseRegex.firstMatch(className);

    return match == null ? null : int.tryParse(match.namedGroup('value')!);
  }

  /// Matches theme-based grid-cols classes (e.g., `grid-cols-3`)
  static final RegExp _gridColsRegex = RegExp(r'^grid-cols-(?<value>[0-9]+)$');

  /// Matches grid column span classes (e.g., `col-span-2`, `col-span-full`)
  static final RegExp _gridColSpanRegex = RegExp(
    r'^col-span-(?<value>[0-9]+|full)$',
  );

  /// Matches fractional / full flex-basis classes (e.g., `basis-1/2`,
  /// `basis-1/3`, `basis-full`). The value is the MAIN-axis basis factor.
  static final RegExp _basisFactorRegex = RegExp(
    r'^basis-(?<value>[0-9]+/[0-9]+|full)$',
  );

  /// Matches arbitrary fixed flex-basis classes (e.g., `basis-[120px]`). The
  /// value is a fixed MAIN-axis size in logical pixels.
  static final RegExp _basisArbitraryRegex = RegExp(
    r'^basis-\[(?<value>[0-9.]+)(?:px)?\]$',
  );

  // --- Static Lookup Maps (for performance) ---

  /// Maps display classes to `WindDisplayType`
  static const _displayMap = <String, WindDisplayType>{
    'flex': WindDisplayType.flex,
    'grid': WindDisplayType.grid,
    'wrap': WindDisplayType.wrap,
    'block': WindDisplayType.block,
  };

  /// Maps flex-direction classes to `Axis`. The `-reverse` variants set the
  /// same axis but also flip the main-axis order via `flexReverse`.
  static const _directionMap = <String, Axis>{
    'flex-row': Axis.horizontal,
    'flex-col': Axis.vertical,
    'flex-row-reverse': Axis.horizontal,
    'flex-col-reverse': Axis.vertical,
  };

  /// Classes that flip the flex main-axis direction.
  static const _reverseDirections = <String>{
    'flex-row-reverse',
    'flex-col-reverse',
  };

  /// Maps the tight-row classes to where the second child stands once moved.
  static const _tightStackMap = <String, WindTightStack>{
    'flex-stack-tight': WindTightStack.end,
    'flex-stack-tight-start': WindTightStack.start,
  };

  /// Maps justify-content classes to `MainAxisAlignment`
  static const _justifyMap = <String, MainAxisAlignment>{
    'justify-start': MainAxisAlignment.start,
    'justify-end': MainAxisAlignment.end,
    'justify-center': MainAxisAlignment.center,
    'justify-between': MainAxisAlignment.spaceBetween,
    'justify-around': MainAxisAlignment.spaceAround,
    'justify-evenly': MainAxisAlignment.spaceEvenly,
  };

  /// Maps align-items classes to `CrossAxisAlignment`
  static const _itemsMap = <String, CrossAxisAlignment>{
    'items-start': CrossAxisAlignment.start,
    'items-end': CrossAxisAlignment.end,
    'items-center': CrossAxisAlignment.center,
    'items-baseline': CrossAxisAlignment.baseline,
    'items-stretch': CrossAxisAlignment.stretch,
  };

  /// Maps align-content classes (for `Wrap` only) to `WrapAlignment`
  static const _contentMap = <String, WrapAlignment>{
    'align-content-start': WrapAlignment.start,
    'align-content-end': WrapAlignment.end,
    'align-content-center': WrapAlignment.center,
    'align-content-between': WrapAlignment.spaceBetween,
    'align-content-around': WrapAlignment.spaceAround,
    'align-content-evenly': WrapAlignment.spaceEvenly,
    'align-content-stretch': WrapAlignment.start, // (Flutter's best equivalent)
  };

  /// Maps custom axis-size classes to `MainAxisSize`
  static const _mainAxisSizeMap = <String, MainAxisSize>{
    'axis-min': MainAxisSize.min,
    'axis-max': MainAxisSize.max,
  };

  /// Maps flex child properties to `int`
  static const _flexMap = <String, int>{
    'flex-1': 1,
    'flex-grow': 1, // 'flex-grow' is treated as flex: 1
    'grow': 1, // Tailwind `grow` is the shorthand for `flex-grow` (flex: 1)
  };

  /// Maps flex child properties to `FlexFit`
  static const _flexFitMap = <String, FlexFit>{
    'shrink': FlexFit.loose, // flex-shrink: 1 (can shrink)
    // `shrink-0` and `flex-none` are intentionally absent: they must NOT set a
    // flexFit. A non-null flexFit makes the widget self-wrap in
    // `Flexible(fit: ...)`, which would force a fill (the opposite of a
    // no-shrink token) and assert outside a Flex. CSS `flex-none` is
    // `flex: 0 0 auto` (no grow AND no shrink), so it shares the no-shrink
    // path with `shrink-0`: the "keep intrinsic size, do not shrink" behavior
    // is delivered by `WDiv._hasShrinkZero`, which reads the className and
    // skips the wrap.
    'flex-auto': FlexFit.loose,
    'flex-initial': FlexFit.loose,
    'flex-shrink': FlexFit.loose,
  };

  /// The self-placement families and the axes each one sets: `cross` is
  /// [WindStyle.alignSelf], `inline` [WindStyle.justifySelf].
  static const _selfPlacementPrefixes = <String, ({bool cross, bool inline})>{
    'align-self-': (cross: true, inline: false),
    'self-': (cross: true, inline: false),
    'justify-self-': (cross: false, inline: true),
    'place-self-': (cross: true, inline: true),
  };

  /// The values a self-placement class takes.
  static const _selfPlacements = <String, WindSelfPlacement>{
    'start': WindSelfPlacement.start,
    'center': WindSelfPlacement.center,
    'end': WindSelfPlacement.end,
    'stretch': WindSelfPlacement.stretch,
    'auto': WindSelfPlacement.auto,
  };

  /// Maps place-items classes to where the content of the box sits.
  static const _placeItemsMap = <String, AlignmentGeometry>{
    'place-items-start': AlignmentDirectional.topStart,
    'place-items-center': AlignmentDirectional.center,
    'place-items-end': AlignmentDirectional.bottomEnd,
  };

  /// Parses flexbox and grid related classes and returns updated WindStyle
  ///
  /// This method iterates the list of *active, prefix-less* classes in reverse
  /// to apply the "Last Class Wins" rule for each distinct property.
  @override
  WindStyle parse(
    WindStyle styles,
    List<String>? classes,
    WindContext context,
  ) {
    if (classes == null) return styles;

    final theme = context.theme;

    // "Last Class Wins" (reverse iteration) requires us to track
    // which values have been set.

    // A wrap and a grid place their children themselves and cannot overlap
    // them, so the display is read before any space class is.
    final String? display = classes.reversed.where(isDisplay).firstOrNull;
    final WindDisplayType? resolvedDisplay = display == null
        ? styles.displayType
        : _displayMap[display] ?? WindDisplayType.wrap;
    final bool overlaps =
        resolvedDisplay != WindDisplayType.wrap &&
        resolvedDisplay != WindDisplayType.grid;
    WindDisplayType? displayType;
    Axis? flexDirection;
    bool? flexReverse;
    WindTightStack? tightStack;
    MainAxisAlignment? mainAxisAlignment;
    CrossAxisAlignment? crossAxisAlignment;
    WrapAlignment? runAlignment;
    double? gapX;
    double? gapY;
    MainAxisSize? mainAxisSize;
    int? flex;
    FlexFit? flexFit;
    int? flexLooseWeight;
    // The flex/flexFit slots can win last-class-wins with a NULL (intrinsic)
    // value via no-grow/no-shrink tokens (`grow-0`, `shrink-0`, `flex-none`),
    // so a plain `flex == null` guard cannot tell "unset" from "explicitly
    // reset". Track resolution separately.
    bool flexResolved = false;
    bool flexFitResolved = false;
    double? basisFactor;
    double? basisSize;
    WindSelfPlacement? crossPlacement;
    WindSelfPlacement? inlinePlacement;
    AlignmentGeometry? contentAlignment;
    TextBaseline? textBaseline;
    int? gridCols;
    int? gridColSpan;
    bool? isHidden;
    // Track if visibility has been determined by a later class
    bool visibilitySet = false;

    for (var i = classes.length - 1; i >= 0; i--) {
      final className = classes[i];

      // 0. Hidden check
      if (className == 'hidden') {
        if (!visibilitySet) {
          isHidden = true;
          visibilitySet = true;
        }
        continue;
      }

      // 1. Static Map Lookups (Fastest)
      if (displayType == null && _displayMap.containsKey(className)) {
        displayType = _displayMap[className];
        if (!visibilitySet) {
          isHidden = false;
          visibilitySet = true;
        }
      } else if (displayType == null && className == 'flex-wrap') {
        // Tailwind's `flex-wrap` sets `flex-wrap: wrap` on an existing flex
        // container; wind has no separate wrap-property slot from `display`,
        // so it is aliased directly to `WindDisplayType.wrap` (wind's
        // dedicated wrap-display token). This is an ADDED alias, not a
        // replacement: `wrap` keeps its own meaning and behavior.
        displayType = WindDisplayType.wrap;
        if (!visibilitySet) {
          isHidden = false;
          visibilitySet = true;
        }
        if (kDebugMode) {
          _warnFlexWrapAlias();
        }
      } else if (flexDirection == null &&
          _directionMap.containsKey(className)) {
        flexDirection = _directionMap[className];
        flexReverse ??= _reverseDirections.contains(className);
      } else if (tightStack == null && _tightStackMap.containsKey(className)) {
        tightStack = _tightStackMap[className];
      } else if (mainAxisAlignment == null &&
          _justifyMap.containsKey(className)) {
        mainAxisAlignment = _justifyMap[className];
      } else if (crossAxisAlignment == null &&
          _itemsMap.containsKey(className)) {
        crossAxisAlignment = _itemsMap[className];
        // Flutter requires textBaseline when using CrossAxisAlignment.baseline
        if (crossAxisAlignment == CrossAxisAlignment.baseline) {
          textBaseline = TextBaseline.alphabetic;
        }
      } else if (runAlignment == null && _contentMap.containsKey(className)) {
        runAlignment = _contentMap[className];
      } else if (mainAxisSize == null &&
          _mainAxisSizeMap.containsKey(className)) {
        mainAxisSize = _mainAxisSizeMap[className];
      } else if ((!flexResolved || !flexFitResolved) &&
          (className == 'grow-0' ||
              className == 'shrink-0' ||
              className == 'flex-none')) {
        // No-grow / no-shrink tokens take part in last-class-wins by CLAIMING
        // the relevant flex slot with a null (intrinsic) value, so an earlier
        // `grow`/`flex-grow`/`flex-N` or `shrink`/`flex-auto` cannot re-enable
        // an Expanded/Flexible wrap. CSS mapping: `grow-0` = flex-grow:0,
        // `shrink-0` = flex-shrink:0, `flex-none` = flex:0 0 auto (both).
        if (className == 'grow-0' || className == 'flex-none') {
          flexResolved = true;
        }
        if (className == 'shrink-0' || className == 'flex-none') {
          flexFitResolved = true;
        }
      } else if (!flexResolved && _flexMap.containsKey(className)) {
        flex = _flexMap[className];
        flexResolved = true;
      } else if (!flexFitResolved && _flexFitMap.containsKey(className)) {
        flexFit = _flexFitMap[className];
        flexLooseWeight = 1;
        flexFitResolved = true;
      } else if (looseWeight(className) case final int weight) {
        if (!flexFitResolved) {
          flexFit = FlexFit.loose;
          flexLooseWeight = weight;
          flexFitResolved = true;
        }
        // Claims the tight slot too, or an earlier `flex-1` would win over it.
        flexResolved = true;
      } else if (_selfPlacement(className) case (
        final ({bool cross, bool inline}) axes,
        final WindSelfPlacement placement,
      )) {
        if (axes.cross) crossPlacement ??= placement;
        if (axes.inline) inlinePlacement ??= placement;
      } else if (contentAlignment == null &&
          _placeItemsMap.containsKey(className)) {
        contentAlignment = _placeItemsMap[className];
      } else {
        // No match or skipped.
      }
      // 2. RegEx Lookups (Slower)
      // `-space-x-*`, `-space-y-*`
      final negative = className.startsWith('-')
          ? _negativeSpaceRegex.firstMatch(className)
          : null;
      if (negative != null) {
        final String? arbitrary = negative.namedGroup('arbitrary');
        final double? value = arbitrary != null
            ? double.tryParse(arbitrary)
            : theme.tryGetSpacing(negative.namedGroup('value')!);
        if (value == null) continue;
        if (!overlaps) {
          if (kDebugMode) _warnOverlap(className);
        } else if (negative.namedGroup('axis') == 'x') {
          gapX ??= -value;
        } else {
          gapY ??= -value;
        }
        continue;
      }
      // `gap-` (Theme or Arbitrary)
      if (gapX == null || gapY == null) {
        double? value;
        String? root;

        final arbitraryMatch = _arbitraryGapRegex.firstMatch(className);
        if (arbitraryMatch != null) {
          root = arbitraryMatch.namedGroup('root')!;
          value = double.tryParse(
            arbitraryMatch.namedGroup('value')!.replaceAll('px', ''),
          );
        } else {
          final match = _themeGapRegex.firstMatch(className);
          if (match != null) {
            root = match.namedGroup('root')!;
            // Use `tryGetSpacing` so an unknown token (e.g. `gap-x-blue`)
            // is dropped by the null-guard below rather than throwing.
            value = theme.tryGetSpacing(match.namedGroup('value')!);
          }
        }

        if (value != null && root != null) {
          if (root == 'gap') {
            gapX ??= value;
            gapY ??= value;
          } else if (root == 'gap-x' || root == 'space-x') {
            gapX ??= value;
          } else if (root == 'gap-y' || root == 'space-y') {
            gapY ??= value;
          }
        }
      }
      // `flex-2`, `flex-3` etc.
      if (!flexResolved) {
        final match = _flexValueRegex.firstMatch(className);
        if (match != null) {
          flex = int.tryParse(match.namedGroup('value')!);
          flexResolved = true;
        }
      }
      // `grid-cols-3`, `grid-cols-6` etc.
      if (gridCols == null) {
        final match = _gridColsRegex.firstMatch(className);
        if (match != null) {
          gridCols = int.tryParse(match.namedGroup('value')!);
        } else {}
      }
      // `col-span-2`, `col-span-full`; the grid clamps the value to 1..cols.
      if (gridColSpan == null) {
        final match = _gridColSpanRegex.firstMatch(className);
        if (match != null) {
          final value = match.namedGroup('value')!;
          gridColSpan = value == 'full'
              ? WindStyle.gridColSpanFull
              : int.tryParse(value);
        }
      }
      // `basis-1/2`, `basis-full` (fractional) and `basis-[120px]` (fixed).
      // Arbitrary precedes the theme/fraction form per the parser convention.
      if (basisFactor == null && basisSize == null) {
        final arbitraryMatch = _basisArbitraryRegex.firstMatch(className);
        if (arbitraryMatch != null) {
          basisSize = double.tryParse(arbitraryMatch.namedGroup('value')!);
        } else {
          final match = _basisFactorRegex.firstMatch(className);
          if (match != null) {
            final value = match.namedGroup('value')!;
            if (value == 'full') {
              basisFactor = 1.0;
            } else {
              final parts = value.split('/');
              final numerator = double.tryParse(parts[0]);
              final denominator = double.tryParse(parts[1]);
              if (numerator != null &&
                  denominator != null &&
                  denominator != 0) {
                basisFactor = numerator / denominator;
              }
            }
          }
        }
      }
    }

    final bool didChange =
        displayType != null ||
        flexDirection != null ||
        flexReverse != null ||
        tightStack != null ||
        mainAxisAlignment != null ||
        crossAxisAlignment != null ||
        runAlignment != null ||
        gapX != null ||
        gapY != null ||
        mainAxisSize != null ||
        flex != null ||
        flexFit != null ||
        basisFactor != null ||
        basisSize != null ||
        crossPlacement != null ||
        inlinePlacement != null ||
        contentAlignment != null ||
        textBaseline != null ||
        gridCols != null ||
        gridColSpan != null ||
        isHidden != null;

    if (!didChange) {
      return styles;
    }

    // 3. Apply changes to WindStyle
    return styles.copyWith(
      displayType: displayType,
      flexDirection: flexDirection,
      flexReverse: flexReverse,
      tightStack: tightStack,
      mainAxisAlignment: mainAxisAlignment,
      crossAxisAlignment: crossAxisAlignment,
      runAlignment: runAlignment,
      gapX: gapX,
      gapY: gapY,
      mainAxisSize: mainAxisSize,
      flex: flex,
      flexFit: flexFit,
      flexLooseWeight: flexLooseWeight,
      basisFactor: basisFactor,
      basisSize: basisSize,
      alignSelf: crossPlacement,
      justifySelf: inlinePlacement,
      contentAlignment: contentAlignment,
      textBaseline: textBaseline,
      gridCols: gridCols,
      gridColSpan: gridColSpan,
      isHidden: isHidden,
    );
  }

  @override
  bool canParse(String className) {
    // This 'Specialist' casts a wide net to catch all
    // classes related to flexbox and grid.
    return className == 'flex' ||
        className == 'grid' ||
        className == 'wrap' ||
        className == 'block' ||
        className == 'hidden' ||
        className == 'shrink' ||
        className == 'shrink-0' ||
        className == 'grow' ||
        className == 'grow-0' ||
        className.startsWith('basis-') ||
        className.startsWith('flex-') ||
        className.startsWith('grid-') ||
        className.startsWith('col-span-') ||
        className.startsWith('justify-') ||
        className.startsWith('items-') ||
        className.startsWith('align-') ||
        className.startsWith('self-') ||
        className.startsWith('gap-') ||
        className.startsWith('space-x-') ||
        className.startsWith('space-y-') ||
        className.startsWith('-space-x-') ||
        className.startsWith('-space-y-') ||
        className.startsWith('axis-') ||
        _placeItemsMap.containsKey(className) ||
        (className.startsWith('place-self-') &&
            _selfPlacement(className) != null);
  }

  /// The axes [className] places and the value it places them at, or null
  /// when it is no self-placement class with a known value.
  static (({bool cross, bool inline}), WindSelfPlacement)? _selfPlacement(
    String className,
  ) {
    for (final MapEntry(key: prefix, value: axes)
        in _selfPlacementPrefixes.entries) {
      if (!className.startsWith(prefix)) continue;

      final String value = className.substring(prefix.length);
      final WindSelfPlacement? placement = _selfPlacements[value];
      if (placement == null) return null;

      return (axes, placement);
    }

    return null;
  }
}

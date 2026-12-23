import 'package:flutter/foundation.dart' show internal;
import 'package:material_ui/material_ui.dart';

import '../core/platform_service.dart';
import '../state/wind_anchor_state.dart';
import '../state/wind_anchor_state_provider.dart';
import '../theme/wind_theme.dart';
import 'wind_class_facts.dart';
import '../theme/wind_theme_data.dart';
import '../utils/wind_perf_counters.dart';

/// **The styling context context**
///
/// `WindContext` holds all environmental factors required to resolve styles:
///
/// 1.  **Theme:** The active [WindThemeData].
/// 2.  **Responsiveness:** Current screen width and active breakpoint (sm, md, lg).
/// 3.  **Platform:** Current OS (mobile vs web) for platform prefixes.
/// 4.  **Interaction:** Active states (`hover`, `focus`) and custom states (`loading`).
/// 5.  **Text size:** Whether the system text size is a large one ([isLargeText]).
///
/// It acts as the "Input" state for the `WindParser`.
///
/// ### State-Based Styling
///
/// Wind uses a unified state set `activeStates`. Built-in states like `hover`
/// are automatically populated from [WAnchor]. Custom states can be passed manually.
///
/// Example:
/// ```dart
/// // The context will contain {'hover', 'focus'} if the user is interacting
/// final context = WindContext.build(context, states: {'custom-state'});
/// ```
@immutable
class WindContext {
  final WindThemeData theme;
  final String activeBreakpoint;

  final double screenWidth;
  final double screenHeight;

  final String platform;
  final bool isMobile;

  /// Whether the system text size turns the `large-text:` prefix on.
  ///
  /// [WindContext.build] sets it when 14 px text grows by at least
  /// [WindThemeData.largeTextScale]. It stays false in a context built with
  /// `readsTextScale: false`.
  final bool isLargeText;

  /// Unified state set containing all active states.
  ///
  /// Built-in states: `hover`, `focus`, `active`, `disabled`
  /// Custom states: Any string passed via `states` parameter
  final Set<String> activeStates;

  const WindContext({
    required this.theme,
    required this.activeBreakpoint,
    required this.screenWidth,
    required this.screenHeight,
    required this.platform,
    required this.isMobile,
    this.isLargeText = false,
    this.activeStates = const {},
  });

  /// Whether the element is currently being hovered.
  bool get isHovering => activeStates.contains('hover');

  /// Whether the element currently has focus.
  bool get isFocused => activeStates.contains('focus');

  /// Whether the element is disabled.
  bool get isDisabled => activeStates.contains('disabled');

  /// Whether the app runs on a television, which turns the `tv:` prefix on.
  ///
  /// Read from [WindThemeData.television]; Wind does not detect the device.
  bool get isTelevision => theme.television;

  /// Checks if a custom state is active.
  bool hasState(String state) => activeStates.contains(state);

  /// Reads the theme, the screen and the enclosing anchor from [context], and
  /// subscribes it to them.
  ///
  /// With [readsPress] false a press of the anchor neither rebuilds [context]
  /// nor shows in [activeStates]: for a caller whose classes name no `active:`.
  ///
  /// With [readsTextScale] false a text size change does not rebuild [context]
  /// and [isLargeText] is false: for a caller whose classes name no
  /// `large-text:`.
  factory WindContext.build(
    BuildContext context, {
    Set<String>? states,
    bool readsPress = true,
    bool readsTextScale = true,
  }) {
    final theme = WindTheme.dataOf(context);
    WindPerfCounters.recordInheritedRead(WindInheritedRead.windTheme);
    // The size aspect only: breakpoints read the width and `w-screen` /
    // `h-screen` read both axes, but nothing here reads the rest of
    // MediaQueryData. Depending on all of it rebuilt every styled widget on
    // each frame of a keyboard inset animation.
    final Size size = MediaQuery.sizeOf(context);
    WindPerfCounters.recordInheritedRead(WindInheritedRead.mediaQuerySize);
    final screenWidth = size.width;
    final screenHeight = size.height;

    final platformService = WindPlatformService();

    final pressableState =
        (readsPress
            ? WindAnchorStateProvider.of(context)
            : WindAnchorStateProvider.restingOf(context)) ??
        WindAnchorState.none;

    // Build unified activeStates set
    final Set<String> builtStates = {
      if (pressableState.isHovering) 'hover',
      if (pressableState.isFocused) 'focus',
      if (pressableState.isPressed) 'active',
      if (pressableState.isDisabled) 'disabled',
      ...?states, // Merge custom states
    };

    return WindContext(
      theme: theme,
      activeBreakpoint: _calculateActiveBreakpoint(screenWidth, theme),
      platform: platformService.platform,
      screenWidth: screenWidth,
      screenHeight: screenHeight,
      isMobile: platformService.isMobile,
      isLargeText:
          readsTextScale &&
          _growsPast(theme.largeTextScale, MediaQuery.textScalerOf(context)),
      activeStates: builtStates,
    );
  }

  static const double _bodyFontSize = 14;

  /// Whether [scaler] makes body text at least [factor] times its size.
  ///
  /// Compared as sizes rather than as a quotient, so a linear scaler of exactly
  /// [factor] is not lost to the rounding of a division.
  static bool _growsPast(double factor, TextScaler scaler) =>
      scaler.scale(_bodyFontSize) >= _bodyFontSize * factor;

  static final Expando<List<MapEntry<String, int>>> _sortedScreens = Expando();

  /// The breakpoints of [theme] from narrow to wide, sorted once per instance.
  @internal
  static List<MapEntry<String, int>> sortedScreensOf(WindThemeData theme) =>
      _sortedScreens[theme] ??= theme.screens.entries.toList()
        ..sort((a, b) => a.value.compareTo(b.value));

  /// This context with [states] as the only active ones: what an enclosing
  /// anchor holds right now is left out.
  @internal
  WindContext withStates(Set<String> states) => WindContext(
    theme: theme,
    activeBreakpoint: activeBreakpoint,
    screenWidth: screenWidth,
    screenHeight: screenHeight,
    platform: platform,
    isMobile: isMobile,
    isLargeText: isLargeText,
    activeStates: states,
  );

  static String _calculateActiveBreakpoint(
    double screenWidth,
    WindThemeData theme,
  ) {
    String activeBreakpoint = 'base';

    for (final entry in sortedScreensOf(theme)) {
      if (screenWidth >= entry.value) {
        activeBreakpoint = entry.key;
      } else {
        break;
      }
    }
    return activeBreakpoint;
  }

  /// Whether [className] holds a class that reads the screen size.
  ///
  /// The match ignores whether a variant prefix is active (`lg:h-screen` at
  /// `base`): evaluating prefixes here would duplicate the parser's work, and
  /// the price of a false positive is only a cache miss on a resize.
  static bool readsScreenSize(String? className) =>
      className != null && WindClassFacts.of(className).readsScreenSize;

  /// Whether [className] names the `large-text:` prefix; as with
  /// [readsScreenSize], an alias counts only once it is expanded.
  static bool readsTextScale(String? className) =>
      className != null && WindClassFacts.of(className).mentionsLargeText;

  /// The number of distinct themes the style caches hold at once. An app has
  /// one or two; a theme rebuilt with new values every frame would otherwise
  /// add a set of entries per frame.
  @internal
  static const int maxThemes = 8;

  static final Expando<int> _themeIdByInstance = Expando<int>();
  static final Map<WindThemeData, int> _themeIdByValue = {};
  static int _lastThemeId = 0;

  /// A number standing for every value of [theme] in [cacheKey]; equal themes
  /// share it, so a host that rebuilds an equal [WindThemeData] on each build
  /// keeps its cached styles.
  ///
  /// The instance lookup answers a build in constant time; the theme's maps
  /// are compared once per new instance.
  @internal
  int get themeId => themeIdOf(theme);

  /// [themeId] for a caller that holds no context.
  @internal
  static int themeIdOf(WindThemeData theme) =>
      _themeIdByInstance[theme] ??= _themeIdFor(theme);

  static int _themeIdFor(WindThemeData theme) {
    final int id = _themeIdByValue[theme] ??= ++_lastThemeId;
    if (_themeIdByValue.length > maxThemes) {
      _themeIdByValue.remove(_themeIdByValue.keys.first);
    }

    return id;
  }

  /// Generates a unique cache key based on the current context and class name.
  ///
  /// The theme joins the key as [themeId], because the parsers read its
  /// colours, scales and spacing unit: without it a changed theme, or a nested
  /// `WindTheme`, would be served the styles parsed under the other one.
  ///
  /// The screen size joins the key only for a [className] with a class that
  /// reads it ([readsScreenSize]); [screenSize] false leaves it out, giving
  /// the key shared by every size. The breakpoint alone does not say how tall
  /// or wide the window is, so `h-screen` would keep the first height seen
  /// inside a breakpoint, while a size in every key would miss the cache for
  /// every widget on each resize.
  ///
  /// [isLargeText] joins the key only for a [className] that names
  /// `large-text:` ([readsTextScale]), so every other className keeps one entry
  /// across text sizes.
  String cacheKey(String? className, {bool screenSize = true}) {
    final sortedStates = activeStates.toList()..sort();
    final statesKey = sortedStates.isEmpty ? '' : ':${sortedStates.join(',')}';
    final screenKey = screenSize && readsScreenSize(className)
        ? ':${screenWidth}x$screenHeight'
        : '';
    final textKey = isLargeText && readsTextScale(className)
        ? ':text=large'
        : '';
    return "$className:$activeBreakpoint:$themeId:$platform$statesKey$screenKey$textKey";
  }
}

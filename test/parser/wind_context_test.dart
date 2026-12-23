import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/src/parser/wind_context.dart';
import 'package:wind_kit/src/state/wind_anchor_state.dart';
import 'package:wind_kit/src/state/wind_anchor_state_provider.dart';
import 'package:wind_kit/src/theme/wind_theme.dart';
import 'package:wind_kit/src/theme/wind_theme_data.dart';
import 'package:wind_kit/src/utils/wind_perf_counters.dart';
import 'package:wind_kit/wind_kit.dart' show WDiv, WindParser;

void main() {
  group('WindContext', () {
    final screens = {'sm': 640, 'md': 768, 'lg': 1024, 'xl': 1280};
    final testTheme = WindThemeData(screens: screens);

    // Helper function to create a widget tree with all necessary providers for testing
    Widget buildTestWidget({
      required double screenWidth,
      WindThemeData? theme,
      WindAnchorState? pressableState,
      required Widget child,
    }) {
      return MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(size: Size(screenWidth, 800)),
          child: WindTheme(
            data: theme ?? testTheme,
            child: WindAnchorStateProvider(
              state: pressableState ?? WindAnchorState.none,
              child: child,
            ),
          ),
        ),
      );
    }

    group('build factory and breakpoint calculation', () {
      testWidgets('should set activeBreakpoint to "base" for small screens', (
        tester,
      ) async {
        WindContext? context;
        await tester.pumpWidget(
          buildTestWidget(
            screenWidth: 500,
            child: Builder(
              builder: (ctx) {
                context = WindContext.build(ctx);
                return Container();
              },
            ),
          ),
        );

        expect(context, isNotNull);
        expect(context!.activeBreakpoint, 'base');
      });

      testWidgets(
        'should set activeBreakpoint to "sm" for small-medium screens',
        (tester) async {
          WindContext? context;
          await tester.pumpWidget(
            buildTestWidget(
              screenWidth: 700,
              child: Builder(
                builder: (ctx) {
                  context = WindContext.build(ctx);
                  return Container();
                },
              ),
            ),
          );

          expect(context, isNotNull);
          expect(context!.activeBreakpoint, 'sm');
        },
      );

      testWidgets('should set activeBreakpoint to "md" for medium screens', (
        tester,
      ) async {
        WindContext? context;
        await tester.pumpWidget(
          buildTestWidget(
            screenWidth: 800,
            child: Builder(
              builder: (ctx) {
                context = WindContext.build(ctx);
                return Container();
              },
            ),
          ),
        );

        expect(context, isNotNull);
        expect(context!.activeBreakpoint, 'md');
      });

      testWidgets('should set activeBreakpoint to "lg" for large screens', (
        tester,
      ) async {
        WindContext? context;
        await tester.pumpWidget(
          buildTestWidget(
            screenWidth: 1100,
            child: Builder(
              builder: (ctx) {
                context = WindContext.build(ctx);
                return Container();
              },
            ),
          ),
        );

        expect(context, isNotNull);
        expect(context!.activeBreakpoint, 'lg');
      });

      testWidgets(
        'should set activeBreakpoint to "xl" for extra-large screens',
        (tester) async {
          WindContext? context;
          await tester.pumpWidget(
            buildTestWidget(
              screenWidth: 1300,
              child: Builder(
                builder: (ctx) {
                  context = WindContext.build(ctx);
                  return Container();
                },
              ),
            ),
          );

          expect(context, isNotNull);
          expect(context!.activeBreakpoint, 'xl');
        },
      );
    });

    group('State propagation', () {
      testWidgets('should correctly reflect hover state', (tester) async {
        WindContext? context;
        final pressableState = WindAnchorState(
          isHovering: true,
          isFocused: false,
          isDisabled: false,
        );

        await tester.pumpWidget(
          buildTestWidget(
            screenWidth: 800,
            pressableState: pressableState,
            child: Builder(
              builder: (ctx) {
                context = WindContext.build(ctx);
                return Container();
              },
            ),
          ),
        );

        expect(context, isNotNull);
        expect(context!.isHovering, isTrue);
        expect(context!.isFocused, isFalse);
        expect(context!.isDisabled, isFalse);
      });

      testWidgets('should correctly reflect focused state', (tester) async {
        WindContext? context;
        final pressableState = WindAnchorState(
          isHovering: false,
          isFocused: true,
          isDisabled: false,
        );

        await tester.pumpWidget(
          buildTestWidget(
            screenWidth: 800,
            pressableState: pressableState,
            child: Builder(
              builder: (ctx) {
                context = WindContext.build(ctx);
                return Container();
              },
            ),
          ),
        );

        expect(context, isNotNull);
        expect(context!.isHovering, isFalse);
        expect(context!.isFocused, isTrue);
        expect(context!.isDisabled, isFalse);
      });

      testWidgets('should use default state when WindStateProvider is absent', (
        tester,
      ) async {
        WindContext? context;
        await tester.pumpWidget(
          MaterialApp(
            home: WindTheme(
              data: testTheme,
              child: Builder(
                builder: (ctx) {
                  context = WindContext.build(ctx);
                  return Container();
                },
              ),
            ),
          ),
        );

        expect(context, isNotNull);
        expect(context!.isHovering, isFalse);
        expect(context!.isFocused, isFalse);
        expect(context!.isDisabled, isFalse);
      });
    });

    group('cacheKey generation', () {
      test('should generate a consistent cache key', () {
        final context1 = WindContext(
          theme: testTheme,
          activeBreakpoint: 'md',
          platform: 'macos',
          isMobile: false,
          screenWidth: 800,
          screenHeight: 600,
        );
        final context2 = WindContext(
          theme: testTheme,
          activeBreakpoint: 'md',
          platform: 'macos',
          isMobile: false,
          screenWidth: 800,
          screenHeight: 600,
        );

        expect(context1.cacheKey('p-4'), context2.cacheKey('p-4'));
      });

      test('should generate different keys for different class names', () {
        final context = WindContext(
          theme: testTheme,
          activeBreakpoint: 'md',
          platform: 'macos',
          isMobile: false,
          screenWidth: 800,
          screenHeight: 600,
        );

        expect(context.cacheKey('p-4'), isNot(context.cacheKey('p-8')));
      });

      test('should generate different keys for different breakpoints', () {
        final context1 = WindContext(
          theme: testTheme,
          activeBreakpoint: 'md',
          platform: 'macos',
          isMobile: false,
          screenWidth: 800,
          screenHeight: 600,
        );
        final context2 = context1.copyWith(activeBreakpoint: 'lg');

        expect(context1.cacheKey('p-4'), isNot(context2.cacheKey('p-4')));
      });

      test('should generate different keys for different states', () {
        final context1 = WindContext(
          theme: testTheme,
          activeBreakpoint: 'md',
          platform: 'macos',
          isMobile: false,
          screenWidth: 800,
          screenHeight: 600,
        );
        final context2 = context1.copyWith(customStates: {'hover'});

        expect(context1.cacheKey('p-4'), isNot(context2.cacheKey('p-4')));
      });

      test('should generate different keys for different brightness modes', () {
        final theme1 = WindThemeData(brightness: Brightness.light);
        final theme2 = WindThemeData(brightness: Brightness.dark);

        final context1 = WindContext(
          theme: theme1,
          activeBreakpoint: 'md',
          platform: 'macos',
          isMobile: false,
          screenWidth: 800,
          screenHeight: 600,
        );
        final context2 = context1.copyWith(theme: theme2);

        expect(context1.cacheKey('p-4'), isNot(context2.cacheKey('p-4')));
      });

      test('should generate different keys for television and not', () {
        final context1 = WindContext(
          theme: testTheme,
          activeBreakpoint: 'md',
          platform: 'macos',
          isMobile: false,
          screenWidth: 800,
          screenHeight: 600,
        );
        final context2 = context1.copyWith(
          theme: testTheme.copyWith(television: true),
        );

        expect(
          context1.cacheKey('p-4 tv:p-8'),
          isNot(context2.cacheKey('p-4 tv:p-8')),
        );
      });
    });

    group('isLargeText', () {
      WindContext at({required bool isLargeText}) => WindContext(
        theme: testTheme,
        activeBreakpoint: 'md',
        platform: 'macos',
        isMobile: false,
        isLargeText: isLargeText,
        screenWidth: 800,
        screenHeight: 600,
      );

      test('joins the key of a className that names large-text: only', () {
        final large = at(isLargeText: true);
        final regular = at(isLargeText: false);

        for (final className in ['large-text:p-8', 'p-4 md:large-text:p-8']) {
          expect(
            large.cacheKey(className),
            isNot(regular.cacheKey(className)),
            reason: className,
          );
        }
        for (final className in ['p-4', 'text-large', null]) {
          expect(large.cacheKey(className), regular.cacheKey(className));
        }
      });

      test('survives withStates', () {
        expect(
          at(isLargeText: true).withStates(const {'hover'}).isLargeText,
          isTrue,
        );
      });

      testWidgets('build reads it unless told not to', (tester) async {
        late WindContext read;
        late WindContext unread;
        await tester.pumpWidget(
          buildTestWidget(
            screenWidth: 500,
            theme: testTheme,
            child: Builder(
              builder: (outer) => MediaQuery(
                data: MediaQuery.of(outer)
                    .copyWith(textScaler: const TextScaler.linear(1.3)),
                child: Builder(
                  builder: (inner) {
                    read = WindContext.build(inner);
                    unread = WindContext.build(inner, readsTextScale: false);
                    return Container();
                  },
                ),
              ),
            ),
          ),
        );

        expect(read.isLargeText, isTrue);
        expect(unread.isLargeText, isFalse);
      });
    });

    group('cacheKey and the screen size', () {
      WindContext sized(double height, {double width = 800}) => WindContext(
        theme: testTheme,
        activeBreakpoint: 'md',
        platform: 'macos',
        isMobile: false,
        screenWidth: width,
        screenHeight: height,
      );

      test('differs per screen width for a className that reads it', () {
        for (final className in ['w-screen', 'min-w-full', 'size-screen']) {
          expect(
            sized(600).cacheKey(className),
            isNot(sized(600, width: 900).cacheKey(className)),
            reason: className,
          );
        }
      });

      test('differs per screen size for a className that reads it', () {
        for (final className in [
          'w-screen',
          'h-screen',
          'size-screen',
          'min-w-screen',
          'max-w-screen',
          'min-h-screen',
          'max-h-screen',
          'min-w-full',
          'min-h-full',
          'p-4 md:h-screen',
          'hover:dark:w-screen p-4',
        ]) {
          expect(
            sized(600).cacheKey(className),
            isNot(sized(700).cacheKey(className)),
            reason: className,
          );
        }
      });

      test(
        'is the same across sizes for a className that does not read it',
        () {
          for (final className in [
            'p-4 w-full h-full',
            'w-1/2 max-w-md',
            'h-screens',
            'text-screen',
            'foo-h-screen',
            'min-h-fullish',
          ]) {
            expect(
              sized(600).cacheKey(className),
              sized(700).cacheKey(className),
              reason: className,
            );
          }
          expect(sized(600).cacheKey(null), sized(700).cacheKey(null));
        },
      );
    });

    group('isTelevision', () {
      WindContext contextFor(WindThemeData theme) => WindContext(
        theme: theme,
        activeBreakpoint: 'base',
        platform: 'macos',
        isMobile: false,
        screenWidth: 800,
        screenHeight: 600,
      );

      test('reads the theme flag', () {
        expect(contextFor(testTheme).isTelevision, isFalse);
        expect(
          contextFor(testTheme.copyWith(television: true)).isTelevision,
          isTrue,
        );
      });

      testWidgets('build carries the theme flag', (tester) async {
        WindContext? context;
        await tester.pumpWidget(
          buildTestWidget(
            screenWidth: 500,
            theme: testTheme.copyWith(television: true),
            child: Builder(
              builder: (ctx) {
                context = WindContext.build(ctx);
                return Container();
              },
            ),
          ),
        );

        expect(context!.isTelevision, isTrue);
      });
    });

    group('MediaQuery dependency', () {
      setUp(() {
        WindParser.clearCache();
        WindPerfCounters.enabled = true;
      });

      tearDown(() {
        WindPerfCounters.enabled = false;
        WindParser.clearCache();
      });

      Widget tree(MediaQueryData data) {
        return MediaQuery(
          data: data,
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: WindTheme(
              data: testTheme,
              child: const WDiv(
                className: 'p-2',
                child: SizedBox(width: 10, height: 10),
              ),
            ),
          ),
        );
      }

      testWidgets('a keyboard inset does not rebuild a plain WDiv', (
        tester,
      ) async {
        // The context only needs the screen size (breakpoints, `w-screen`,
        // `h-screen`), so it subscribes to that aspect alone. Subscribing to
        // the whole MediaQuery rebuilt every styled widget on each frame of
        // a keyboard animation.
        const MediaQueryData closed = MediaQueryData(size: Size(390, 800));
        await tester.pumpWidget(tree(closed));
        final int builds = WindPerfCounters.wDivBuilds;

        await tester.pumpWidget(
          tree(closed.copyWith(viewInsets: const EdgeInsets.only(bottom: 300))),
        );

        expect(WindPerfCounters.wDivBuilds, builds);
      });

      testWidgets('a size change still rebuilds a plain WDiv', (tester) async {
        await tester.pumpWidget(
          tree(const MediaQueryData(size: Size(390, 800))),
        );
        final int builds = WindPerfCounters.wDivBuilds;

        await tester.pumpWidget(
          tree(const MediaQueryData(size: Size(1024, 800))),
        );

        expect(WindPerfCounters.wDivBuilds, builds + 1);
      });
    });
  });
}

extension on WindContext {
  WindContext copyWith({
    WindThemeData? theme,
    String? activeBreakpoint,
    String? platform,
    bool? isMobile,
    Set<String>? customStates,
  }) {
    return WindContext(
      theme: theme ?? this.theme,
      activeBreakpoint: activeBreakpoint ?? this.activeBreakpoint,
      platform: platform ?? this.platform,
      isMobile: isMobile ?? this.isMobile,
      screenWidth: screenWidth,
      screenHeight: screenHeight,
      activeStates: customStates ?? activeStates,
    );
  }
}

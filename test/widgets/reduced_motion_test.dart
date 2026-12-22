import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/wind_kit.dart';

/// Which accessibility setting asks for less motion.
enum _Setting {
  neither,

  /// `MediaQueryData.disableAnimations` on a subtree, which leaves the
  /// framework's own `AnimationController` scaling off.
  disableAnimations,

  /// iOS Reduce Motion, which reaches Flutter only as a platform feature.
  reduceMotion;

  bool get reduces => this != neither;
}

/// A child that keeps State, so a remount shows as a new instance.
class _Probe extends StatefulWidget {
  const _Probe();

  @override
  State<_Probe> createState() => _ProbeState();
}

class _ProbeState extends State<_Probe> {
  @override
  Widget build(BuildContext context) => const SizedBox(width: 100, height: 20);
}

void main() {
  setUp(() {
    WindParser.clearCache();
  });

  void setReduceMotion(WidgetTester tester, bool value) {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        FakeAccessibilityFeatures(reduceMotion: value);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
  }

  Future<void> pumpUnder(
    WidgetTester tester,
    _Setting setting,
    Widget child,
  ) async {
    if (setting == _Setting.reduceMotion) setReduceMotion(tester, true);
    await tester.pumpWidget(
      MaterialApp(
        home: WindTheme(
          data: WindThemeData(),
          child: Scaffold(
            body: Builder(
              builder: (context) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  disableAnimations: setting == _Setting.disableAnimations,
                ),
                child: Center(child: child),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Pumps [className] idle, then selected, and stops 150 ms in.
  Future<void> pumpHalfway(
    WidgetTester tester,
    _Setting setting,
    String className,
  ) async {
    for (final Set<String> states in [
      const <String>{},
      {'selected'},
    ]) {
      await pumpUnder(
        tester,
        setting,
        WDiv(className: className, states: states, child: const _Probe()),
      );
    }
    await tester.pump(const Duration(milliseconds: 150));
  }

  Finder inProbeAncestors(Type type) =>
      find.ancestor(of: find.byType(_Probe), matching: find.byType(type)).first;

  /// The horizontal scale and vertical offset of the nearest transform.
  ({double scale, double dy}) transform(WidgetTester tester) {
    final Matrix4 matrix = tester
        .widget<Transform>(inProbeAncestors(Transform))
        .transform;

    return (scale: matrix.entry(0, 0), dy: matrix.entry(1, 3));
  }

  for (final _Setting setting in _Setting.values) {
    group('Transitions under ${setting.name}', () {
      testWidgets('resize the box', (tester) async {
        await pumpHalfway(
          tester,
          setting,
          'min-w-[100px] selected:min-w-[200px] duration-300',
        );

        expect(
          tester.getSize(find.byType(WDiv)).width,
          closeTo(setting.reduces ? 200 : 150, 0.001),
        );
      });

      testWidgets('move the clipped content of a bordered box', (tester) async {
        await pumpHalfway(
          tester,
          setting,
          'overflow-hidden rounded-lg border p-0 selected:p-10 duration-300',
        );

        expect(
          tester.getTopLeft(find.byType(_Probe)).dx -
              tester.getTopLeft(find.byType(WDiv)).dx,
          closeTo(setting.reduces ? 41 : 21, 0.001),
        );
      });

      testWidgets('scale a WDiv', (tester) async {
        await pumpHalfway(tester, setting, 'selected:scale-50 duration-300');

        expect(
          transform(tester).scale,
          closeTo(setting.reduces ? 0.5 : 0.75, 0.001),
        );
      });

      testWidgets('scale a WButton', (tester) async {
        for (final Set<String> states in [
          const <String>{},
          {'selected'},
        ]) {
          await pumpUnder(
            tester,
            setting,
            WButton(
              className: 'selected:scale-50 duration-300',
              states: states,
              child: const _Probe(),
            ),
          );
        }
        await tester.pump(const Duration(milliseconds: 150));

        expect(
          transform(tester).scale,
          closeTo(setting.reduces ? 0.5 : 0.75, 0.001),
        );
      });

      testWidgets('keep the fade', (tester) async {
        await pumpHalfway(tester, setting, 'selected:opacity-0 duration-300');

        expect(
          tester
              .widget<FadeTransition>(inProbeAncestors(FadeTransition))
              .opacity
              .value,
          closeTo(0.5, 0.001),
        );
      });
    });

    group('animate-* under ${setting.name}', () {
      Future<void> pumpAnimation(WidgetTester tester, String className) async {
        await pumpUnder(
          tester,
          setting,
          WDiv(className: className, child: const _Probe()),
        );
        await tester.pump(const Duration(milliseconds: 250));
      }

      testWidgets('spin keeps turning', (tester) async {
        await pumpAnimation(tester, 'animate-spin');

        expect(
          tester
              .widget<RotationTransition>(inProbeAncestors(RotationTransition))
              .turns
              .value,
          closeTo(0.25, 0.001),
        );
      });

      testWidgets('pulse keeps fading', (tester) async {
        await pumpAnimation(tester, 'animate-pulse');

        expect(
          tester
              .widget<FadeTransition>(inProbeAncestors(FadeTransition))
              .opacity
              .value,
          lessThan(1),
        );
      });

      testWidgets('bounce moves only when motion is allowed', (tester) async {
        await pumpAnimation(tester, 'animate-bounce');

        expect(transform(tester).dy, setting.reduces ? 0 : lessThan(0));
        expect(tester.hasRunningAnimations, !setting.reduces);
      });

      testWidgets('ping grows only when motion is allowed', (tester) async {
        await pumpAnimation(tester, 'animate-ping');
        final double opacity = tester
            .widget<Opacity>(inProbeAncestors(Opacity))
            .opacity;

        // At rest it is the plain element, not the faded first frame.
        expect(transform(tester).scale, setting.reduces ? 1 : greaterThan(1));
        expect(opacity, setting.reduces ? 1 : lessThan(0.5));
        expect(tester.hasRunningAnimations, !setting.reduces);
      });
    });
  }

  group('Changing Reduce Motion while the app runs', () {
    testWidgets('stops and resumes a bounce without a remount', (tester) async {
      await pumpUnder(
        tester,
        _Setting.neither,
        const WDiv(className: 'animate-bounce', child: _Probe()),
      );
      await tester.pump(const Duration(milliseconds: 250));
      final State before = tester.state(find.byType(_Probe));
      expect(transform(tester).dy, lessThan(0));

      setReduceMotion(tester, true);
      await tester.pump();
      expect(transform(tester).dy, 0);
      expect(tester.hasRunningAnimations, isFalse);

      setReduceMotion(tester, false);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(transform(tester).dy, lessThan(0));
      expect(tester.state(find.byType(_Probe)), same(before));
    });

    testWidgets('restarts at rest when the type becomes a movement', (
      tester,
    ) async {
      for (final String className in ['animate-spin', 'animate-bounce']) {
        await pumpUnder(
          tester,
          _Setting.reduceMotion,
          WDiv(className: className, child: const _Probe()),
        );
        await tester.pump(const Duration(milliseconds: 250));
      }

      expect(transform(tester).dy, 0);
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('rebuilds a transition for its next change', (tester) async {
      await pumpUnder(
        tester,
        _Setting.neither,
        const WDiv(className: 'min-w-20 duration-300', child: _Probe()),
      );
      Duration duration() => tester
          .widget<AnimatedContainer>(find.byType(AnimatedContainer))
          .duration;
      expect(duration(), const Duration(milliseconds: 300));

      setReduceMotion(tester, true);
      await tester.pump();

      expect(duration(), Duration.zero);
    });

    testWidgets('reads the setting without a WindTheme', (tester) async {
      setReduceMotion(tester, true);
      await tester.pumpWidget(
        const Directionality(
          textDirection: TextDirection.ltr,
          child: WindAnimationWrapper(
            animationType: WindAnimationType.bounce,
            child: _Probe(),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 250));

      expect(transform(tester).dy, 0);
    });
  });

  testWidgets("Android's own setting shortens the fade to a twentieth", (
    tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    for (final Set<String> states in [
      const <String>{},
      {'selected'},
    ]) {
      await tester.pumpWidget(
        MaterialApp(
          home: WindTheme(
            data: WindThemeData(),
            child: WDiv(
              className: 'selected:opacity-0 duration-1000',
              states: states,
              child: const _Probe(),
            ),
          ),
        ),
      );
    }
    double opacity() => tester
        .widget<FadeTransition>(inProbeAncestors(FadeTransition))
        .opacity
        .value;

    await tester.pump(const Duration(milliseconds: 25));
    expect(opacity(), closeTo(0.5, 0.001));

    await tester.pump(const Duration(milliseconds: 25));
    expect(opacity(), 0);
  });
}

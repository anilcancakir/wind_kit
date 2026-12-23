import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/wind_kit.dart';

const Key _panelKey = Key('panel');
const Key _triggerKey = Key('trigger');

Widget _app(Widget page) {
  return WindTheme(
    data: WindThemeData(syncWithSystem: false),
    child: MaterialApp(home: Scaffold(body: page)),
  );
}

/// Places [child] with its top left at ([left], [top]).
Widget _at(double left, double top, Widget child) {
  return Stack(
    children: [Positioned(left: left, top: top, child: child)],
  );
}

Widget _select({String menuClassName = 'w-64'}) {
  return SizedBox(
    width: 128,
    child: WSelect<String>(
      options: const [SelectOption(value: 'apple', label: 'Apple')],
      onChange: (_) {},
      className: 'w-full p-3 border',
      menuClassName: menuClassName,
    ),
  );
}

Widget _popover({
  double menuWidth = 256,
  double bodyHeight = 60,
  Widget? body,
  VoidCallback? onBuild,
  bool autoFlip = true,
  PopoverController? controller,
}) {
  return WPopover(
    controller: controller,
    autoFlip: autoFlip,
    width: menuWidth,
    className: 'bg-white dark:bg-gray-800',
    triggerBuilder: (context, isOpen, isHovering) => const SizedBox(
      key: _triggerKey,
      width: 128,
      height: 40,
      child: WText('Trigger'),
    ),
    contentBuilder: (context, close) {
      onBuild?.call();

      return SizedBox(
        key: _panelKey,
        height: bodyHeight,
        child: body ?? const SingleChildScrollView(child: WText('Body')),
      );
    },
  );
}

void _useWindow(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

/// Opens with a mouse, which moves focus to the trigger: a page pushed over it
/// then takes that focus and rebuilds the menu in the middle of the transition.
Future<void> _open(
  WidgetTester tester,
  String trigger, {
  PointerDeviceKind kind = PointerDeviceKind.mouse,
}) async {
  await tester.tap(find.text(trigger), kind: kind);
  await tester.pumpAndSettle();
}

Rect _panel(WidgetTester tester) =>
    tester.getRect(find.byKey(_panelKey, skipOffstage: false));

Rect _trigger(WidgetTester tester) =>
    tester.getRect(find.byKey(_triggerKey, skipOffstage: false));

Rect _selectTrigger(WidgetTester tester) =>
    tester.getRect(find.byType(WSelect<String>, skipOffstage: false));

Rect _menu(WidgetTester tester) => tester.getRect(
  find
      .ancestor(
        of: find.text('Apple', skipOffstage: false),
        matching: find.byType(Container, skipOffstage: false),
      )
      .first,
);

NavigatorState _navigator(WidgetTester tester) =>
    tester.state<NavigatorState>(find.byType(Navigator));

void _pushPage(WidgetTester tester) {
  _navigator(tester).push(
    MaterialPageRoute<void>(builder: (_) => const Scaffold(body: SizedBox())),
  );
}

void main() {
  setUp(WindParser.clearCache);

  group('a menu left open under a pushed page (#416)', () {
    for (final TargetPlatform platform in [
      TargetPlatform.android,
      TargetPlatform.iOS,
    ]) {
      testWidgets('a select is at its trigger after the pop on '
          '${platform.name}', (tester) async {
        debugDefaultTargetPlatformOverride = platform;
        try {
          _useWindow(tester, const Size(400, 600));
          await tester.pumpWidget(_app(_at(16, 100, _select())));
          await _open(
            tester,
            'Select an option',
            kind: PointerDeviceKind.touch,
          );

          _pushPage(tester);
          await tester.pumpAndSettle();
          _navigator(tester).pop();
          await tester.pumpAndSettle();

          expect(_menu(tester).left, closeTo(_selectTrigger(tester).left, 0.5));
        } finally {
          debugDefaultTargetPlatformOverride = null;
        }
      });

      testWidgets('a popover is at its trigger after the pop on '
          '${platform.name}', (tester) async {
        debugDefaultTargetPlatformOverride = platform;
        try {
          _useWindow(tester, const Size(400, 600));
          await tester.pumpWidget(_app(_at(16, 100, _popover())));
          await _open(tester, 'Trigger');

          _pushPage(tester);
          await tester.pumpAndSettle();
          _navigator(tester).pop();
          await tester.pumpAndSettle();

          expect(_panel(tester).left, closeTo(_trigger(tester).left, 0.5));
        } finally {
          debugDefaultTargetPlatformOverride = null;
        }
      });
    }

    // At 144 the 256 wide panel ends exactly at the window's edge, where any
    // rounding error in the measurement would nudge it inwards.
    for (final double left in [16, 144]) {
      testWidgets('at $left it moves with its trigger on every frame of the '
          'slide', (tester) async {
        debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
        try {
          _useWindow(tester, const Size(400, 600));
          int builds = 0;
          await tester.pumpWidget(
            _app(_at(left, 100, _popover(onBuild: () => builds++))),
          );
          await _open(tester, 'Trigger');
          builds = 0;

          Future<void> expectAttached() async {
            for (int frame = 0; frame < 40; frame++) {
              await tester.pump(const Duration(milliseconds: 16));
              expect(
                _panel(tester).left,
                closeTo(_trigger(tester).left, 0.5),
                reason: 'frame $frame',
              );
            }
          }

          _pushPage(tester);
          await expectAttached();
          await tester.pumpAndSettle();
          _navigator(tester).pop();
          await expectAttached();

          expect(builds, lessThan(8), reason: 'not one a frame');
        } finally {
          debugDefaultTargetPlatformOverride = null;
        }
      });
    }

    testWidgets('one opened while its page slides in keeps its trigger', (
      tester,
    ) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      try {
        _useWindow(tester, const Size(400, 600));
        await tester.pumpWidget(_app(const SizedBox()));
        final PopoverController controller = PopoverController();
        addTearDown(controller.dispose);
        _navigator(tester).push(
          MaterialPageRoute<void>(
            builder: (_) => Scaffold(
              body: _at(
                16,
                100,
                WPopover(
                  controller: controller,
                  width: 256,
                  triggerBuilder: (_, _, _) =>
                      const SizedBox(key: _triggerKey, width: 128, height: 40),
                  contentBuilder: (_, _) =>
                      const SizedBox(key: _panelKey, height: 60),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        controller.show();
        await tester.pumpAndSettle();

        expect(_panel(tester).left, closeTo(_trigger(tester).left, 1.5));
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });
  });

  group('a select open inside an open popover (#416)', () {
    Widget nested() => _app(
      _at(
        240,
        100,
        _popover(
          menuWidth: 300,
          bodyHeight: 200,
          body: Align(alignment: Alignment.topLeft, child: _select()),
        ),
      ),
    );

    for (final (double from, double to) in [(1000, 400), (400, 1000)]) {
      testWidgets('follows the panel from $from to $to wide', (tester) async {
        _useWindow(tester, Size(from, 600));
        await tester.pumpWidget(nested());
        await _open(tester, 'Trigger');
        await _open(tester, 'Select an option');

        tester.view.physicalSize = Size(to, 600);
        await tester.pumpAndSettle();

        expect(_menu(tester).left, closeTo(_selectTrigger(tester).left, 0.5));
      });
    }
  });

  group('a trigger that moves without a rebuild (#416)', () {
    Widget sliding(Widget child, {required ValueNotifier<double> dx}) {
      return ValueListenableBuilder<double>(
        valueListenable: dx,
        builder: (_, double value, Widget? child) =>
            Transform.translate(offset: Offset(value, 0), child: child),
        child: child,
      );
    }

    testWidgets('the panel stays inside the window, then lets go of its edge', (
      tester,
    ) async {
      _useWindow(tester, const Size(400, 600));
      final ValueNotifier<double> dx = ValueNotifier(0);
      addTearDown(dx.dispose);
      await tester.pumpWidget(_app(sliding(_at(16, 100, _popover()), dx: dx)));
      await _open(tester, 'Trigger');

      dx.value = 200;
      await tester.pumpAndSettle();
      expect(_panel(tester).right, closeTo(392, 0.5));

      dx.value = 0;
      await tester.pumpAndSettle();
      expect(_panel(tester).left, closeTo(16, 0.5));
    });

    testWidgets('the panel is capped to the room left under the trigger', (
      tester,
    ) async {
      _useWindow(tester, const Size(400, 600));
      final ScrollController scroll = ScrollController();
      addTearDown(scroll.dispose);
      await tester.pumpWidget(
        _app(
          SingleChildScrollView(
            controller: scroll,
            child: SizedBox(
              height: 1400,
              child: _at(16, 500, _popover(bodyHeight: 300)),
            ),
          ),
        ),
      );
      scroll.jumpTo(400);
      await tester.pumpAndSettle();
      await _open(tester, 'Trigger');
      expect(_panel(tester).height, 300);

      scroll.jumpTo(100);
      await tester.pumpAndSettle();

      expect(_panel(tester).bottom, closeTo(592, 0.5));
    });

    testWidgets('an open panel asks for no frame and no rebuild at rest', (
      tester,
    ) async {
      _useWindow(tester, const Size(400, 600));
      int builds = 0;
      await tester.pumpWidget(
        _app(_at(16, 100, _popover(onBuild: () => builds++))),
      );
      await _open(tester, 'Trigger');
      expect(tester.binding.hasScheduledFrame, isFalse);
      final int settled = builds;

      for (int frame = 0; frame < 5; frame++) {
        await tester.pump(const Duration(milliseconds: 16));
      }

      expect(tester.binding.hasScheduledFrame, isFalse);
      expect(builds, settled);
    });
  });

  testWidgets('an open select with no height cap is at rest', (tester) async {
    _useWindow(tester, const Size(400, 600));
    await tester.pumpWidget(
      _app(_at(16, 100, _select(menuClassName: 'w-64 max-h-full'))),
    );

    await tester.tap(find.text('Select an option'));
    for (int i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 500));
    }

    expect(find.text('Apple'), findsOne);
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  // Flutter gives such a trigger an all-zero transform, which has no place in
  // it to measure (#416).
  group('a menu whose trigger has no place on the screen', () {
    // Places where the menu fits on neither side of its trigger, so the
    // correction holds it 8 px from the edge it would run over.
    Widget placed(Alignment alignment, Widget child) => Align(
      alignment: alignment,
      child: SizedBox(height: 60, child: child),
    );
    final Widget popover = placed(
      Alignment.topCenter,
      _popover(menuWidth: 300),
    );
    final Widget select = placed(Alignment.topRight, _select());

    final Map<String, (Widget, String, Rect Function(WidgetTester))> menus = {
      'popover': (popover, 'Trigger', _panel),
      'select': (select, 'Select an option', _menu),
    };

    for (final MapEntry(key: name, value: (menu, trigger, rectOf))
        in menus.entries) {
      Future<Rect> openAtRest(WidgetTester tester) async {
        await _open(tester, trigger);
        final Rect rect = rectOf(tester);
        expect(math.min(rect.left, 400 - rect.right), closeTo(8, 0.5));

        return rect;
      }

      testWidgets('a $name in a kept-alive row scrolled away is at rest', (
        tester,
      ) async {
        _useWindow(tester, const Size(400, 600));
        final ScrollController scroll = ScrollController();
        addTearDown(scroll.dispose);
        await tester.pumpWidget(
          _app(
            ListView(
              controller: scroll,
              children: [
                _KeptAlive(child: menu),
                for (int i = 0; i < 40; i++) const SizedBox(height: 100),
              ],
            ),
          ),
        );
        final Rect before = await openAtRest(tester);

        scroll.jumpTo(3000);
        await tester.pump();
        await tester.pump();
        await tester.pump();
        expect(tester.takeException(), isNull);
        expect(tester.binding.hasScheduledFrame, isFalse);

        scroll.jumpTo(0);
        await tester.pumpAndSettle();
        expect(rectOf(tester), before);
      });

      testWidgets('a $name on a trigger scaled to nothing is at rest', (
        tester,
      ) async {
        _useWindow(tester, const Size(400, 600));
        final ValueNotifier<double> scale = ValueNotifier(1);
        addTearDown(scale.dispose);
        await tester.pumpWidget(
          _app(
            ValueListenableBuilder<double>(
              valueListenable: scale,
              builder: (_, double value, Widget? child) =>
                  Transform.scale(scale: value, child: child),
              child: menu,
            ),
          ),
        );
        final Rect before = await openAtRest(tester);

        scale.value = 0;
        await tester.pump();
        await tester.pump();
        await tester.pump();
        expect(tester.takeException(), isNull);
        expect(tester.binding.hasScheduledFrame, isFalse);

        scale.value = 1;
        await tester.pumpAndSettle();
        expect(rectOf(tester), before);
      });
    }

    testWidgets('a popover opened on a trigger scaled to nothing is right once '
        'the trigger is there', (tester) async {
      _useWindow(tester, const Size(400, 600));
      final ValueNotifier<double> scale = ValueNotifier(0);
      final PopoverController controller = PopoverController();
      addTearDown(scale.dispose);
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        _app(
          ValueListenableBuilder<double>(
            valueListenable: scale,
            builder: (_, double value, Widget? child) =>
                Transform.scale(scale: value, child: child),
            child: placed(
              Alignment.topCenter,
              _popover(menuWidth: 300, controller: controller),
            ),
          ),
        ),
      );

      controller.show();
      await tester.pump();
      await tester.pump();
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(tester.binding.hasScheduledFrame, isFalse);

      scale.value = 1;
      await tester.pumpAndSettle();
      expect(_panel(tester).right, closeTo(392, 0.5));
    });
  });

  for (final bool autoFlip in [true, false]) {
    testWidgets('a hidden panel leaves the semantics tree and comes back '
        '(autoFlip: $autoFlip)', (tester) async {
      final SemanticsHandle semantics = tester.ensureSemantics();
      try {
        final ValueNotifier<double> opacity = ValueNotifier(1);
        addTearDown(opacity.dispose);
        await tester.pumpWidget(
          _app(
            ValueListenableBuilder<double>(
              valueListenable: opacity,
              // A faded trigger can keep its semantics, as `FadeTransition`
              // allows; without them the framework drops the menu's too.
              builder: (_, double value, Widget? child) => Opacity(
                opacity: value,
                alwaysIncludeSemantics: true,
                child: child,
              ),
              child: Row(
                children: [
                  _popover(autoFlip: autoFlip),
                  _select(),
                ],
              ),
            ),
          ),
        );
        await _open(tester, 'Trigger');
        // Through the semantics action, so the open popover stays open.
        tester.semantics.tap(find.semantics.byLabel('Select an option'));
        await tester.pumpAndSettle();
        expect(find.semantics.byLabel('Body'), findsOne);
        expect(find.semantics.byLabel('Apple'), findsOne);

        opacity.value = 0;
        await tester.pumpAndSettle();
        expect(find.semantics.byLabel('Body'), findsNothing);
        expect(find.semantics.byLabel('Apple'), findsNothing);

        opacity.value = 1;
        await tester.pumpAndSettle();
        expect(find.semantics.byLabel('Body'), findsOne);
        expect(find.semantics.byLabel('Apple'), findsOne);
      } finally {
        semantics.dispose();
      }
    });
  }

  testWidgets('a panel is not left in the corner while its trigger is not '
      'painted (#416)', (tester) async {
    _useWindow(tester, const Size(400, 600));
    int taps = 0;
    final ValueNotifier<double> opacity = ValueNotifier(1);
    addTearDown(opacity.dispose);
    await tester.pumpWidget(
      _app(
        ValueListenableBuilder<double>(
          valueListenable: opacity,
          builder: (_, double value, Widget? child) =>
              Opacity(opacity: value, child: child),
          child: _at(
            100,
            300,
            _popover(
              body: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => taps++,
              ),
            ),
          ),
        ),
      ),
    );
    await _open(tester, 'Trigger');
    await tester.tapAt(_panel(tester).center);
    expect(taps, 1);

    opacity.value = 0;
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(20, 20));

    expect(taps, 1);
  });
}

/// Keeps [child] mounted while its row is scrolled away.
class _KeptAlive extends StatefulWidget {
  const _KeptAlive({required this.child});

  final Widget child;

  @override
  State<_KeptAlive> createState() => _KeptAliveState();
}

class _KeptAliveState extends State<_KeptAlive>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);

    return widget.child;
  }
}

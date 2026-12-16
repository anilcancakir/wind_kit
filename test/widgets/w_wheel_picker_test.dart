import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/wind_kit.dart';

Widget wrapWithTheme(Widget child, {Brightness brightness = Brightness.light}) {
  return MaterialApp(
    home: WindTheme(
      data: WindThemeData(brightness: brightness, syncWithSystem: false),
      child: Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: SizedBox(width: 200, child: child),
          ),
        ),
      ),
    ),
  );
}

/// A [testWidgets] that runs with the semantics tree enabled.
///
/// The handle is released inside the body because flutter_test checks for a
/// leaked handle before `tearDown` and `addTearDown` run.
void testWidgetsWithSemantics(String description, WidgetTesterCallback body) {
  testWidgets(description, (WidgetTester tester) async {
    final SemanticsHandle handle = tester.ensureSemantics();
    try {
      await body(tester);
    } finally {
      handle.dispose();
    }
  });
}

/// The days of a 31-day month, the wheel most tests drive.
final List<int> _days = List<int>.generate(31, (int index) => index + 1);

const double _extent = 44;

Color? _colorOf(WidgetTester tester, String text) {
  return tester
      .renderObject<RenderParagraph>(find.text(text))
      .text
      .style
      ?.color;
}

FontWeight? _weightOf(WidgetTester tester, String text) {
  return tester
      .renderObject<RenderParagraph>(find.text(text))
      .text
      .style
      ?.fontWeight;
}

/// Records the type of every haptic the platform channel receives until the
/// test ends.
List<String?> _recordHaptics(WidgetTester tester) {
  final List<String?> haptics = <String?>[];
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (MethodCall call) async {
      if (call.method == 'HapticFeedback.vibrate') {
        haptics.add(call.arguments as String?);
      }
      return null;
    },
  );
  addTearDown(
    () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      null,
    ),
  );
  return haptics;
}

/// Pumps a day wheel whose parent stores every reported value, so a test can
/// assert both the report and the settled position.
Future<List<int>> _pumpControlledDays(
  WidgetTester tester, {
  required int initial,
  List<int>? items,
  bool Function(int day)? isEnabled,
  bool looping = false,
  bool haptics = true,
  String? semanticLabel,
  Brightness brightness = Brightness.light,
}) async {
  final List<int> reported = <int>[];
  int value = initial;
  await tester.pumpWidget(
    wrapWithTheme(
      StatefulBuilder(
        builder: (BuildContext context, StateSetter setState) {
          return WWheelPicker<int>(
            items: items ?? _days,
            value: value,
            isEnabled: isEnabled,
            looping: looping,
            haptics: haptics,
            semanticLabel: semanticLabel,
            onChanged: (int day) {
              reported.add(day);
              setState(() => value = day);
            },
          );
        },
      ),
      brightness: brightness,
    ),
  );
  return reported;
}

void main() {
  setUp(WindParser.clearCache);

  late WindThemeData theme;
  setUpAll(() => theme = WindThemeData());

  group('WWheelPicker rendering', () {
    testWidgets('renders the items around the selected value', (
      WidgetTester tester,
    ) async {
      await _pumpControlledDays(tester, initial: 15);

      expect(find.text('13'), findsOneWidget);
      expect(find.text('15'), findsOneWidget);
      expect(find.text('17'), findsOneWidget);
      expect(find.text('1'), findsNothing);
    });

    testWidgets('sizes the column to itemExtent times visibleItemCount', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        wrapWithTheme(
          WWheelPicker<int>(
            items: _days,
            value: 1,
            itemExtent: 40,
            visibleItemCount: 3,
            onChanged: (_) {},
          ),
        ),
      );

      expect(tester.getSize(find.byType(WWheelPicker<int>)).height, 120);
    });

    testWidgets('styles the centred item with selectedItemClassName', (
      WidgetTester tester,
    ) async {
      await _pumpControlledDays(tester, initial: 15);

      final MaterialColor gray = theme.colors['gray']!;
      expect(_colorOf(tester, '15'), gray[900]);
      expect(_weightOf(tester, '15'), FontWeight.w600);
      expect(_colorOf(tester, '14'), gray[500]);
      expect(_weightOf(tester, '14'), isNot(FontWeight.w600));
    });

    testWidgets('applies the caller classNames', (WidgetTester tester) async {
      await tester.pumpWidget(
        wrapWithTheme(
          WWheelPicker<String>(
            items: const ['Apple', 'Banana', 'Cherry'],
            value: 'Banana',
            onChanged: (_) {},
            itemClassName: 'text-red-500',
            selectedItemClassName: 'text-blue-500',
            selectionClassName: 'bg-green-500',
          ),
        ),
      );

      expect(_colorOf(tester, 'Banana'), theme.colors['blue']![500]);
      expect(_colorOf(tester, 'Apple'), theme.colors['red']![500]);
      final Iterable<BoxDecoration> fills = tester
          .widgetList<DecoratedBox>(
            find.descendant(
              of: find.byType(WWheelPicker<String>),
              matching: find.byType(DecoratedBox),
            ),
          )
          .map((DecoratedBox box) => box.decoration)
          .whereType<BoxDecoration>();
      expect(
        fills.map((BoxDecoration d) => d.color),
        contains(theme.colors['green']![500]),
      );
    });

    testWidgets('renders labels from labelBuilder', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        wrapWithTheme(
          WWheelPicker<int>(
            items: const [1, 2, 3],
            value: 2,
            onChanged: (_) {},
            labelBuilder: (int month) => 'Month $month',
          ),
        ),
      );

      expect(find.text('Month 2'), findsOneWidget);
    });

    testWidgets('starts on the first enabled item when value is null', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        wrapWithTheme(
          WWheelPicker<int>(
            items: _days,
            value: null,
            isEnabled: (int day) => day > 2,
            onChanged: (_) {},
          ),
        ),
      );

      expect(_weightOf(tester, '3'), FontWeight.w600);
    });

    testWidgets('styles disabled items with disabledItemClassName', (
      WidgetTester tester,
    ) async {
      await _pumpControlledDays(
        tester,
        initial: 28,
        isEnabled: (int day) => day <= 28,
      );

      expect(_colorOf(tester, '29'), theme.colors['gray']![300]);
      expect(_colorOf(tester, '27'), theme.colors['gray']![500]);
    });
  });

  group('WWheelPicker interaction', () {
    testWidgets('reports once when a drag settles on the next item', (
      WidgetTester tester,
    ) async {
      final List<int> reported = await _pumpControlledDays(tester, initial: 15);

      await tester.drag(
        find.text('15'),
        const Offset(0, -_extent),
        warnIfMissed: false,
      );
      await tester.pumpAndSettle();

      expect(reported, [16]);
      expect(_weightOf(tester, '16'), FontWeight.w600);
    });

    testWidgets('does not report while the drag is still moving', (
      WidgetTester tester,
    ) async {
      final List<int> reported = await _pumpControlledDays(tester, initial: 15);

      final TestGesture gesture = await tester.startGesture(
        tester.getCenter(find.text('15')),
      );
      await gesture.moveBy(const Offset(0, -_extent));
      await tester.pump();
      await gesture.moveBy(const Offset(0, -_extent));
      await tester.pump();
      expect(reported, isEmpty);

      await gesture.up();
      await tester.pumpAndSettle();
      expect(reported, [17]);
    });

    testWidgets('scrolls with a mouse drag', (WidgetTester tester) async {
      final List<int> reported = await _pumpControlledDays(tester, initial: 15);

      await tester.drag(
        find.text('15'),
        const Offset(0, -_extent),
        kind: PointerDeviceKind.mouse,
        warnIfMissed: false,
      );
      await tester.pumpAndSettle();

      expect(reported, [16]);
    });

    testWidgets('moves without reporting when value changes outside', (
      WidgetTester tester,
    ) async {
      final List<int> reported = <int>[];
      int value = 15;
      late StateSetter setOuter;
      await tester.pumpWidget(
        wrapWithTheme(
          StatefulBuilder(
            builder: (BuildContext context, StateSetter setState) {
              setOuter = setState;
              return WWheelPicker<int>(
                items: _days,
                value: value,
                onChanged: reported.add,
              );
            },
          ),
        ),
      );

      setOuter(() => value = 20);
      await tester.pumpAndSettle();

      expect(_weightOf(tester, '20'), FontWeight.w600);
      expect(reported, isEmpty);
    });

    testWidgets('animates off a disabled item to the nearest enabled one', (
      WidgetTester tester,
    ) async {
      final List<int> reported = await _pumpControlledDays(
        tester,
        initial: 27,
        isEnabled: (int day) => day <= 28,
      );

      await tester.drag(
        find.text('27'),
        const Offset(0, -2 * _extent),
        warnIfMissed: false,
      );
      await tester.pumpAndSettle();

      expect(reported, [28]);
      expect(_weightOf(tester, '28'), FontWeight.w600);
    });

    testWidgets('clamps the selection when items shrink past it', (
      WidgetTester tester,
    ) async {
      final List<int> reported = <int>[];
      List<int> items = _days;
      int value = 31;
      late StateSetter setOuter;
      await tester.pumpWidget(
        wrapWithTheme(
          StatefulBuilder(
            builder: (BuildContext context, StateSetter setState) {
              setOuter = setState;
              return WWheelPicker<int>(
                items: items,
                value: value,
                onChanged: (int day) {
                  reported.add(day);
                  setState(() => value = day);
                },
              );
            },
          ),
        ),
      );

      setOuter(() => items = List<int>.generate(28, (int i) => i + 1));
      await tester.pumpAndSettle();

      expect(reported, [28]);
      expect(_weightOf(tester, '28'), FontWeight.w600);
      expect(find.text('31'), findsNothing);

      // The position is valid again: one item up lands on 27.
      await tester.drag(
        find.text('28'),
        const Offset(0, _extent),
        warnIfMissed: false,
      );
      await tester.pumpAndSettle();
      expect(reported, [28, 27]);
    });

    testWidgets('clamps a looping wheel to the last item on shrink', (
      WidgetTester tester,
    ) async {
      final List<int> reported = <int>[];
      List<int> items = _days;
      late StateSetter setOuter;
      await tester.pumpWidget(
        wrapWithTheme(
          StatefulBuilder(
            builder: (BuildContext context, StateSetter setState) {
              setOuter = setState;
              return WWheelPicker<int>(
                items: items,
                value: 31,
                looping: true,
                onChanged: reported.add,
              );
            },
          ),
        ),
      );

      setOuter(() => items = List<int>.generate(28, (int i) => i + 1));
      await tester.pumpAndSettle();

      expect(reported, [28]);
      expect(_weightOf(tester, '28'), FontWeight.w600);
    });

    testWidgets('animates to a tapped item', (WidgetTester tester) async {
      final List<int> reported = await _pumpControlledDays(tester, initial: 15);

      await tester.tap(find.text('17'), warnIfMissed: false);
      await tester.pumpAndSettle();

      expect(reported, [17]);
    });

    testWidgets('moves exactly one item per mouse wheel notch', (
      WidgetTester tester,
    ) async {
      final List<int> reported = await _pumpControlledDays(tester, initial: 15);

      final TestPointer pointer = TestPointer(1, PointerDeviceKind.mouse);
      final Offset centre = tester.getCenter(find.byType(WWheelPicker<int>));
      await tester.sendEventToBinding(pointer.hover(centre));
      await tester.sendEventToBinding(pointer.scroll(const Offset(0, 300)));
      await tester.pumpAndSettle();
      expect(reported, [16]);

      await tester.sendEventToBinding(pointer.scroll(const Offset(0, -300)));
      await tester.pumpAndSettle();
      expect(reported, [16, 15]);
    });

    testWidgets('wraps around when looping', (WidgetTester tester) async {
      final List<int> reported = await _pumpControlledDays(
        tester,
        initial: 12,
        items: List<int>.generate(12, (int i) => i + 1),
        looping: true,
      );

      await tester.drag(
        find.text('12'),
        const Offset(0, -_extent),
        warnIfMissed: false,
      );
      await tester.pumpAndSettle();

      expect(reported, [1]);
    });

    testWidgets('clicks a selection haptic as the centred item changes', (
      WidgetTester tester,
    ) async {
      final List<String?> haptics = _recordHaptics(tester);

      await _pumpControlledDays(tester, initial: 15);
      await tester.drag(
        find.text('15'),
        const Offset(0, -2 * _extent),
        warnIfMissed: false,
      );
      await tester.pumpAndSettle();

      expect(haptics, isNotEmpty);
      expect(haptics, everyElement('HapticFeedbackType.selectionClick'));
    });

    testWidgets('stays silent when haptics is false', (
      WidgetTester tester,
    ) async {
      final List<String?> haptics = _recordHaptics(tester);

      await _pumpControlledDays(tester, initial: 15, haptics: false);
      await tester.drag(
        find.text('15'),
        const Offset(0, -2 * _extent),
        warnIfMissed: false,
      );
      await tester.pumpAndSettle();

      expect(haptics, isEmpty);
    });
  });

  group('WWheelPicker parent disagreements', () {
    testWidgets('reports a pick again after the parent refused it', (
      WidgetTester tester,
    ) async {
      final List<int> reported = <int>[];
      await tester.pumpWidget(
        wrapWithTheme(
          WWheelPicker<int>(items: _days, value: 3, onChanged: reported.add),
        ),
      );

      await tester.drag(
        find.text('3'),
        const Offset(0, -2 * _extent),
        warnIfMissed: false,
      );
      await tester.pumpAndSettle();
      await tester.drag(
        find.text('5'),
        const Offset(0, 2 * _extent),
        warnIfMissed: false,
      );
      await tester.pumpAndSettle();
      await tester.drag(
        find.text('3'),
        const Offset(0, -2 * _extent),
        warnIfMissed: false,
      );
      await tester.pumpAndSettle();

      expect(reported, [5, 5]);
    });

    testWidgets('steps off the centred item when isEnabled rejects it', (
      WidgetTester tester,
    ) async {
      final List<String?> haptics = _recordHaptics(tester);
      final List<int> reported = <int>[];
      int lastValid = 31;
      late StateSetter setOuter;
      await tester.pumpWidget(
        wrapWithTheme(
          StatefulBuilder(
            builder: (BuildContext context, StateSetter setState) {
              setOuter = setState;
              return WWheelPicker<int>(
                items: _days,
                value: 28,
                isEnabled: (int day) => day <= lastValid,
                onChanged: reported.add,
              );
            },
          ),
        ),
      );

      setOuter(() => lastValid = 27);
      await tester.pumpAndSettle();

      expect(reported, [27]);
      expect(_weightOf(tester, '27'), FontWeight.w600);
      // The parent moved the wheel, not the user's hand.
      expect(haptics, isEmpty);
    });

    testWidgets('steps an initially disabled value to an enabled item', (
      WidgetTester tester,
    ) async {
      final List<String?> haptics = _recordHaptics(tester);
      final List<int> reported = await _pumpControlledDays(
        tester,
        initial: 31,
        isEnabled: (int day) => day <= 28,
      );
      await tester.pumpAndSettle();

      expect(reported, [28]);
      expect(_weightOf(tester, '28'), FontWeight.w600);
      expect(haptics, isEmpty);
    });

    testWidgets('realigns to the value when itemExtent changes', (
      WidgetTester tester,
    ) async {
      final List<int> reported = <int>[];
      double extent = _extent;
      late StateSetter setOuter;
      await tester.pumpWidget(
        wrapWithTheme(
          StatefulBuilder(
            builder: (BuildContext context, StateSetter setState) {
              setOuter = setState;
              return WWheelPicker<int>(
                items: _days,
                value: 15,
                itemExtent: extent,
                onChanged: reported.add,
              );
            },
          ),
        ),
      );

      setOuter(() => extent = 60);
      await tester.pumpAndSettle();

      final double wheelCentre = tester
          .getCenter(find.byType(WWheelPicker<int>))
          .dy;
      expect(tester.getCenter(find.text('15')).dy, closeTo(wheelCentre, 1));
      expect(reported, isEmpty);
    });

    testWidgets('reports a refused pick again after passing other items', (
      WidgetTester tester,
    ) async {
      final List<int> reported = <int>[];
      await tester.pumpWidget(
        wrapWithTheme(
          WWheelPicker<int>(items: _days, value: 3, onChanged: reported.add),
        ),
      );

      await tester.drag(
        find.text('3'),
        const Offset(0, -2 * _extent),
        warnIfMissed: false,
      );
      await tester.pumpAndSettle();
      expect(reported, [5]);

      // One new drag out to 7 and back to 5, with no settle in between.
      final TestGesture gesture = await tester.startGesture(
        tester.getCenter(find.text('5')),
      );
      await gesture.moveBy(const Offset(0, -_extent));
      await tester.pump();
      await gesture.moveBy(const Offset(0, -_extent));
      await tester.pump();
      await gesture.moveBy(const Offset(0, 2 * _extent));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await gesture.up();
      await tester.pumpAndSettle();

      expect(reported, [5, 5]);
    });

    testWidgets('retargets a running follow when value changes again', (
      WidgetTester tester,
    ) async {
      final List<int> reported = <int>[];
      int value = 15;
      late StateSetter setOuter;
      await tester.pumpWidget(
        wrapWithTheme(
          StatefulBuilder(
            builder: (BuildContext context, StateSetter setState) {
              setOuter = setState;
              return WWheelPicker<int>(
                items: _days,
                value: value,
                onChanged: reported.add,
              );
            },
          ),
        ),
      );

      setOuter(() => value = 25);
      // The follow starts after this frame and ticks from the next one.
      await tester.pump();
      await tester.pump();
      // Halfway through the 200 ms ease-in-out: the wheel is passing 20.
      await tester.pump(const Duration(milliseconds: 100));
      expect(_weightOf(tester, '20'), FontWeight.w600);

      // A frame with no time passing, so the new value lands mid-follow.
      setOuter(() => value = 20);
      await tester.pump();
      await tester.pumpAndSettle();

      expect(reported, isEmpty);
      expect(_weightOf(tester, '20'), FontWeight.w600);
    });

    testWidgets('stays silent when value changes to null', (
      WidgetTester tester,
    ) async {
      final List<int> reported = <int>[];
      int? value = 15;
      late StateSetter setOuter;
      await tester.pumpWidget(
        wrapWithTheme(
          StatefulBuilder(
            builder: (BuildContext context, StateSetter setState) {
              setOuter = setState;
              return WWheelPicker<int>(
                items: _days,
                value: value,
                onChanged: reported.add,
              );
            },
          ),
        ),
      );

      setOuter(() => value = null);
      await tester.pumpAndSettle();

      expect(_weightOf(tester, '1'), FontWeight.w600);
      expect(reported, isEmpty);
    });

    testWidgets('drops a queued notch target when a follow takes over', (
      WidgetTester tester,
    ) async {
      final List<int> reported = <int>[];
      int value = 15;
      late StateSetter setOuter;
      await tester.pumpWidget(
        wrapWithTheme(
          StatefulBuilder(
            builder: (BuildContext context, StateSetter setState) {
              setOuter = setState;
              return WWheelPicker<int>(
                items: _days,
                value: value,
                onChanged: reported.add,
              );
            },
          ),
        ),
      );

      final TestPointer pointer = TestPointer(1, PointerDeviceKind.mouse);
      final Offset centre = tester.getCenter(find.byType(WWheelPicker<int>));
      await tester.sendEventToBinding(pointer.hover(centre));
      await tester.sendEventToBinding(pointer.scroll(const Offset(0, 100)));
      setOuter(() => value = 25);
      // The follow starts after this frame and ticks from the next one.
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      // The wheel is near 20 now; the next notch steps on from there.
      await tester.sendEventToBinding(pointer.scroll(const Offset(0, 100)));
      await tester.pumpAndSettle();

      expect(reported, hasLength(1));
      expect(reported.single, greaterThanOrEqualTo(20));
    });

    testWidgets('keeps the remainder of small scroll deltas', (
      WidgetTester tester,
    ) async {
      final List<int> reported = await _pumpControlledDays(tester, initial: 15);

      final TestPointer pointer = TestPointer(1, PointerDeviceKind.mouse);
      final Offset centre = tester.getCenter(find.byType(WWheelPicker<int>));
      await tester.sendEventToBinding(pointer.hover(centre));
      // 44 events of 5 px: 220 px, exactly five item extents of 44 px.
      for (int i = 0; i < 44; i++) {
        await tester.sendEventToBinding(pointer.scroll(const Offset(0, 5)));
      }
      await tester.pumpAndSettle();

      expect(reported, [20]);
    });

    testWidgets('keeps the remainder while the parent acknowledges steps', (
      WidgetTester tester,
    ) async {
      final List<int> reported = await _pumpControlledDays(tester, initial: 15);

      final TestPointer pointer = TestPointer(1, PointerDeviceKind.mouse);
      final Offset centre = tester.getCenter(find.byType(WWheelPicker<int>));
      await tester.sendEventToBinding(pointer.hover(centre));
      // The same 220 px, but every step settles and is written back to value
      // before the next event arrives.
      for (int i = 0; i < 44; i++) {
        await tester.sendEventToBinding(pointer.scroll(const Offset(0, 5)));
        await tester.pumpAndSettle();
      }

      expect(reported, [16, 17, 18, 19, 20]);
    });

    testWidgets('lands on an acknowledged pick that changes itemExtent too', (
      WidgetTester tester,
    ) async {
      final List<int> reported = <int>[];
      int value = 15;
      double extent = _extent;
      await tester.pumpWidget(
        wrapWithTheme(
          StatefulBuilder(
            builder: (BuildContext context, StateSetter setState) {
              return WWheelPicker<int>(
                items: _days,
                value: value,
                itemExtent: extent,
                onChanged: (int day) {
                  reported.add(day);
                  setState(() {
                    value = day;
                    extent = 60;
                  });
                },
              );
            },
          ),
        ),
      );

      await tester.drag(
        find.text('15'),
        const Offset(0, -_extent),
        warnIfMissed: false,
      );
      await tester.pumpAndSettle();

      expect(reported, [16]);
      final double wheelCentre = tester
          .getCenter(find.byType(WWheelPicker<int>))
          .dy;
      expect(tester.getCenter(find.text('16')).dy, closeTo(wheelCentre, 1));
      expect(_weightOf(tester, '16'), FontWeight.w600);
    });

    testWidgets('finishes a follow when itemExtent changes during it', (
      WidgetTester tester,
    ) async {
      final List<int> reported = <int>[];
      int value = 15;
      double extent = _extent;
      late StateSetter setOuter;
      await tester.pumpWidget(
        wrapWithTheme(
          StatefulBuilder(
            builder: (BuildContext context, StateSetter setState) {
              setOuter = setState;
              return WWheelPicker<int>(
                items: _days,
                value: value,
                itemExtent: extent,
                onChanged: reported.add,
              );
            },
          ),
        ),
      );

      setOuter(() => value = 25);
      // The follow starts after this frame and ticks from the next one.
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      setOuter(() => extent = 60);
      await tester.pump();
      await tester.pumpAndSettle();

      expect(reported, isEmpty);
      final double wheelCentre = tester
          .getCenter(find.byType(WWheelPicker<int>))
          .dy;
      expect(tester.getCenter(find.text('25')).dy, closeTo(wheelCentre, 1));
    });

    testWidgets('keeps the drag when value changes under the finger', (
      WidgetTester tester,
    ) async {
      final List<int> reported = <int>[];
      int value = 15;
      late StateSetter setOuter;
      await tester.pumpWidget(
        wrapWithTheme(
          StatefulBuilder(
            builder: (BuildContext context, StateSetter setState) {
              setOuter = setState;
              return WWheelPicker<int>(
                items: _days,
                value: value,
                onChanged: (int day) {
                  reported.add(day);
                  setState(() => value = day);
                },
              );
            },
          ),
        ),
      );

      final TestGesture gesture = await tester.startGesture(
        tester.getCenter(find.text('15')),
      );
      await gesture.moveBy(const Offset(0, -_extent));
      await tester.pump();
      setOuter(() => value = 20);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      await gesture.moveBy(const Offset(0, -_extent));
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();

      expect(reported, [17]);
      expect(_weightOf(tester, '17'), FontWeight.w600);
    });

    testWidgets('stays silent through overlapping value changes', (
      WidgetTester tester,
    ) async {
      final List<String?> haptics = _recordHaptics(tester);
      int value = 15;
      late StateSetter setOuter;
      await tester.pumpWidget(
        wrapWithTheme(
          StatefulBuilder(
            builder: (BuildContext context, StateSetter setState) {
              setOuter = setState;
              return WWheelPicker<int>(
                items: _days,
                value: value,
                onChanged: (_) {},
              );
            },
          ),
        ),
      );

      setOuter(() => value = 20);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      setOuter(() => value = 25);
      await tester.pumpAndSettle();

      expect(_weightOf(tester, '25'), FontWeight.w600);
      expect(haptics, isEmpty);
    });

    testWidgets('steps one item per item extent of small scroll deltas', (
      WidgetTester tester,
    ) async {
      final List<int> reported = await _pumpControlledDays(tester, initial: 15);

      final TestPointer pointer = TestPointer(1, PointerDeviceKind.mouse);
      final Offset centre = tester.getCenter(find.byType(WWheelPicker<int>));
      await tester.sendEventToBinding(pointer.hover(centre));
      // 20 events of 5 px: 100 px in all, two item extents of 44 px.
      for (int i = 0; i < 20; i++) {
        await tester.sendEventToBinding(pointer.scroll(const Offset(0, 5)));
      }
      await tester.pumpAndSettle();

      expect(reported, [17]);
    });
  });

  group('WWheelPicker semantics', () {
    testWidgetsWithSemantics('publishes one adjustable node per column', (
      WidgetTester tester,
    ) async {
      await _pumpControlledDays(tester, initial: 15, semanticLabel: 'Day');

      final SemanticsData data = tester
          .getSemantics(find.bySemanticsLabel('Day'))
          .getSemanticsData();
      expect(data.value, '15');
      expect(data.increasedValue, '16');
      expect(data.decreasedValue, '14');
      expect(data.hasAction(SemanticsAction.increase), isTrue);
      expect(data.hasAction(SemanticsAction.decrease), isTrue);
      expect(find.bySemanticsLabel('16'), findsNothing);
    });

    testWidgetsWithSemantics('increase and decrease move one item', (
      WidgetTester tester,
    ) async {
      final List<int> reported = await _pumpControlledDays(
        tester,
        initial: 15,
        semanticLabel: 'Day',
      );

      tester.semantics.increase(find.semantics.byLabel('Day'));
      await tester.pumpAndSettle();
      expect(reported, [16]);

      tester.semantics.decrease(find.semantics.byLabel('Day'));
      await tester.pumpAndSettle();
      expect(reported, [16, 15]);
    });

    testWidgetsWithSemantics('wraps the neighbours when looping', (
      WidgetTester tester,
    ) async {
      final List<int> reported = await _pumpControlledDays(
        tester,
        initial: 12,
        items: List<int>.generate(12, (int i) => i + 1),
        looping: true,
        semanticLabel: 'Month',
      );

      final SemanticsData data = tester
          .getSemantics(find.bySemanticsLabel('Month'))
          .getSemanticsData();
      expect(data.increasedValue, '1');

      tester.semantics.increase(find.semantics.byLabel('Month'));
      await tester.pumpAndSettle();
      expect(reported, [1]);
    });

    testWidgetsWithSemantics('skips disabled neighbours', (
      WidgetTester tester,
    ) async {
      await _pumpControlledDays(
        tester,
        initial: 28,
        semanticLabel: 'Day',
        isEnabled: (int day) => day <= 28,
      );

      final SemanticsData data = tester
          .getSemantics(find.bySemanticsLabel('Day'))
          .getSemanticsData();
      expect(data.value, '28');
      expect(data.increasedValue, isEmpty);
      expect(data.hasAction(SemanticsAction.increase), isFalse);
      expect(data.decreasedValue, '27');
    });
  });

  group('WWheelPicker dark mode', () {
    testWidgets('resolves the default classes to their dark peers', (
      WidgetTester tester,
    ) async {
      final WindThemeData dark = WindThemeData(brightness: Brightness.dark);
      await _pumpControlledDays(
        tester,
        initial: 28,
        isEnabled: (int day) => day <= 28,
        brightness: Brightness.dark,
      );

      final MaterialColor gray = dark.colors['gray']!;
      expect(_colorOf(tester, '28'), const Color(0xFFFFFFFF));
      expect(_colorOf(tester, '27'), gray[400]);
      expect(_colorOf(tester, '29'), gray[600]);
    });
  });
}

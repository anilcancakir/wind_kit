import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/wind_kit.dart';

/// Helper to wrap widget in MaterialApp with WindTheme
Widget wrapWithTheme(Widget child) {
  return MaterialApp(
    home: WindTheme(
      data: WindThemeData(),
      child: Scaffold(body: Center(child: child)),
    ),
  );
}

/// A fixed-size child that keeps State, so a remount shows as a new instance.
class _Label extends StatefulWidget {
  const _Label();

  @override
  State<_Label> createState() => _LabelState();
}

class _LabelState extends State<_Label> {
  @override
  Widget build(BuildContext context) =>
      const Center(child: SizedBox(key: Key('mark'), width: 100, height: 20));
}

void main() {
  setUp(() {
    WindParser.clearCache();
  });

  double paintedWidth(WidgetTester tester) =>
      tester.getRect(find.byKey(const Key('mark'))).width;

  group('WButton scale', () {
    testWidgets('builds no scale without a scale class', (tester) async {
      await tester.pumpWidget(
        wrapWithTheme(
          WButton(
            className: 'active:opacity-50',
            onTap: () {},
            child: const _Label(),
          ),
        ),
      );

      expect(find.byType(AnimatedScale), findsNothing);
    });

    testWidgets('animates down and back around a press', (tester) async {
      const Size size = Size(160, 48);
      await tester.pumpWidget(
        wrapWithTheme(
          WButton(
            className: 'w-40 h-12 active:scale-[0.97] duration-100',
            onTap: () {},
            child: const _Label(),
          ),
        ),
      );
      final State before = tester.state(find.byType(_Label));
      expect(tester.getSize(find.byType(WButton)), size);

      final TestGesture press = await tester.startGesture(
        tester.getCenter(find.byType(WButton)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(paintedWidth(tester), closeTo(98.5, 0.001));

      await tester.pump(const Duration(milliseconds: 50));
      expect(paintedWidth(tester), closeTo(97, 0.001));
      expect(tester.getSize(find.byType(WButton)), size);

      await press.up();
      await tester.pumpAndSettle();
      expect(paintedWidth(tester), closeTo(100, 0.001));
      expect(tester.state(find.byType(_Label)), same(before));
    });

    testWidgets('snaps without a duration', (tester) async {
      await tester.pumpWidget(
        wrapWithTheme(
          WButton(
            className: 'active:scale-90',
            onTap: () {},
            child: const _Label(),
          ),
        ),
      );
      final TestGesture press = await tester.startGesture(
        tester.getCenter(find.byType(WButton)),
      );
      await tester.pump();

      expect(paintedWidth(tester), closeTo(90, 0.001));
      await press.up();
      await tester.pumpAndSettle();
    });

    testWidgets('lands taps on the outermost pixels', (tester) async {
      int taps = 0;
      await tester.pumpWidget(
        wrapWithTheme(
          WButton(
            className: 'w-40 h-12 active:scale-50 duration-100',
            onTap: () => taps++,
            child: const _Label(),
          ),
        ),
      );
      final Rect box = tester.getRect(find.byType(WButton));

      for (final Offset edge in [
        box.topLeft + const Offset(0.5, 0.5),
        box.bottomRight - const Offset(0.5, 0.5),
      ]) {
        final TestGesture press = await tester.startGesture(edge);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(paintedWidth(tester), closeTo(50, 0.001));
        await press.up();
        // The next press goes down while the button is still scaling back.
        await tester.pump();
      }
      await tester.pumpAndSettle();

      expect(taps, 2);
    });
  });
}

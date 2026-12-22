import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/wind_kit.dart';

/// The logical width of the canvas a scaled app lays itself out on.
const double _canvasWidth = 1440;

const Key _bodyKey = Key('popover-body');

const List<SelectOption<String>> _options = [
  SelectOption(value: 'apple', label: 'Apple'),
  SelectOption(value: 'banana', label: 'Banana'),
];

/// A ten-foot layout: [child] on a 1440 wide canvas painted over the whole
/// window, with a [MediaQuery] that reports the canvas.
class _Scaled extends StatelessWidget {
  const _Scaled({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final MediaQueryData window = MediaQuery.of(context);
    final Size canvas = window.size / (window.size.width / _canvasWidth);

    return FittedBox(
      alignment: Alignment.topLeft,
      child: SizedBox.fromSize(
        size: canvas,
        child: MediaQuery(
          data: window.copyWith(size: canvas),
          child: child,
        ),
      ),
    );
  }
}

/// Where the app's [Overlay] sits relative to the scale.
enum _Arrangement {
  /// The navigator, and so its overlay, is inside the scaled canvas.
  overlayInside,

  /// The scale is applied within a route, below the navigator's overlay.
  overlayOutside,
}

Widget _app(Widget page, {_Arrangement? scaled}) {
  return WindTheme(
    data: WindThemeData(syncWithSystem: false),
    child: MaterialApp(
      builder: scaled == _Arrangement.overlayInside
          ? (context, child) => _Scaled(child: child!)
          : null,
      home: scaled == _Arrangement.overlayOutside
          ? _Scaled(child: Scaffold(body: page))
          : Scaffold(body: page),
    ),
  );
}

/// Places [child] with its top left at ([left], [top]).
Widget _at(double left, double top, Widget child) {
  return Stack(
    children: [Positioned(left: left, top: top, child: child)],
  );
}

/// An [Overlay] of its own that covers [area] of an 800x600 window.
Widget _nestedOverlay(Rect area, Widget child) {
  return _at(
    area.left,
    area.top,
    SizedBox.fromSize(
      size: area.size,
      child: Overlay(
        initialEntries: [OverlayEntry(builder: (context) => child)],
      ),
    ),
  );
}

Widget _select({double width = 597, String? menuClassName}) {
  return SizedBox(
    width: width,
    child: WSelect<String>(
      options: _options,
      onChange: (_) {},
      className: 'w-full p-3 border rounded-lg',
      menuClassName: menuClassName,
    ),
  );
}

Widget _popover({
  Key? key,
  double width = 597,
  double bodyHeight = 300,
  double? bodyWidth,
  double? menuWidth,
  PopoverAlignment alignment = PopoverAlignment.bottomLeft,
}) {
  return WPopover(
    key: key,
    alignment: alignment,
    width: menuWidth,
    className: 'bg-white dark:bg-gray-800',
    triggerBuilder: (context, isOpen, isHovering) =>
        SizedBox(width: width, height: 40, child: const WText('Trigger')),
    contentBuilder: (context, close) => SizedBox(
      key: _bodyKey,
      width: bodyWidth,
      height: bodyHeight,
      child: const SingleChildScrollView(child: WText('Body')),
    ),
  );
}

Future<void> _resize(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  await tester.pumpAndSettle();
}

void _useWindow(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<void> _openSelect(WidgetTester tester) async {
  await tester.tap(find.text('Select an option'));
  await tester.pumpAndSettle();
}

Future<void> _openPopover(WidgetTester tester) async {
  await tester.tap(find.text('Trigger'));
  await tester.pumpAndSettle();
}

Rect _selectTrigger(WidgetTester tester) =>
    tester.getRect(find.byType(WSelect<String>));

Rect _popoverTrigger(WidgetTester tester) => tester.getRect(
  find
      .ancestor(of: find.text('Trigger'), matching: find.byType(SizedBox))
      .first,
);

Rect _menu(WidgetTester tester) => tester.getRect(
  find.ancestor(of: find.text('Apple'), matching: find.byType(Container)).first,
);

Rect _panel(WidgetTester tester) => tester.getRect(find.byKey(_bodyKey));

void main() {
  setUp(WindParser.clearCache);

  for (final _Arrangement scaled in _Arrangement.values) {
    group('under a scaling ancestor (${scaled.name})', () {
      testWidgets('a select menu that fits opens at its trigger (#412)', (
        tester,
      ) async {
        _useWindow(tester, const Size(1920, 1080));
        await tester.pumpWidget(_app(_at(678, 100, _select()), scaled: scaled));
        await _openSelect(tester);

        expect(_menu(tester).left, closeTo(_selectTrigger(tester).left, 0.5));
      });

      testWidgets('a select near the bottom opens upwards (#412)', (
        tester,
      ) async {
        _useWindow(tester, const Size(960, 540));
        await tester.pumpWidget(_app(_at(100, 680, _select()), scaled: scaled));
        await _openSelect(tester);

        expect(
          _menu(tester).bottom,
          lessThanOrEqualTo(_selectTrigger(tester).top),
        );
      });

      testWidgets('a popover that fits opens at its trigger (#412)', (
        tester,
      ) async {
        _useWindow(tester, const Size(1920, 1080));
        await tester.pumpWidget(
          _app(_at(678, 100, _popover()), scaled: scaled),
        );
        await _openPopover(tester);

        expect(_panel(tester).left, closeTo(_popoverTrigger(tester).left, 0.5));
      });

      testWidgets('a popover near the bottom opens upwards (#412)', (
        tester,
      ) async {
        _useWindow(tester, const Size(960, 540));
        await tester.pumpWidget(
          _app(_at(100, 680, _popover()), scaled: scaled),
        );
        await _openPopover(tester);

        expect(
          _panel(tester).bottom,
          lessThanOrEqualTo(_popoverTrigger(tester).top),
        );
      });
    });
  }

  group('a menu left open through a window resize', () {
    Widget select() =>
        _app(_at(240, 100, _select(width: 128, menuClassName: 'w-64')));

    Widget popover() => _app(
      _at(
        280,
        100,
        _popover(
          width: 100,
          menuWidth: 300,
          alignment: PopoverAlignment.bottomCenter,
        ),
      ),
    );

    testWidgets('a select follows a narrower window', (tester) async {
      _useWindow(tester, const Size(1000, 600));
      await tester.pumpWidget(select());
      await _openSelect(tester);

      await _resize(tester, const Size(400, 600));

      expect(_menu(tester).right, closeTo(392, 0.5));
    });

    testWidgets('a select follows a wider window', (tester) async {
      _useWindow(tester, const Size(400, 600));
      await tester.pumpWidget(select());
      await _openSelect(tester);

      await _resize(tester, const Size(1000, 600));

      expect(_menu(tester).left, closeTo(_selectTrigger(tester).left, 0.5));
    });

    testWidgets('a popover follows a narrower window', (tester) async {
      _useWindow(tester, const Size(1000, 600));
      await tester.pumpWidget(popover());
      await _openPopover(tester);

      await _resize(tester, const Size(400, 600));

      expect(_panel(tester).right, closeTo(392, 0.5));
    });

    testWidgets('a popover follows a wider window', (tester) async {
      _useWindow(tester, const Size(400, 600));
      await tester.pumpWidget(popover());
      await _openPopover(tester);

      await _resize(tester, const Size(1000, 600));

      expect(
        _panel(tester).center.dx,
        closeTo(_popoverTrigger(tester).center.dx, 0.5),
      );
    });

    testWidgets('a popover is capped to the height after a rotation', (
      tester,
    ) async {
      _useWindow(tester, const Size(400, 800));
      await tester.pumpWidget(
        _app(_at(16, 100, _popover(width: 100, bodyHeight: 400))),
      );
      await _openPopover(tester);

      await _resize(tester, const Size(800, 400));

      expect(_panel(tester).bottom, closeTo(392, 0.5));
    });
  });

  testWidgets('an open popover moves into an overlay mounted with it', (
    tester,
  ) async {
    _useWindow(tester, const Size(800, 600));
    final GlobalKey key = GlobalKey();
    Widget page({required bool nested}) {
      final Widget popover = _popover(key: key, width: 100);

      return _app(
        nested
            ? _nestedOverlay(const Rect.fromLTWH(0, 0, 800, 600), popover)
            : popover,
      );
    }

    await tester.pumpWidget(page(nested: false));
    await _openPopover(tester);

    await tester.pumpWidget(page(nested: true));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(_panel(tester).top, _popoverTrigger(tester).bottom + 4);
  });

  testWidgets('a scaled popover is no wider than the overlay shows', (
    tester,
  ) async {
    _useWindow(tester, const Size(800, 600));
    await tester.pumpWidget(
      _app(
        SizedBox.expand(
          child: FittedBox(
            child: SizedBox(
              width: 400,
              height: 300,
              child: _at(0, 0, _popover(width: 100, bodyWidth: 700)),
            ),
          ),
        ),
      ),
    );
    await _openPopover(tester);

    expect(_popoverTrigger(tester).width, closeTo(200, 0.5));
    expect(_panel(tester).width, closeTo(800, 0.5));
  });

  group('inside a nested overlay', () {
    testWidgets('a select opens down when the room above is outside it', (
      tester,
    ) async {
      _useWindow(tester, const Size(800, 600));
      await tester.pumpWidget(
        _app(
          _nestedOverlay(
            const Rect.fromLTWH(0, 300, 800, 300),
            _at(16, 50, _select(width: 200)),
          ),
        ),
      );
      await _openSelect(tester);

      expect(
        _menu(tester).top,
        greaterThanOrEqualTo(_selectTrigger(tester).bottom),
      );
    });

    testWidgets('a popover opens down when the room above is outside it', (
      tester,
    ) async {
      _useWindow(tester, const Size(800, 600));
      await tester.pumpWidget(
        _app(
          _nestedOverlay(
            const Rect.fromLTWH(0, 300, 800, 300),
            _at(16, 50, _popover(width: 200, bodyHeight: 250)),
          ),
        ),
      );
      await _openPopover(tester);

      expect(
        _panel(tester).top,
        greaterThanOrEqualTo(_popoverTrigger(tester).bottom),
      );
    });

    testWidgets('a select menu is held inside its right edge', (tester) async {
      _useWindow(tester, const Size(800, 600));
      await tester.pumpWidget(
        _app(
          _nestedOverlay(
            const Rect.fromLTWH(0, 0, 400, 600),
            _at(272, 100, _select(width: 128, menuClassName: 'w-64')),
          ),
        ),
      );
      await _openSelect(tester);

      expect(_menu(tester).right, closeTo(392, 0.5));
    });

    testWidgets('a popover flips at its right edge', (tester) async {
      _useWindow(tester, const Size(800, 600));
      await tester.pumpWidget(
        _app(
          _nestedOverlay(
            const Rect.fromLTWH(0, 0, 400, 600),
            _at(280, 100, _popover(width: 100, menuWidth: 300)),
          ),
        ),
      );
      await _openPopover(tester);

      expect(_panel(tester).right, closeTo(_popoverTrigger(tester).right, 0.5));
    });

    testWidgets('a menu that reaches the window edge is placed as before', (
      tester,
    ) async {
      _useWindow(tester, const Size(800, 600));
      await tester.pumpWidget(
        _app(
          _nestedOverlay(
            const Rect.fromLTWH(200, 0, 600, 600),
            _at(472, 100, _select(width: 128, menuClassName: 'w-64')),
          ),
        ),
      );
      await _openSelect(tester);

      expect(_menu(tester).right, closeTo(792, 0.5));
    });
  });
}

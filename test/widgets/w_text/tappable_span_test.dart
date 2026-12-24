import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/wind_kit.dart';

/// Every glyph of the test font is 10 wide and 10 high at this size.
const String tenPixels = 'text-[10px] leading-[10px] tracking-[0px]';

Widget wrapWithTheme(Widget child, {Map<String, String> aliases = const {}}) {
  return MaterialApp(
    home: WindTheme(
      data: WindThemeData(syncWithSystem: false, aliases: aliases),
      child: Scaffold(
        body: Align(alignment: Alignment.topLeft, child: child),
      ),
    ),
  );
}

RenderParagraph paragraphOf(WidgetTester tester) =>
    tester.renderObject<RenderParagraph>(find.byType(RichText));

List<TextSpan> spansOf(InlineSpan root) {
  final List<TextSpan> spans = [];
  root.visitChildren((InlineSpan span) {
    spans.add(span as TextSpan);
    return true;
  });

  return spans;
}

/// The recognizer of the run drawing exactly [text], or null.
GestureRecognizer? recognizerOf(WidgetTester tester, String text) =>
    spansOf(paragraphOf(tester).text)
        .singleWhere((TextSpan span) => span.text == text)
        .recognizer;

/// The middle of the run [text] on the screen.
Offset centerOf(WidgetTester tester, String text) {
  final RenderParagraph paragraph = paragraphOf(tester);
  final int start = paragraph.text
      .toPlainText(includeSemanticsLabels: false)
      .indexOf(text);
  expect(start, isNonNegative, reason: '"$text" is not drawn');
  final Rect box = paragraph
      .getBoxesForSelection(
        TextSelection(baseOffset: start, extentOffset: start + text.length),
      )
      .first
      .toRect();

  return paragraph.localToGlobal(box.center);
}

/// The colour the run [text] is painted with, null where it inherits one.
Color? colorOf(WidgetTester tester, String text) {
  Color? visit(InlineSpan span, Color? inherited) {
    final Color? color = span.style?.color ?? inherited;
    if (span is! TextSpan) return null;
    if (span.text == text) return color;
    for (final InlineSpan child in span.children ?? const <InlineSpan>[]) {
      final Color? found = visit(child, color);
      if (found != null) return found;
    }
    return null;
  }

  return visit(paragraphOf(tester).text, null);
}

List<SemanticsNode> nodesLabelled(Pattern label) =>
    find.semantics.byLabel(label).evaluate().toList();

void testWidgetsWithSemantics(
  String description,
  Future<void> Function(WidgetTester tester) body,
) {
  testWidgets(description, (tester) async {
    final SemanticsHandle handle = tester.ensureSemantics();
    try {
      await body(tester);
    } finally {
      handle.dispose();
    }
  });
}

/// The tap recognizers created and not disposed since the call.
Set<Object> trackLiveRecognizers() {
  final Set<Object> live = Set.identity();
  void listen(ObjectEvent event) {
    if (event.object is! TapGestureRecognizer) return;
    if (event is ObjectCreated) live.add(event.object);
    if (event is ObjectDisposed) live.remove(event.object);
  }

  FlutterMemoryAllocations.instance.addListener(listen);
  addTearDown(() => FlutterMemoryAllocations.instance.removeListener(listen));

  return live;
}

void main() {
  setUp(WindParser.clearCache);

  group('WSpan', () {
    void open() {}

    test('compares by its label and its callback too', () {
      final span = WSpan('a', onTap: open, semanticsLabel: 'b');

      expect(span, WSpan('a', onTap: open, semanticsLabel: 'b'));
      expect(
        span.hashCode,
        WSpan('a', onTap: open, semanticsLabel: 'b').hashCode,
      );
      expect(span, isNot(WSpan('a', onTap: open)));
      expect(span, isNot(WSpan('a', onTap: () {}, semanticsLabel: 'b')));
    });
  });

  group('WSpan.onTap taps (#453)', () {
    testWidgets('the words call onTap and the words beside them do not', (
      tester,
    ) async {
      int taps = 0;
      await tester.pumpWidget(
        wrapWithTheme(
          WText.rich([
            const WSpan('Read the '),
            WSpan('terms', onTap: () => taps++),
            const WSpan(' first'),
          ], className: tenPixels),
        ),
      );

      await tester.tapAt(centerOf(tester, 'Read the '));
      await tester.tapAt(centerOf(tester, ' first'));
      expect(taps, 0);

      await tester.tapAt(centerOf(tester, 'terms'));
      expect(taps, 1);
    });

    testWidgets('a link that wraps is tappable on both lines', (tester) async {
      int taps = 0;
      await tester.pumpWidget(
        wrapWithTheme(
          SizedBox(
            width: 100,
            child: WText.rich([
              const WSpan('Read '),
              WSpan('terms conditions', onTap: () => taps++),
            ], className: tenPixels),
          ),
        ),
      );

      await tester.tapAt(centerOf(tester, 'terms'));
      await tester.tapAt(centerOf(tester, 'conditions'));

      expect(
        centerOf(tester, 'conditions').dy,
        greaterThan(centerOf(tester, 'terms').dy),
      );
      expect(taps, 2);
    });

    testWidgets('a rebuild during a press calls the new closure once', (
      tester,
    ) async {
      final List<String> calls = [];
      Widget text(String call) => wrapWithTheme(
        WText.rich([WSpan('terms', onTap: () => calls.add(call))]),
      );
      await tester.pumpWidget(text('old'));
      final TestGesture press = await tester.startGesture(
        centerOf(tester, 'terms'),
      );

      await tester.pumpWidget(text('new'));
      await press.up();

      expect(calls, ['new']);
    });

    testWidgets('a press stays on its link when links come in front', (
      tester,
    ) async {
      final List<String> calls = [];
      WSpan link(String text) => WSpan(text, onTap: () => calls.add(text));
      await tester.pumpWidget(
        wrapWithTheme(WText.rich([link('terms'), link('help')])),
      );
      final TestGesture press = await tester.startGesture(
        centerOf(tester, 'terms'),
      );

      await tester.pumpWidget(
        wrapWithTheme(
          WText.rich([
            link('privacy'),
            const WSpan(' and '),
            link('help'),
            link('terms'),
          ]),
        ),
      );
      await press.up();

      expect(calls, ['terms']);
    });

    testWidgets('a press survives a change of the words in place', (
      tester,
    ) async {
      final List<String> calls = [];
      Widget text(String words) => wrapWithTheme(
        WText.rich([
          const WSpan('No code? '),
          WSpan(words, onTap: () => calls.add(words)),
        ]),
      );
      await tester.pumpWidget(text('Resend (3)'));
      final TestGesture press = await tester.startGesture(
        centerOf(tester, 'Resend (3)'),
      );

      await tester.pumpWidget(text('Resend (2)'));
      await press.up();

      expect(calls, ['Resend (2)']);
    });

    testWidgets('a press does not move to a link that reads the same', (
      tester,
    ) async {
      final List<String> calls = [];
      Widget text({required bool firstTappable}) => wrapWithTheme(
        WText.rich([
          WSpan('Remove', onTap: firstTappable ? () => calls.add('1') : null),
          const WSpan(' or '),
          WSpan('Remove', onTap: () => calls.add('2')),
        ]),
      );
      await tester.pumpWidget(text(firstTappable: true));
      final TestGesture press = await tester.startGesture(
        centerOf(tester, 'Remove'),
      );

      await tester.pumpWidget(text(firstTappable: false));
      await press.up();

      expect(calls, isEmpty);
    });

    testWidgets('a press does not move to a new link in its old place', (
      tester,
    ) async {
      final List<String> calls = [];
      WSpan link(String text) => WSpan(text, onTap: () => calls.add(text));
      await tester.pumpWidget(wrapWithTheme(WText.rich([link('Resend (3)')])));
      final TestGesture press = await tester.startGesture(
        centerOf(tester, 'Resend (3)'),
      );

      await tester.pumpWidget(
        wrapWithTheme(WText.rich([link('Privacy'), link('Resend (2)')])),
      );
      await press.up();

      expect(calls, isEmpty);
    });

    testWidgets('a link that loses onTap during a press calls nothing', (
      tester,
    ) async {
      int taps = 0;
      Widget text({required bool tappable}) => wrapWithTheme(
        WText.rich([
          WSpan(
            'terms',
            className: 'active:text-red-500',
            onTap: tappable ? () => taps++ : null,
          ),
          WSpan(' help', onTap: () {}),
        ]),
      );
      await tester.pumpWidget(text(tappable: true));
      final TestGesture press = await tester.startGesture(
        centerOf(tester, 'terms'),
      );
      await tester.pump(kPressTimeout);

      await tester.pumpWidget(text(tappable: false));
      await press.up();

      expect(tester.takeException(), isNull);
      expect(taps, 0);
    });

    testWidgets('the tap does not reach the anchor around the text', (
      tester,
    ) async {
      final List<String> calls = [];
      await tester.pumpWidget(
        wrapWithTheme(
          WAnchor(
            onTap: () => calls.add('anchor'),
            child: WText.rich([
              const WSpan('Read the '),
              WSpan('terms', onTap: () => calls.add('link')),
            ]),
          ),
        ),
      );

      await tester.tapAt(centerOf(tester, 'terms'));
      expect(calls, ['link']);

      await tester.tapAt(centerOf(tester, 'Read the '));
      expect(calls, ['link', 'anchor']);
    });

    testWidgets('a link inside a selectable text is tappable', (tester) async {
      int taps = 0;
      await tester.pumpWidget(
        wrapWithTheme(
          WText.rich(
            [const WSpan('Read the '), WSpan('terms', onTap: () => taps++)],
            className: tenPixels,
            selectable: true,
          ),
        ),
      );
      final Offset start = tester.getTopLeft(find.byType(EditableText));

      await tester.tapAt(start + const Offset(20, 5));
      await tester.pump(kDoubleTapTimeout);
      expect(taps, 0);

      await tester.tapAt(start + const Offset(115, 5));
      await tester.pump(kDoubleTapTimeout);
      expect(taps, 1);
    });

    testWidgets('a rebuild with a new closure keeps the selection', (
      tester,
    ) async {
      Widget text() => wrapWithTheme(
        WText.rich([
          const WSpan('Read the '),
          WSpan('terms', className: 'hover:text-red-500', onTap: () {}),
        ], selectable: true),
      );
      await tester.pumpWidget(text());
      final EditableTextState state = tester.state(find.byType(EditableText));
      state.widget.controller.selection = const TextSelection(
        baseOffset: 0,
        extentOffset: 4,
      );

      await tester.pumpWidget(text());
      final TestGesture mouse = await tester.createGesture(
        kind: PointerDeviceKind.mouse,
      );
      addTearDown(mouse.removePointer);
      await mouse.addPointer(
        location: tester.getCenter(find.byType(EditableText)),
      );
      await mouse.moveTo(
        tester.getRect(find.byType(EditableText)).centerRight -
            const Offset(5, 0),
      );
      await tester.pump();

      expect(
        state.widget.controller.selection,
        const TextSelection(baseOffset: 0, extentOffset: 4),
      );
    });

    testWidgets('a link cut off by truncate or line-clamp takes no tap', (
      tester,
    ) async {
      for (final className in ['truncate', 'line-clamp-1']) {
        int taps = 0;
        await tester.pumpWidget(
          wrapWithTheme(
            SizedBox(
              width: 100,
              child: WText.rich([
                const WSpan('one two three four '),
                WSpan('terms', onTap: () => taps++),
              ], className: '$className $tenPixels'),
            ),
          ),
        );

        final Rect text = tester.getRect(find.byType(RichText));
        for (double x = text.left + 5; x < text.right; x += 10) {
          await tester.tapAt(Offset(x, text.center.dy));
        }
        expect(taps, 0, reason: className);
      }
    });
  });

  group('WSpan.onTap recognizers (#453)', () {
    testWidgets('one per link, kept over rebuilds and disposed on unmount', (
      tester,
    ) async {
      Widget text() => wrapWithTheme(
        WText.rich([
          WSpan('terms', onTap: () {}),
          const WSpan(' and '),
          WSpan('privacy', onTap: () {}),
        ]),
      );
      await tester.pumpWidget(wrapWithTheme(const SizedBox()));
      final Set<Object> live = trackLiveRecognizers();

      await tester.pumpWidget(text());
      final GestureRecognizer? terms = recognizerOf(tester, 'terms');
      final GestureRecognizer? privacy = recognizerOf(tester, 'privacy');
      expect(live, {terms, privacy});
      expect(recognizerOf(tester, ' and '), isNull);

      await tester.pumpWidget(text());
      expect(recognizerOf(tester, 'terms'), same(terms));
      expect(recognizerOf(tester, 'privacy'), same(privacy));
      expect(live, {terms, privacy});

      await tester.pumpWidget(wrapWithTheme(const SizedBox()));
      expect(live, isEmpty);
    });

    testWidgets('disposed with onTap, with the span and while hidden', (
      tester,
    ) async {
      final WSpan help = WSpan('help', onTap: () {});
      final WSpan terms = WSpan('terms', onTap: () {});
      Future<void> pump(List<WSpan> spans, {String? className}) => tester
          .pumpWidget(wrapWithTheme(WText.rich(spans, className: className)));
      await tester.pumpWidget(wrapWithTheme(const SizedBox()));
      final Set<Object> live = trackLiveRecognizers();

      await pump([help, terms]);
      expect(live, hasLength(2));

      await pump([help, const WSpan('terms')]);
      expect(live, {recognizerOf(tester, 'help')});

      await pump([help, terms]);
      expect(live, hasLength(2));

      await pump([help]);
      expect(live, hasLength(1));

      await pump([help, WSpan('terms', className: 'hidden', onTap: () {})]);
      expect(live, hasLength(1));

      await pump([help, terms], className: 'hidden');
      expect(live, isEmpty);

      await pump([help, terms]);
      expect(live, hasLength(2));

      await pump(const [WSpan('help'), WSpan('terms')]);
      expect(live, isEmpty);
    });

    testWidgets('a breakpoint that hides the link disposes its recognizer', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      tester.view.physicalSize = const Size(600, 800);
      await tester.pumpWidget(wrapWithTheme(const SizedBox()));
      final Set<Object> live = trackLiveRecognizers();
      await tester.pumpWidget(
        wrapWithTheme(
          WText.rich([
            const WSpan('Read'),
            WSpan(' terms', className: 'md:hidden', onTap: () {}),
          ]),
        ),
      );
      expect(live, hasLength(1));

      tester.view.physicalSize = const Size(1000, 800);
      await tester.pump();
      expect(live, isEmpty);

      tester.view.physicalSize = const Size(600, 800);
      await tester.pump();
      expect(live, {recognizerOf(tester, ' terms')});
    });

    testWidgets('a paragraph without onTap holds no State and plain spans', (
      tester,
    ) async {
      for (final WText text in const [
        WText('plain'),
        WText.rich([WSpan('a '), WSpan('b', className: 'font-bold')]),
      ]) {
        await tester.pumpWidget(wrapWithTheme(text));

        expect(
          find.descendant(
            of: find.byType(WText),
            matching: find.byWidgetPredicate((w) => w is StatefulWidget),
          ),
          findsNothing,
        );
      }

      final TextSpan drawn =
          tester.widget<Text>(find.byType(Text)).textSpan! as TextSpan;
      expect(
        drawn,
        const TextSpan(
          children: [
            TextSpan(text: 'a '),
            TextSpan(
              text: 'b',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ],
        ),
      );
    });
  });

  group('WSpan.onTap look (#453)', () {
    testWidgets('a mouse shows the click cursor over the link alone', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrapWithTheme(
          WText.rich([const WSpan('Read the '), WSpan('terms', onTap: () {})]),
        ),
      );
      final TestGesture mouse = await tester.createGesture(
        kind: PointerDeviceKind.mouse,
        pointer: 1,
      );
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: centerOf(tester, 'terms'));
      await tester.pump();
      MouseCursor? cursor() =>
          RendererBinding.instance.mouseTracker.debugDeviceActiveCursor(1);
      expect(cursor(), SystemMouseCursors.click);

      await mouse.moveTo(centerOf(tester, 'Read the '));
      await tester.pump();
      expect(cursor(), SystemMouseCursors.basic);
    });

    testWidgets('hover: and active: follow the pointer on the link alone', (
      tester,
    ) async {
      final Color red = WindThemeData().getColor('red', 500)!;
      final Color blue = WindThemeData().getColor('blue', 500)!;
      final Color green = WindThemeData().getColor('green', 500)!;
      int taps = 0;
      await tester.pumpWidget(
        wrapWithTheme(
          WAnchor(
            onTap: () {},
            child: WText.rich([
              const WSpan('Read the '),
              WSpan('terms', className: 'link', onTap: () => taps++),
              const WSpan(' or '),
              WSpan('help', className: 'link', onTap: () {}),
            ]),
          ),
          aliases: const {
            'link':
                'text-green-500 hover:text-blue-500 active:text-red-500 '
                'whitespace-nowrap',
          },
        ),
      );
      final TestGesture mouse = await tester.createGesture(
        kind: PointerDeviceKind.mouse,
      );
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: centerOf(tester, 'Read the '));
      await tester.pumpAndSettle();
      expect(colorOf(tester, 'terms'), green, reason: 'only the anchor is');

      await mouse.moveTo(centerOf(tester, 'terms'));
      await tester.pumpAndSettle();
      expect(colorOf(tester, 'terms'), blue);
      expect(colorOf(tester, 'help'), green);

      await mouse.down(centerOf(tester, 'terms'));
      await tester.pump(kPressTimeout);
      await tester.pump();
      expect(colorOf(tester, 'terms'), red);

      await mouse.up();
      await tester.pumpAndSettle();
      expect(colorOf(tester, 'terms'), blue);
      expect(taps, 1);

      await mouse.moveTo(centerOf(tester, 'help'));
      await tester.pumpAndSettle();
      expect(colorOf(tester, 'terms'), green);
      expect(colorOf(tester, 'help'), blue);
    });

    testWidgets('a mounted link that gains hover: reacts to the pointer', (
      tester,
    ) async {
      final Color red = WindThemeData().getColor('red', 500)!;
      Widget text(String className) => wrapWithTheme(
        WText.rich([
          const WSpan('Read the '),
          WSpan('terms', className: className, onTap: () {}),
        ]),
      );
      await tester.pumpWidget(text('underline'));
      final TestGesture mouse = await tester.createGesture(
        kind: PointerDeviceKind.mouse,
      );
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: centerOf(tester, 'Read the '));

      await tester.pumpWidget(text('underline hover:text-red-500'));
      await mouse.moveTo(centerOf(tester, 'terms'));
      await tester.pumpAndSettle();
      expect(colorOf(tester, 'terms'), red);

      await mouse.moveTo(centerOf(tester, 'Read the '));
      await tester.pumpAndSettle();
      expect(colorOf(tester, 'terms'), isNot(red));

      await tester.pumpWidget(text('underline'));
      await mouse.moveTo(centerOf(tester, 'terms'));
      await tester.pumpWidget(text('underline hover:text-red-500'));
      await tester.pumpAndSettle();
      expect(colorOf(tester, 'terms'), red, reason: 'already under the mouse');
    });

    testWidgets('focus:, disabled: and states: still reach the link', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrapWithTheme(
          WAnchor(
            isDisabled: true,
            child: WText.rich(
              [
                WSpan('a', className: 'disabled:text-red-500', onTap: () {}),
                WSpan('b', className: 'selected:text-blue-500', onTap: () {}),
              ],
              states: const {'selected'},
            ),
          ),
        ),
      );

      expect(colorOf(tester, 'a'), WindThemeData().getColor('red', 500));
      expect(colorOf(tester, 'b'), WindThemeData().getColor('blue', 500));
    });

    testWidgets('the text spacing of the system reaches a labelled span', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrapWithTheme(
          MediaQuery(
            data: const MediaQueryData(lineHeightScaleFactorOverride: 3),
            child: WText.rich([
              WSpan('terms', className: tenPixels, onTap: () {}),
            ]),
          ),
        ),
      );

      expect(paragraphOf(tester).size.height, greaterThanOrEqualTo(30));
    });

    testWidgets('a link that goes under the mouse takes its hover with it', (
      tester,
    ) async {
      Widget text(String className) => wrapWithTheme(
        WText.rich([
          WSpan('terms', className: className, onTap: () {}),
          const WSpan(' first'),
        ]),
      );
      await tester.pumpWidget(text('hover:text-red-500'));
      final TestGesture mouse = await tester.createGesture(
        kind: PointerDeviceKind.mouse,
      );
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: centerOf(tester, 'terms'));
      await tester.pumpAndSettle();

      await tester.pumpWidget(text('hidden hover:text-red-500'));
      await tester.pumpAndSettle();
      await tester.pumpWidget(wrapWithTheme(const SizedBox()));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });
  });

  group('WSpan.onTap semantics (#453)', () {
    testWidgetsWithSemantics('a link with its label and its own tap action', (
      tester,
    ) async {
      final List<String> calls = [];
      Widget text(String call) => wrapWithTheme(
        WText.rich([
          const WSpan('Read the '),
          WSpan(
            'terms',
            semanticsLabel: 'Open the terms',
            onTap: () => calls.add(call),
          ),
          const WSpan(' first.'),
        ]),
      );
      await tester.pumpWidget(text('old'));

      expect(
        nodesLabelled('Open the terms').single,
        isSemantics(label: 'Open the terms', isLink: true, hasTapAction: true),
      );
      for (final words in ['Read the ', ' first.']) {
        expect(
          nodesLabelled(words).single,
          isSemantics(label: words, isLink: false, hasTapAction: false),
        );
      }

      await tester.pumpWidget(text('new'));
      tester.semantics.tap(find.semantics.byLabel('Open the terms'));
      expect(calls, ['new']);
    });

    testWidgetsWithSemantics(
      'without a label the link reads as the words drawn, transform included',
      (tester) async {
        await tester.pumpWidget(
          wrapWithTheme(
            WText.rich([
              WSpan('terms of use', className: 'uppercase', onTap: () {}),
              WSpan('to-do list', className: 'whitespace-nowrap', onTap: () {}),
              WSpan(
                'faq',
                className: 'uppercase',
                semanticsLabel: 'Common questions',
                onTap: () {},
              ),
            ]),
          ),
        );

        for (final label in [
          'TERMS OF USE',
          'to-do list',
          'Common questions',
        ]) {
          expect(
            nodesLabelled(label).single,
            isSemantics(isLink: true, hasTapAction: true),
          );
        }
      },
    );

    for (final tappable in [true, false]) {
      testWidgetsWithSemantics(
        'a change of the label alone is announced, tappable: $tappable',
        (tester) async {
          Widget text(String label) => wrapWithTheme(
            WText.rich([
              const WSpan('It takes '),
              WSpan(
                '3 min',
                semanticsLabel: label,
                onTap: tappable ? () {} : null,
              ),
            ]),
          );
          await tester.pumpWidget(text('3 minutes'));
          expect(nodesLabelled(RegExp('3 minutes')), hasLength(1));

          await tester.pumpWidget(text('three minutes'));

          expect(nodesLabelled(RegExp('3 minutes')), isEmpty);
          expect(nodesLabelled(RegExp('three minutes')), hasLength(1));
        },
      );
    }

    testWidgetsWithSemantics(
      'a label on a span without onTap stays in the one node',
      (tester) async {
        await tester.pumpWidget(
          wrapWithTheme(
            const WText.rich([
              WSpan('It takes '),
              WSpan('3 min', semanticsLabel: '3 minutes'),
            ]),
          ),
        );

        expect(
          nodesLabelled('It takes 3 minutes').single,
          isSemantics(isLink: false, hasTapAction: false),
        );
      },
    );

    testWidgetsWithSemantics(
      'the label of the paragraph and ExcludeSemantics cover the link, '
      'which a pointer still taps',
      (tester) async {
        int taps = 0;
        final List<WSpan> spans = [
          const WSpan('Read the '),
          WSpan('terms', onTap: () => taps++),
        ];
        for (final Widget text in [
          WText.rich(spans, semanticsLabel: 'Read this'),
          ExcludeSemantics(child: WText.rich(spans)),
        ]) {
          taps = 0;
          await tester.pumpWidget(wrapWithTheme(text));

          expect(nodesLabelled(RegExp('terms')), isEmpty);
          expect(
            find.semantics.byAction(SemanticsAction.tap).evaluate(),
            isEmpty,
          );
          await tester.tapAt(centerOf(tester, 'terms'));
          expect(taps, 1);
        }
      },
    );

    testWidgetsWithSemantics('a selectable text keeps the link', (
      tester,
    ) async {
      int taps = 0;
      await tester.pumpWidget(
        wrapWithTheme(
          WText.rich([
            const WSpan('Read the '),
            WSpan('terms', onTap: () => taps++),
          ], selectable: true),
        ),
      );

      expect(
        nodesLabelled('terms').single,
        isSemantics(isLink: true, hasTapAction: true),
      );
      tester.semantics.tap(find.semantics.byLabel('terms'));
      expect(taps, 1);
    });

    testWidgetsWithSemantics(
      'a tappable anchor folds the link in and its own tap wins there',
      (tester) async {
        final List<String> calls = [];
        await tester.pumpWidget(
          wrapWithTheme(
            WAnchor(
              onTap: () => calls.add('anchor'),
              child: WText.rich([
                const WSpan('Read the '),
                WSpan('terms', onTap: () => calls.add('link')),
              ]),
            ),
          ),
        );

        // The one node a platform sees; the parts below are merged into it.
        final SemanticsNode node = find.semantics
            .byPredicate(
              (SemanticsNode node) =>
                  !node.isMergedIntoParent &&
                  node.getSemanticsData().label.contains('terms'),
            )
            .evaluate()
            .single;
        expect(node.getSemanticsData().flagsCollection.isButton, isTrue);
        node.owner!.performAction(node.id, SemanticsAction.tap);
        expect(calls, ['anchor']);
      },
    );

    testWidgetsWithSemantics('a link that is cut off is not announced', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrapWithTheme(
          SizedBox(
            width: 100,
            child: WText.rich([
              const WSpan('one two three four '),
              WSpan('terms', onTap: () {}),
            ], className: 'line-clamp-1 $tenPixels'),
          ),
        ),
      );

      expect(nodesLabelled(RegExp('terms')), isEmpty);
    });

    testWidgets('Tab does not reach a link', (tester) async {
      final FocusNode control = FocusNode();
      addTearDown(control.dispose);
      await tester.pumpWidget(
        wrapWithTheme(
          Column(
            children: [
              WText.rich([WSpan('terms', onTap: () {})]),
              WAnchor(
                focusNode: control,
                onTap: () {},
                child: const WText('Open the terms'),
              ),
            ],
          ),
        ),
      );

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();

      expect(control.hasPrimaryFocus, isTrue);
    });
  });
}

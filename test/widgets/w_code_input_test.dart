import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/src/widgets/w_text_selection.dart';
import 'package:wind_kit/wind_kit.dart';

const Color _rest = Color(0xFF000001);
const Color _focused = Color(0xFF0000FF);
const Color _invalid = Color(0xFFFF0000);
const Color _disabled = Color(0xFF00FF00);

/// One border colour per state, so a test reads a box's state off its paint.
const String _boxClassName =
    'flex-1 h-[60px] border border-[#000001] focus:border-[#0000ff] '
    'error:border-[#ff0000] disabled:border-[#00ff00]';

Widget wrapWithTheme(
  Widget child, {
  double textScale = 1,
  TextDirection? direction,
}) {
  return MaterialApp(
    builder: (BuildContext context, Widget? app) => MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(textScaler: TextScaler.linear(textScale)),
      child: direction == null
          ? app!
          : Directionality(textDirection: direction, child: app!),
    ),
    home: WindTheme(
      data: WindThemeData(syncWithSystem: false),
      child: Scaffold(
        body: Align(alignment: Alignment.topLeft, child: child),
      ),
    ),
  );
}

/// The border colour of every box, in the order they are built.
List<Color> _boxColors(WidgetTester tester) {
  return tester
      .widgetList<DecoratedBox>(
        find.descendant(
          of: find.byType(Row),
          matching: find.byType(DecoratedBox),
        ),
      )
      .map((DecoratedBox box) => box.decoration as BoxDecoration)
      .where((BoxDecoration decoration) => decoration.border != null)
      .map((BoxDecoration decoration) => (decoration.border! as Border).top)
      .map((BorderSide side) => side.color)
      .toList();
}

/// A digit drawn in a box; the field holds text of its own, so `find.text`
/// alone would count it too.
Finder _digit(String digit) =>
    find.descendant(of: find.byType(Row), matching: find.text(digit));

EditableText _field(WidgetTester tester) =>
    tester.widget<EditableText>(find.byType(EditableText));

/// A controller and a focus node that the test owns and disposes.
TextEditingController _controller(String text) {
  final TextEditingController controller = TextEditingController(text: text);
  addTearDown(controller.dispose);

  return controller;
}

FocusNode _node() {
  final FocusNode node = FocusNode();
  addTearDown(node.dispose);

  return node;
}

/// Answers the clipboard calls a paste makes with [text].
void _mockClipboard(WidgetTester tester, String text) {
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (MethodCall call) async => switch (call.method) {
      'Clipboard.getData' => <String, Object?>{'text': text},
      'Clipboard.hasStrings' => <String, Object?>{'value': true},
      _ => null,
    },
  );
  addTearDown(
    () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      null,
    ),
  );
}

/// Presses [key] with Control held, as a paste or a select all shortcut.
Future<void> _control(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.control);
  await tester.sendKeyEvent(key);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.control);
  await tester.pump();
}

/// Matches a selection of all of a six digit code.
final Matcher _wholeCode = isA<TextSelection>()
    .having((TextSelection s) => s.start, 'start', 0)
    .having((TextSelection s) => s.end, 'end', 6);

/// The selection handles the field draws in the overlay, outside its filter.
Iterable<WindTextSelectionHandlePainter> _handles(WidgetTester tester) => tester
    .widgetList<CustomPaint>(find.byType(CustomPaint))
    .map((CustomPaint paint) => paint.painter)
    .whereType<WindTextSelectionHandlePainter>();

void main() {
  setUp(WindParser.clearCache);

  group('WCodeInput', () {
    group('Typing', () {
      testWidgets('takes only ASCII digits, up to the length', (tester) async {
        final TextEditingController code = _controller('');
        await tester.pumpWidget(wrapWithTheme(WCodeInput(controller: code)));

        await tester.enterText(find.byType(EditableText), '48 29-1755');
        await tester.pump();
        expect(code.text, '482917');

        await tester.enterText(find.byType(EditableText), '١٢４５');
        await tester.pump();
        expect(code.text, isEmpty);
      });

      testWidgets('takes a paste from the keyboard', (tester) async {
        _mockClipboard(tester, '48 29-1755');
        final TextEditingController code = _controller('');
        await tester.pumpWidget(
          wrapWithTheme(WCodeInput(controller: code, autofocus: true)),
        );
        await tester.pump();

        await tester.sendKeyDownEvent(LogicalKeyboardKey.control);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyV);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.control);
        await tester.pump();

        expect(code.text, '482917');
      });

      testWidgets('offers Paste on a long press of the empty field', (
        tester,
      ) async {
        _mockClipboard(tester, '482917');
        final TextEditingController code = _controller('');
        await tester.pumpWidget(wrapWithTheme(WCodeInput(controller: code)));

        await tester.longPress(find.byType(WCodeInput));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Paste'));
        await tester.pumpAndSettle();

        expect(code.text, '482917');
      }, variant: TargetPlatformVariant.mobile());

      testWidgets('draws one digit per box', (tester) async {
        await tester.pumpWidget(wrapWithTheme(const WCodeInput(value: '482')));

        expect(_boxColors(tester), hasLength(6));
        for (final String digit in <String>['4', '8', '2']) {
          expect(_digit(digit), findsOneWidget);
        }
      });
    });

    group('Semantics', () {
      testWidgets('publishes one text field and no box or digit', (
        tester,
      ) async {
        final SemanticsHandle handle = tester.ensureSemantics();
        try {
          await tester.pumpWidget(
            wrapWithTheme(
              const WCodeInput(value: '48', semanticLabel: 'Verification code'),
            ),
          );

          expect(
            find.semantics.byPredicate(
              (SemanticsNode node) => node.flagsCollection.isTextField,
            ),
            findsOne,
          );
          expect(
            tester.getSemantics(find.byType(EditableText)),
            isSemantics(
              isTextField: true,
              label: 'Verification code',
              value: '48',
            ),
          );
          for (final String digit in <String>['4', '8']) {
            expect(find.semantics.byLabel(digit), findsNothing);
            expect(find.semantics.byValue(digit), findsNothing);
          }
        } finally {
          handle.dispose();
        }
      });
    });

    group('States', () {
      testWidgets('focus: is on the next box only while focused', (
        tester,
      ) async {
        final FocusNode node = _node();
        await tester.pumpWidget(
          wrapWithTheme(
            WCodeInput(focusNode: node, boxClassName: _boxClassName),
          ),
        );
        expect(_boxColors(tester), everyElement(_rest));

        await tester.enterText(find.byType(EditableText), '48');
        await tester.pump();
        expect(_boxColors(tester), [
          _rest,
          _rest,
          _focused,
          _rest,
          _rest,
          _rest,
        ]);

        await tester.enterText(find.byType(EditableText), '482917');
        await tester.pump();
        expect(_boxColors(tester).last, _focused);
        expect(_boxColors(tester).take(5), everyElement(_rest));

        node.unfocus();
        await tester.pumpAndSettle();
        expect(_boxColors(tester), everyElement(_rest));
      });

      testWidgets('invalid turns error: on for every box', (tester) async {
        await tester.pumpWidget(
          wrapWithTheme(
            const WCodeInput(
              value: '48',
              autofocus: true,
              invalid: true,
              boxClassName: _boxClassName,
            ),
          ),
        );
        await tester.pump();

        expect(_boxColors(tester), everyElement(_invalid));
      });

      testWidgets('the default boxes show focus and refusal', (tester) async {
        final FocusNode node = _node();
        await tester.pumpWidget(wrapWithTheme(WCodeInput(focusNode: node)));
        final Color resting = _boxColors(tester).first;

        node.requestFocus();
        await tester.pump();
        final Color focused = _boxColors(tester).first;
        expect(focused, isNot(resting));

        await tester.pumpWidget(
          wrapWithTheme(WCodeInput(focusNode: node, invalid: true)),
        );
        expect(_boxColors(tester), everyElement(isNot(resting)));
        expect(_boxColors(tester), everyElement(isNot(focused)));
      });

      testWidgets('disabled turns disabled: on and takes no focus', (
        tester,
      ) async {
        final FocusNode node = _node();
        await tester.pumpWidget(
          wrapWithTheme(
            WCodeInput(
              focusNode: node,
              disabled: true,
              boxClassName: _boxClassName,
            ),
          ),
        );

        await tester.tap(find.byType(WCodeInput), warnIfMissed: false);
        await tester.pump();

        expect(node.hasFocus, isFalse);
        expect(_field(tester).readOnly, isTrue);
        expect(_boxColors(tester), everyElement(_disabled));
      });

      testWidgets('the next box holds the caret while focused', (tester) async {
        const Color caret = Color(0xFF123456);
        final Finder carets = find.byWidgetPredicate(
          (Widget widget) =>
              widget is DecoratedBox &&
              (widget.decoration as BoxDecoration).color == caret,
        );
        final FocusNode node = _node();
        await tester.pumpWidget(
          wrapWithTheme(
            WCodeInput(
              focusNode: node,
              caretClassName: 'w-[1px] h-7 bg-[#123456]',
            ),
          ),
        );
        expect(carets, findsNothing);

        await tester.enterText(find.byType(EditableText), '48');
        await tester.pump();
        expect(carets, findsOneWidget);
        expect(
          tester.getCenter(carets).dx,
          greaterThan(tester.getCenter(find.text('8')).dx),
        );

        await tester.enterText(find.byType(EditableText), '482917');
        await tester.pump();
        expect(carets, findsNothing);
      });

      testWidgets('no box is a Tab stop', (tester) async {
        final FocusNode before = _node();
        final FocusNode field = _node();
        final FocusNode after = _node();
        await tester.pumpWidget(
          wrapWithTheme(
            Column(
              children: <Widget>[
                TextButton(
                  focusNode: before,
                  onPressed: () {},
                  child: const Text('before'),
                ),
                WCodeInput(
                  focusNode: field,
                  caretClassName: 'w-[1px] h-7 focus:bg-black',
                ),
                TextButton(
                  focusNode: after,
                  onPressed: () {},
                  child: const Text('after'),
                ),
              ],
            ),
          ),
        );
        before.requestFocus();
        await tester.pump();

        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(field.hasPrimaryFocus, isTrue);

        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(after.hasPrimaryFocus, isTrue);
      });
    });

    group('Insertion point', () {
      Future<TextEditingController> pumpTyped(WidgetTester tester) async {
        final TextEditingController code = _controller('');
        // Narrow boxes, so the second one lies between two digits of the text
        // the field holds, where an unpinned tap would leave the caret.
        await tester.pumpWidget(
          wrapWithTheme(
            SizedBox(width: 240, child: WCodeInput(controller: code)),
          ),
        );
        await tester.enterText(find.byType(EditableText), '4829');
        await tester.pump();

        return code;
      }

      // Offsets only: a tap may leave the other affinity at the same place.
      final Matcher atEnd = isA<TextSelection>()
          .having((TextSelection s) => s.baseOffset, 'baseOffset', 4)
          .having((TextSelection s) => s.extentOffset, 'extentOffset', 4);

      testWidgets('stays at the end after a tap on the second box', (
        tester,
      ) async {
        final TextEditingController code = await pumpTyped(tester);
        final Rect row = tester.getRect(find.byType(WCodeInput));

        // The middle of the second box: 40 px of gaps, six boxes, one gap.
        final double box = (row.width - 40) / 6;
        await tester.tapAt(Offset(row.left + box * 1.5 + 8, row.center.dy));
        await tester.pump(const Duration(seconds: 1));

        expect(code.selection, atEnd);
      });

      testWidgets('stays at the end after arrow keys', (tester) async {
        final TextEditingController code = await pumpTyped(tester);

        await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
        await tester.pump();
        expect(code.selection, atEnd);

        await tester.sendKeyEvent(LogicalKeyboardKey.home);
        await tester.pump();
        expect(code.selection, atEnd);
      });

      // An Android long press selects the word under it, the whole code.
      testWidgets('stays at the end after a long press on iOS', (tester) async {
        final TextEditingController code = await pumpTyped(tester);
        final Rect row = tester.getRect(find.byType(WCodeInput));
        await tester.longPressAt(Offset(row.left + 20, row.center.dy));
        await tester.pumpAndSettle();
        expect(code.selection, atEnd);
      }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

      testWidgets('stays at the end when the keyboard moves it', (
        tester,
      ) async {
        final TextEditingController code = await pumpTyped(tester);

        tester.testTextInput.updateEditingValue(
          const TextEditingValue(
            text: '4829',
            selection: TextSelection(baseOffset: 0, extentOffset: 2),
          ),
        );
        await tester.pump();

        expect(code.selection, atEnd);
      });

      testWidgets('Backspace removes the last digit', (tester) async {
        final TextEditingController code = await pumpTyped(tester);

        await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
        await tester.pump();

        expect(code.text, '482');
      });

      testWidgets('is the end of a caller controller from the start', (
        tester,
      ) async {
        final TextEditingController code = _controller('48')
          ..selection = const TextSelection.collapsed(offset: 0);

        await tester.pumpWidget(wrapWithTheme(WCodeInput(controller: code)));
        await tester.pump();

        expect(code.selection, const TextSelection.collapsed(offset: 2));
      });
    });

    group('The covering field', () {
      testWidgets('paints nothing over the boxes', (tester) async {
        final GlobalKey boundary = GlobalKey();
        await tester.pumpWidget(
          wrapWithTheme(
            RepaintBoundary(
              key: boundary,
              child: const ColoredBox(
                color: Color(0xFFFFFFFF),
                child: WCodeInput(
                  autofocus: true,
                  value: '482917',
                  boxClassName: 'flex-1 h-[60px]',
                  digitClassName: 'text-transparent',
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        // The iOS space bar drag paints a second, grey caret of its own.
        final EditableTextState field = tester.state<EditableTextState>(
          find.byType(EditableText),
        );
        field.updateFloatingCursor(
          RawFloatingCursorPoint(
            state: FloatingCursorDragState.Start,
            offset: Offset.zero,
          ),
        );
        field.updateFloatingCursor(
          RawFloatingCursorPoint(
            state: FloatingCursorDragState.Update,
            offset: const Offset(-30, 0),
          ),
        );
        await tester.pump();

        final RenderRepaintBoundary render =
            boundary.currentContext!.findRenderObject()!
                as RenderRepaintBoundary;
        final ByteData pixels = (await tester.runAsync(() async {
          final ui.Image image = await render.toImage();
          final ByteData? data = await image.toByteData();
          image.dispose();

          return data!;
        }))!;

        expect(pixels.buffer.asUint8List(), everyElement(0xFF));

        field.updateFloatingCursor(
          RawFloatingCursorPoint(state: FloatingCursorDragState.End),
        );
        await tester.pumpAndSettle();
      });

      testWidgets('asks for a one-time code on a digits keyboard', (
        tester,
      ) async {
        await tester.pumpWidget(wrapWithTheme(const WCodeInput()));

        expect(_field(tester).autofillHints, [AutofillHints.oneTimeCode]);
        expect(_field(tester).keyboardType, TextInputType.number);
      });
    });

    group('Layout', () {
      testWidgets('reads left to right in a right-to-left locale', (
        tester,
      ) async {
        await tester.pumpWidget(
          wrapWithTheme(
            const WCodeInput(value: '12'),
            direction: TextDirection.rtl,
          ),
        );

        expect(
          tester.getCenter(find.text('1')).dx,
          lessThan(tester.getCenter(find.text('2')).dx),
        );
      });

      testWidgets('fits 320 px at text scale 2', (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          wrapWithTheme(
            const Padding(
              padding: EdgeInsets.all(16),
              child: WCodeInput(value: '888888', autofocus: true),
            ),
            textScale: 2,
          ),
        );
        await tester.pump();

        expect(tester.takeException(), isNull);
        // Six boxes and five 8 px gaps share the 288 px inside the padding.
        const double boxWidth = (288 - 40) / 6;
        for (final Element digit in find.text('8').evaluate()) {
          final Finder text = find.descendant(
            of: find.byElementPredicate((Element e) => e == digit),
            matching: find.byType(RichText),
          );
          final RenderParagraph paragraph = tester
              .renderObject<RenderParagraph>(text);
          // Scaled down whole, not squeezed into the box and cut off.
          expect(tester.getRect(text).width, lessThanOrEqualTo(boxWidth));
          expect(tester.getRect(text).height, lessThanOrEqualTo(60));
          expect(
            paragraph.size.height,
            greaterThanOrEqualTo(
              paragraph.getMaxIntrinsicHeight(double.infinity),
            ),
          );
          expect(
            paragraph.size.width,
            greaterThanOrEqualTo(
              paragraph.getMaxIntrinsicWidth(double.infinity),
            ),
          );
        }
      });

      testWidgets('takes a flex share of a row', (tester) async {
        await tester.pumpWidget(
          wrapWithTheme(
            const WDiv(
              className: 'flex flex-row w-full',
              children: <Widget>[
                WCodeInput(className: 'flex flex-row flex-1 gap-2'),
                SizedBox(width: 100),
              ],
            ),
          ),
        );

        expect(tester.takeException(), isNull);
        expect(tester.getSize(find.byType(WCodeInput)).width, 700);
      });
    });

    group('Surroundings', () {
      testWidgets('shares no width in a row that scrolls', (tester) async {
        await tester.pumpWidget(
          wrapWithTheme(
            const WCodeInput(
              value: '48',
              className: 'flex flex-row gap-2 overflow-x-auto',
            ),
          ),
        );

        expect(tester.takeException(), isNull);
        expect(_digit('4'), findsOneWidget);
      });

      testWidgets('takes no share of a scrolling parent row', (tester) async {
        await tester.pumpWidget(
          wrapWithTheme(
            const WDiv(
              className: 'flex flex-row overflow-x-auto',
              children: <Widget>[
                WCodeInput(
                  className: 'flex flex-row flex-1 gap-2',
                  boxClassName: 'w-10 h-12',
                ),
              ],
            ),
          ),
        );

        expect(tester.takeException(), isNull);
      });

      testWidgets('takes no share while absolute', (tester) async {
        await tester.pumpWidget(
          wrapWithTheme(
            const WDiv(
              className: 'relative flex flex-row w-full h-20',
              children: <Widget>[
                WCodeInput(
                  className: 'absolute top-0 left-0 flex flex-row flex-1',
                  boxClassName: 'w-10 h-12',
                ),
              ],
            ),
          ),
        );

        expect(tester.takeException(), isNull);
      });

      for (final String row in <String>['justify-between', 'overflow-hidden']) {
        testWidgets('keeps its digits when md:flex-1 turns on, $row', (
          tester,
        ) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = const Size(390, 844);
          addTearDown(tester.view.reset);
          final Widget screen = wrapWithTheme(
            WDiv(
              className: 'flex flex-row w-[300px] $row',
              children: const <Widget>[
                WCodeInput(
                  length: 2,
                  className: 'flex flex-row md:flex-1',
                  boxClassName: 'flex-1 h-12',
                ),
                WDiv(className: 'w-25 h-10'),
              ],
            ),
          );

          // The boxes share the width the row gives, so without the row's own
          // shrink wrap they have no bound to share while the class is off.
          await tester.pumpWidget(screen);
          expect(tester.takeException(), isNull);
          expect(tester.getSize(find.byType(WCodeInput)).width, 150);
          await tester.enterText(find.byType(EditableText), '48');
          await tester.pump();

          tester.view.physicalSize = const Size(900, 844);
          await tester.pumpWidget(screen);
          expect(tester.takeException(), isNull);
          expect(_digit('4'), findsOneWidget);
          expect(_digit('8'), findsOneWidget);
          expect(tester.testTextInput.isVisible, isTrue);
        });
      }

      testWidgets('keeps its digits when md:hidden hides it in a column', (
        tester,
      ) async {
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final Widget screen = wrapWithTheme(
          const SizedBox(
            height: 300,
            child: WDiv(
              className: 'flex flex-col',
              children: <Widget>[
                WCodeInput(length: 2, className: 'flex flex-1 md:hidden'),
              ],
            ),
          ),
        );
        State field() =>
            tester.state(find.byType(EditableText, skipOffstage: false));

        tester.view.physicalSize = const Size(390, 844);
        await tester.pumpWidget(screen);
        expect(tester.takeException(), isNull);
        final State before = field();

        tester.view.physicalSize = const Size(900, 844);
        await tester.pumpWidget(screen);
        expect(tester.takeException(), isNull);
        expect(field(), before);
      });

      for (final String share in <String>['flex-1', 'shrink']) {
        testWidgets('is wrapped once for $share in a row that clips', (
          tester,
        ) async {
          await tester.pumpWidget(
            wrapWithTheme(
              WDiv(
                className: 'flex flex-row w-full overflow-hidden',
                children: <Widget>[
                  WCodeInput(className: 'flex flex-row $share gap-2'),
                  const SizedBox(width: 100),
                ],
              ),
            ),
          );

          expect(tester.takeException(), isNull);
          expect(
            tester.getSize(find.byType(WCodeInput)).width,
            lessThanOrEqualTo(700),
          );
        });
      }
    });

    group('Pasting a whole code', () {
      /// Pumps a focused input holding [text], pastes [clipboard] into it and
      /// returns the code and what each callback reported.
      Future<(String, List<String>, List<String>)> paste(
        WidgetTester tester, {
        required String text,
        required String clipboard,
      }) async {
        _mockClipboard(tester, clipboard);
        final TextEditingController code = _controller(text);
        final List<String> changed = <String>[];
        final List<String> completed = <String>[];
        await tester.pumpWidget(
          wrapWithTheme(
            WCodeInput(
              controller: code,
              autofocus: true,
              onChanged: changed.add,
              onCompleted: completed.add,
            ),
          ),
        );
        await tester.pump();

        await _control(tester, LogicalKeyboardKey.keyV);

        return (code.text, changed, completed);
      }

      testWidgets('replaces the digits already there', (tester) async {
        final (String code, List<String> changed, List<String> completed) =
            await paste(tester, text: '48', clipboard: '482 917');

        expect(code, '482917');
        expect(changed, ['482917']);
        expect(completed, ['482917']);
      });

      testWidgets('replaces a full code', (tester) async {
        final (String code, _, List<String> completed) = await paste(
          tester,
          text: '111111',
          clipboard: '482917',
        );

        expect(code, '482917');
        expect(completed, ['482917']);
      });

      testWidgets('keeps the first digits of a longer one', (tester) async {
        final (String code, _, List<String> completed) = await paste(
          tester,
          text: '48',
          clipboard: '48291755',
        );

        expect(code, '482917');
        expect(completed, ['482917']);
      });

      testWidgets('reports nothing for the code already there', (tester) async {
        final (String code, List<String> changed, List<String> completed) =
            await paste(tester, text: '482917', clipboard: '482917');

        expect(code, '482917');
        expect(changed, isEmpty);
        expect(completed, isEmpty);
      });

      testWidgets('completes once when it arrives twice', (tester) async {
        final (String code, _, List<String> completed) = await paste(
          tester,
          text: '',
          clipboard: '482917',
        );
        await _control(tester, LogicalKeyboardKey.keyV);

        expect(code, '482917');
        expect(completed, ['482917']);
      });

      testWidgets('completes over a selected code that was too long', (
        tester,
      ) async {
        _mockClipboard(tester, '111111');
        final TextEditingController code = _controller('4829175');
        final List<String> completed = <String>[];
        await tester.pumpWidget(
          wrapWithTheme(
            WCodeInput(
              controller: code,
              autofocus: true,
              onCompleted: completed.add,
            ),
          ),
        );
        await tester.pump();

        await _control(tester, LogicalKeyboardKey.keyA);
        await _control(tester, LogicalKeyboardKey.keyV);

        expect(code.text, '111111');
        expect(completed, ['111111']);
      });

      testWidgets('adds fewer digits than the boxes to the end', (
        tester,
      ) async {
        final (String code, _, List<String> completed) = await paste(
          tester,
          text: '48',
          clipboard: '29',
        );

        expect(code, '4829');
        expect(completed, isEmpty);
      });
    });

    group('Selecting the whole code', () {
      Future<(TextEditingController, List<String>)> pumpFull(
        WidgetTester tester,
      ) async {
        final TextEditingController code = _controller('482917');
        final List<String> completed = <String>[];
        await tester.pumpWidget(
          wrapWithTheme(
            WCodeInput(
              controller: code,
              autofocus: true,
              boxClassName: _boxClassName,
              onCompleted: completed.add,
            ),
          ),
        );
        await tester.pump();

        return (code, completed);
      }

      testWidgets('from the menu marks the first box for the next key', (
        tester,
      ) async {
        _mockClipboard(tester, '');
        final (TextEditingController code, _) = await pumpFull(tester);

        await tester.longPress(find.byType(WCodeInput));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Select all'));
        await tester.pumpAndSettle();

        expect(code.selection, _wholeCode);
        expect(_boxColors(tester).first, _focused);
        expect(_boxColors(tester).skip(1), everyElement(_rest));
        expect(_handles(tester), isNotEmpty);
        expect(
          _handles(tester).map((handle) => handle.color.a),
          everyElement(0),
        );
      }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

      testWidgets('with a long press on the digits lets Backspace clear it', (
        tester,
      ) async {
        _mockClipboard(tester, '');
        final (TextEditingController code, _) = await pumpFull(tester);
        final Rect row = tester.getRect(find.byType(WCodeInput));

        await tester.longPressAt(Offset(row.left + 20, row.center.dy));
        await tester.pumpAndSettle();
        expect(code.selection, _wholeCode);
        expect(
          _handles(tester).map((handle) => handle.color.a),
          everyElement(0),
        );

        await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
        await tester.pump();
        expect(code.text, isEmpty);
      });

      testWidgets('with Ctrl+A lets a digit replace it', (tester) async {
        final (TextEditingController code, List<String> completed) =
            await pumpFull(tester);

        await _control(tester, LogicalKeyboardKey.keyA);
        expect(code.selection, _wholeCode);

        tester.testTextInput.updateEditingValue(
          const TextEditingValue(
            text: '5',
            selection: TextSelection.collapsed(offset: 1),
          ),
        );
        await tester.pump();

        expect(code.text, '5');
        expect(completed, isEmpty);
      });
    });

    group('Values set from outside', () {
      testWidgets('are drawn digits only', (tester) async {
        await tester.pumpWidget(wrapWithTheme(const WCodeInput(value: '😀1')));

        expect(tester.takeException(), isNull);
        expect(_digit('1'), findsOneWidget);
      });

      testWidgets('complete nothing when a digit is deleted from a long one', (
        tester,
      ) async {
        final List<String> completed = <String>[];
        await tester.pumpWidget(
          wrapWithTheme(
            WCodeInput(
              value: '4829175',
              autofocus: true,
              onCompleted: completed.add,
            ),
          ),
        );
        await tester.pump();

        await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
        await tester.pump();

        expect(_field(tester).controller.text, '482917');
        expect(completed, isEmpty);
      });

      testWidgets('report nothing when length shrinks below the code', (
        tester,
      ) async {
        final TextEditingController code = _controller('482917');
        final List<String> changed = <String>[];
        final List<String> completed = <String>[];
        Widget build(int length) => wrapWithTheme(
          WCodeInput(
            controller: code,
            autofocus: true,
            length: length,
            boxClassName: _boxClassName,
            onChanged: changed.add,
            onCompleted: completed.add,
          ),
        );

        await tester.pumpWidget(build(6));
        await tester.pumpWidget(build(4));
        await tester.pump();

        expect(tester.takeException(), isNull);
        expect(_boxColors(tester), hasLength(4));
        expect(_digit('9'), findsOneWidget);
        expect(_digit('1'), findsNothing);
        expect(changed, isEmpty);
        expect(completed, isEmpty);

        await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
        await tester.pump();

        expect(code.text, '4829');
        expect(completed, isEmpty);
      });
    });

    group('Controller and focus node', () {
      testWidgets('are not disposed with the widget', (tester) async {
        final TextEditingController code = _controller('48');
        final FocusNode node = _node();
        await tester.pumpWidget(
          wrapWithTheme(WCodeInput(controller: code, focusNode: node)),
        );

        await tester.pumpWidget(wrapWithTheme(const SizedBox()));

        expect(ChangeNotifier.debugAssertNotDisposed(code), isTrue);
        expect(ChangeNotifier.debugAssertNotDisposed(node), isTrue);
      });

      testWidgets('can be swapped', (tester) async {
        final TextEditingController first = _controller('11');
        final TextEditingController second = _controller('22');
        final FocusNode node = _node();
        Widget build(TextEditingController? code, FocusNode? focus) =>
            wrapWithTheme(
              WCodeInput(
                controller: code,
                focusNode: focus,
                boxClassName: _boxClassName,
              ),
            );

        await tester.pumpWidget(build(null, null));
        await tester.pumpWidget(build(first, node));
        expect(_digit('1'), findsNWidgets(2));

        await tester.pumpWidget(build(second, node));
        await tester.pump();
        expect(_digit('2'), findsNWidgets(2));
        first.text = '33';
        await tester.pump();
        expect(_digit('3'), findsNothing);

        await tester.pumpWidget(build(null, null));
        await tester.enterText(find.byType(EditableText), '5');
        await tester.pump();
        expect(_digit('5'), findsOneWidget);
        expect(_boxColors(tester)[1], _focused);
        expect(second.text, '22');

        await tester.pumpWidget(build(second, node));
        node.requestFocus();
        await tester.pump();
        expect(_boxColors(tester)[2], _focused);
        expect(tester.takeException(), isNull);
      });

      testWidgets('redraws a value set from outside', (tester) async {
        final TextEditingController code = _controller('482917');
        await tester.pumpWidget(wrapWithTheme(WCodeInput(controller: code)));
        expect(_digit('4'), findsOneWidget);

        code.clear();
        await tester.pump();

        expect(_digit('4'), findsNothing);
      });

      testWidgets('follows value', (tester) async {
        await tester.pumpWidget(
          wrapWithTheme(const WCodeInput(value: '482917')),
        );
        expect(_digit('4'), findsOneWidget);

        await tester.pumpWidget(wrapWithTheme(const WCodeInput(value: '')));

        expect(_digit('4'), findsNothing);
        expect(_field(tester).controller.text, isEmpty);
      });
    });

    group('Callbacks', () {
      testWidgets('report each edit, and completion once', (tester) async {
        final List<String> changed = <String>[];
        final List<String> completed = <String>[];
        await tester.pumpWidget(
          wrapWithTheme(
            WCodeInput(onChanged: changed.add, onCompleted: completed.add),
          ),
        );

        await tester.enterText(find.byType(EditableText), '48291');
        await tester.pump();
        expect(completed, isEmpty);

        await tester.enterText(find.byType(EditableText), '482917');
        await tester.pump();
        await tester.enterText(find.byType(EditableText), '4829175');
        await tester.pump();

        expect(changed, ['48291', '482917']);
        expect(completed, ['482917']);
      });

      testWidgets('report a pasted code as complete once', (tester) async {
        _mockClipboard(tester, '482917');
        final List<String> completed = <String>[];
        await tester.pumpWidget(
          wrapWithTheme(
            WCodeInput(autofocus: true, onCompleted: completed.add),
          ),
        );
        await tester.pump();

        await tester.sendKeyDownEvent(LogicalKeyboardKey.control);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyV);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.control);
        await tester.pump();

        expect(completed, ['482917']);
      });

      testWidgets('stay silent for a value set from outside', (tester) async {
        final TextEditingController code = _controller('');
        final List<String> completed = <String>[];
        await tester.pumpWidget(
          wrapWithTheme(
            WCodeInput(controller: code, onCompleted: completed.add),
          ),
        );

        code.text = '482917';
        await tester.pump();

        expect(completed, isEmpty);
      });
    });
  });
}

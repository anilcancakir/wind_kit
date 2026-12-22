import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/wind_kit.dart';

const String _message = 'Save changes';
const Key _triggerKey = Key('trigger');

Widget wrapWithTheme(
  Widget child, {
  Brightness brightness = Brightness.light,
  Alignment placement = Alignment.topLeft,
}) {
  return MaterialApp(
    home: WindTheme(
      data: WindThemeData(brightness: brightness, syncWithSystem: false),
      child: Scaffold(
        body: Align(
          alignment: placement,
          child: Padding(padding: const EdgeInsets.all(16), child: child),
        ),
      ),
    ),
  );
}

Widget _tooltip({
  String message = _message,
  String? className,
  PopoverAlignment alignment = PopoverAlignment.bottomCenter,
  Offset offset = const Offset(0, 4),
  Duration hoverDelay = const Duration(milliseconds: 500),
  bool excludeFromSemantics = false,
}) {
  return WTooltip(
    message: message,
    excludeFromSemantics: excludeFromSemantics,
    className: className,
    alignment: alignment,
    offset: offset,
    hoverDelay: hoverDelay,
    child: const SizedBox(
      key: _triggerKey,
      width: 40,
      height: 40,
      child: ColoredBox(color: Color(0x00000000)),
    ),
  );
}

/// Parks a mouse pointer away from the trigger and returns it.
Future<TestGesture> _mouse(WidgetTester tester) async {
  final TestGesture gesture = await tester.createGesture(
    kind: PointerDeviceKind.mouse,
  );
  addTearDown(gesture.removePointer);
  await gesture.addPointer(location: Offset.zero);
  await tester.pump();
  return gesture;
}

/// Hovers the trigger and waits past the default delay and the fade-in.
Future<TestGesture> _showByHover(WidgetTester tester) async {
  final TestGesture gesture = await _mouse(tester);
  await gesture.moveTo(tester.getCenter(find.byKey(_triggerKey)));
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump(const Duration(milliseconds: 200));
  return gesture;
}

/// The colour painted by the nearest decorated box above the tooltip text.
Color? _boxFill(WidgetTester tester) {
  for (final Element element
      in find
          .ancestor(
            of: find.text(_message),
            matching: find.byType(DecoratedBox),
          )
          .evaluate()) {
    final Decoration decoration = (element.widget as DecoratedBox).decoration;
    if (decoration is BoxDecoration && decoration.color != null) {
      return decoration.color;
    }
  }
  return null;
}

/// The rect of the tooltip box, the nearest decorated box above the text.
Rect _boxRect(WidgetTester tester) {
  return tester.getRect(
    find
        .ancestor(of: find.text(_message), matching: find.byType(DecoratedBox))
        .first,
  );
}

/// Two focusable buttons under an ancestor that records every Escape key-down
/// it receives; the first button carries the tooltip, unless [secondMessage]
/// wraps the second one too.
Widget _focusTooltip({
  required FocusNode first,
  required FocusNode next,
  required List<KeyEvent> ancestorEscapes,
  String message = _message,
  String? secondMessage,
}) {
  final Widget nextButton = TextButton(
    focusNode: next,
    onPressed: () {},
    child: const Text('Next'),
  );

  return Focus(
    canRequestFocus: false,
    skipTraversal: true,
    onKeyEvent: (FocusNode node, KeyEvent event) {
      if (event is KeyDownEvent &&
          event.logicalKey == LogicalKeyboardKey.escape) {
        ancestorEscapes.add(event);
      }
      return KeyEventResult.ignored;
    },
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        WTooltip(
          message: message,
          child: TextButton(
            key: _triggerKey,
            focusNode: first,
            onPressed: () {},
            child: const Text('First'),
          ),
        ),
        if (secondMessage == null)
          nextButton
        else
          WTooltip(message: secondMessage, child: nextButton),
      ],
    ),
  );
}

/// A focus node disposed when the test ends.
FocusNode _node(String label) {
  final FocusNode node = FocusNode(debugLabel: label);
  addTearDown(node.dispose);
  return node;
}

/// Pins the highlight strategy for one test and restores it afterwards.
void _highlight(FocusHighlightStrategy strategy) {
  final FocusHighlightStrategy previous =
      FocusManager.instance.highlightStrategy;
  FocusManager.instance.highlightStrategy = strategy;
  addTearDown(() => FocusManager.instance.highlightStrategy = previous);
}

/// Presses Escape, then waits past the fade-out.
Future<void> _escape(WidgetTester tester) async {
  await tester.sendKeyEvent(LogicalKeyboardKey.escape);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 200));
}

/// Sizes the view to [size] at a pixel ratio of 1, so overlay and view
/// coordinates are the same logical pixels.
void _sizeView(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

/// Every node the platform receives that satisfies [test].
List<SemanticsNode> _nodes(
  WidgetTester tester,
  bool Function(SemanticsData data) test,
) {
  final List<SemanticsNode> nodes = [];

  bool visit(SemanticsNode node) {
    if (test(node.getSemanticsData())) {
      nodes.add(node);
    }
    // A merging node already speaks for everything below it.
    if (!node.mergeAllDescendantsIntoThisNode) {
      node.visitChildren(visit);
    }
    return true;
  }

  visit(tester.getSemantics(find.byType(Scaffold)));
  return nodes;
}

/// Every node whose tooltip is [message].
List<SemanticsNode> _carriers(
  WidgetTester tester, [
  String message = _message,
]) {
  return _nodes(tester, (SemanticsData data) => data.tooltip == message);
}

/// Whether the one node that carries [message] is a button.
bool _isOnButton(WidgetTester tester, [String message = _message]) {
  return _carriers(
    tester,
    message,
  ).single.getSemanticsData().flagsCollection.isButton;
}

/// A test with semantics on, whose handle is gone before the leak check.
void _testSemantics(
  String description,
  Future<void> Function(WidgetTester tester) body,
) {
  testWidgets(description, (WidgetTester tester) async {
    final SemanticsHandle handle = tester.ensureSemantics();
    try {
      await body(tester);
    } finally {
      handle.dispose();
    }
  });
}

/// Records the text of every tooltip event sent to the platform, without the
/// blank ones [RawTooltip] sends when it has no text of its own.
List<String> _recordAnnouncements(WidgetTester tester) {
  final List<String> messages = [];
  final TestDefaultBinaryMessenger messenger =
      tester.binding.defaultBinaryMessenger;
  messenger.setMockDecodedMessageHandler<Object?>(
    SystemChannels.accessibility,
    (Object? event) async {
      if (event
          case {'type': 'tooltip', 'data': {'message': final String message}}
          when message.isNotEmpty) {
        messages.add(message);
      }
      return null;
    },
  );
  addTearDown(
    () => messenger.setMockDecodedMessageHandler<Object?>(
      SystemChannels.accessibility,
      null,
    ),
  );
  return messages;
}

void main() {
  setUp(WindParser.clearCache);

  final WindThemeData lightTheme = WindThemeData(brightness: Brightness.light);
  final WindThemeData darkTheme = WindThemeData(brightness: Brightness.dark);

  group('WTooltip', () {
    group('Triggers', () {
      testWidgets('shows the message after the hover delay (#323)', (
        tester,
      ) async {
        await tester.pumpWidget(wrapWithTheme(_tooltip()));
        final TestGesture gesture = await _mouse(tester);

        await gesture.moveTo(tester.getCenter(find.byKey(_triggerKey)));
        await tester.pump(const Duration(milliseconds: 499));
        expect(find.text(_message), findsNothing);

        await tester.pump(const Duration(milliseconds: 1));
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.text(_message), findsOneWidget);
      });

      testWidgets('hides the message after the pointer leaves (#323)', (
        tester,
      ) async {
        await tester.pumpWidget(wrapWithTheme(_tooltip()));
        final TestGesture gesture = await _showByHover(tester);
        expect(find.text(_message), findsOneWidget);

        await gesture.moveTo(const Offset(700, 500));
        await tester.pump(const Duration(milliseconds: 100));
        await tester.pump(const Duration(milliseconds: 200));

        expect(find.text(_message), findsNothing);
      });

      testWidgets(
        'shows on long press and hides after the touch delay (#323)',
        (tester) async {
          await tester.pumpWidget(wrapWithTheme(_tooltip()));

          await tester.longPress(find.byKey(_triggerKey));
          await tester.pump(const Duration(milliseconds: 200));
          expect(find.text(_message), findsOneWidget);

          await tester.pump(const Duration(milliseconds: 1000));
          expect(find.text(_message), findsOneWidget);

          await tester.pump(const Duration(milliseconds: 500));
          await tester.pump(const Duration(milliseconds: 200));
          expect(find.text(_message), findsNothing);
        },
      );
    });

    group('Keyboard', () {
      testWidgets('shows on Tab focus at once and hides on Tab away (#323)', (
        tester,
      ) async {
        final FocusNode first = _node('first');
        final FocusNode next = _node('next');
        await tester.pumpWidget(
          wrapWithTheme(
            _focusTooltip(first: first, next: next, ancestorEscapes: []),
          ),
        );

        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(first.hasPrimaryFocus, isTrue);
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.text(_message), findsOneWidget);

        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        expect(next.hasPrimaryFocus, isTrue);
        expect(find.text(_message), findsNothing);
      });

      testWidgets('ignores a focus in touch highlight mode (#323)', (
        tester,
      ) async {
        _highlight(FocusHighlightStrategy.alwaysTouch);
        final FocusNode first = _node('first');
        final FocusNode next = _node('next');
        await tester.pumpWidget(
          wrapWithTheme(
            _focusTooltip(first: first, next: next, ancestorEscapes: []),
          ),
        );

        first.requestFocus();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(first.hasPrimaryFocus, isTrue);
        expect(find.text(_message), findsNothing);
      });

      testWidgets('keeps the next focused tooltip on Tab between two (#323)', (
        tester,
      ) async {
        _highlight(FocusHighlightStrategy.alwaysTraditional);
        final FocusNode first = _node('first');
        final FocusNode next = _node('next');
        await tester.pumpWidget(
          wrapWithTheme(
            _focusTooltip(
              first: first,
              next: next,
              ancestorEscapes: [],
              secondMessage: 'Discard',
            ),
          ),
        );

        first.requestFocus();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.text(_message), findsOneWidget);

        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(next.hasPrimaryFocus, isTrue);
        expect(find.text(_message), findsNothing);
        expect(find.text('Discard'), findsOneWidget);
      });

      testWidgets(
        'keeps a hovered tooltip open when focus leaves a dismissed one (#323)',
        (tester) async {
          _highlight(FocusHighlightStrategy.alwaysTraditional);
          final FocusNode first = _node('first');
          final FocusNode next = _node('next');
          await tester.pumpWidget(
            wrapWithTheme(
              _focusTooltip(
                first: first,
                next: next,
                ancestorEscapes: [],
                secondMessage: 'Discard',
              ),
            ),
          );
          first.requestFocus();
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 200));
          expect(find.text(_message), findsOneWidget);

          await _escape(tester);
          expect(find.text(_message), findsNothing);

          final TestGesture gesture = await _mouse(tester);
          await gesture.moveTo(tester.getCenter(find.text('Next')));
          await tester.pump(const Duration(milliseconds: 500));
          await tester.pump(const Duration(milliseconds: 200));
          expect(find.text('Discard'), findsOneWidget);

          first.unfocus();
          await tester.pumpAndSettle();

          expect(first.hasFocus, isFalse);
          expect(next.hasFocus, isFalse);
          expect(find.text('Discard'), findsOneWidget);
        },
      );

      testWidgets(
        'keeps a hovered tooltip open on blur, hover then focus (#323)',
        (tester) async {
          _highlight(FocusHighlightStrategy.alwaysTraditional);
          final FocusNode first = _node('first');
          final FocusNode next = _node('next');
          await tester.pumpWidget(
            wrapWithTheme(
              _focusTooltip(first: first, next: next, ancestorEscapes: []),
            ),
          );
          final TestGesture gesture = await _mouse(tester);
          await gesture.moveTo(tester.getCenter(find.byKey(_triggerKey)));
          await tester.pump(const Duration(milliseconds: 500));
          await tester.pump(const Duration(milliseconds: 200));
          first.requestFocus();
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 200));
          expect(find.text(_message), findsOneWidget);

          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pumpAndSettle();

          expect(next.hasPrimaryFocus, isTrue);
          expect(find.text(_message), findsOneWidget);

          await gesture.moveTo(const Offset(700, 500));
          await tester.pumpAndSettle();

          expect(find.text(_message), findsNothing);
        },
      );

      testWidgets(
        'keeps a hovered tooltip open on blur, focus then hover (#323)',
        (tester) async {
          _highlight(FocusHighlightStrategy.alwaysTraditional);
          final FocusNode first = _node('first');
          final FocusNode next = _node('next');
          await tester.pumpWidget(
            wrapWithTheme(
              _focusTooltip(first: first, next: next, ancestorEscapes: []),
            ),
          );
          first.requestFocus();
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 200));
          expect(find.text(_message), findsOneWidget);
          final TestGesture gesture = await _mouse(tester);
          await gesture.moveTo(tester.getCenter(find.byKey(_triggerKey)));
          await tester.pump(const Duration(milliseconds: 600));

          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pumpAndSettle();

          expect(next.hasPrimaryFocus, isTrue);
          expect(find.text(_message), findsOneWidget);

          await gesture.moveTo(const Offset(700, 500));
          await tester.pumpAndSettle();

          expect(find.text(_message), findsNothing);
        },
      );

      testWidgets('hides a hover-shown tooltip on Escape (#323)', (
        tester,
      ) async {
        await tester.pumpWidget(wrapWithTheme(_tooltip()));
        await _showByHover(tester);
        expect(find.text(_message), findsOneWidget);

        await _escape(tester);

        expect(find.text(_message), findsNothing);
      });

      testWidgets(
        'hides a focus-shown tooltip on Escape, then passes Escape on (#323)',
        (tester) async {
          final FocusNode first = _node('first');
          final FocusNode next = _node('next');
          final List<KeyEvent> escapes = [];
          await tester.pumpWidget(
            wrapWithTheme(
              _focusTooltip(first: first, next: next, ancestorEscapes: escapes),
            ),
          );
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 200));
          expect(find.text(_message), findsOneWidget);

          await _escape(tester);
          expect(find.text(_message), findsNothing);
          expect(escapes, isEmpty);

          await _escape(tester);
          expect(escapes, hasLength(1));
          expect(first.hasPrimaryFocus, isTrue);
        },
      );

      testWidgets('passes Escape on while no tooltip was shown (#323)', (
        tester,
      ) async {
        final FocusNode first = _node('first');
        final FocusNode next = _node('next');
        final List<KeyEvent> escapes = [];
        await tester.pumpWidget(
          wrapWithTheme(
            _focusTooltip(first: first, next: next, ancestorEscapes: escapes),
          ),
        );
        next.requestFocus();
        await tester.pump();

        await _escape(tester);

        expect(find.text(_message), findsNothing);
        expect(escapes, hasLength(1));
      });

      testWidgets('keeps focus off the tooltip while it shows (#323)', (
        tester,
      ) async {
        final FocusNode first = _node('first');
        final FocusNode next = _node('next');
        await tester.pumpWidget(
          wrapWithTheme(
            _focusTooltip(first: first, next: next, ancestorEscapes: []),
          ),
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.text(_message), findsOneWidget);

        expect(FocusManager.instance.primaryFocus, same(first));

        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(FocusManager.instance.primaryFocus, same(next));
      });

      testWidgets('shows nothing on Tab focus for an empty message (#323)', (
        tester,
      ) async {
        final FocusNode first = _node('first');
        final FocusNode next = _node('next');
        final List<KeyEvent> escapes = [];
        await tester.pumpWidget(
          wrapWithTheme(
            _focusTooltip(
              first: first,
              next: next,
              ancestorEscapes: escapes,
              message: '',
            ),
          ),
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        expect(first.hasPrimaryFocus, isTrue);
        expect(find.byType(WText), findsNothing);

        await _escape(tester);

        expect(escapes, hasLength(1));
      });

      testWidgets('replaces a shown tooltip without throwing (#323)', (
        tester,
      ) async {
        await tester.pumpWidget(wrapWithTheme(_tooltip()));
        await _showByHover(tester);
        expect(find.text(_message), findsOneWidget);

        await tester.pumpWidget(
          wrapWithTheme(
            WTooltip(
              key: const Key('replacement'),
              message: 'Other',
              child: const SizedBox(width: 40, height: 40),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 200));
        await _escape(tester);

        expect(tester.takeException(), isNull);
        expect(find.text(_message), findsNothing);
      });
    });

    group('Semantics', () {
      testWidgets('reports the message as the child tooltip (#323)', (
        tester,
      ) async {
        final SemanticsHandle handle = tester.ensureSemantics();
        try {
          await tester.pumpWidget(wrapWithTheme(_tooltip()));

          final SemanticsNode node = tester.getSemantics(
            find.byKey(_triggerKey),
          );

          expect(node.getSemanticsData().tooltip, _message);
        } finally {
          handle.dispose();
        }
      });

      testWidgets(
        'exposes no tooltip and no overlay for an empty message (#323)',
        (tester) async {
          final SemanticsHandle handle = tester.ensureSemantics();
          try {
            await tester.pumpWidget(wrapWithTheme(_tooltip(message: '')));
            final TestGesture gesture = await _mouse(tester);
            await gesture.moveTo(tester.getCenter(find.byKey(_triggerKey)));
            await tester.pump(const Duration(milliseconds: 500));
            await tester.pump(const Duration(milliseconds: 200));

            expect(find.byType(WText), findsNothing);
            expect(
              tester
                  .getSemantics(find.byKey(_triggerKey))
                  .getSemanticsData()
                  .tooltip,
              isEmpty,
            );
          } finally {
            handle.dispose();
          }
        },
      );

      final Map<String, Widget> controls = {
        'a WAnchor': WAnchor(onTap: () {}, child: const WText('Nuts')),
        'a labelled WAnchor': WAnchor(
          onTap: () {},
          semanticLabel: 'Add nuts',
          child: const WText('Nuts'),
        ),
        'a WButton': WButton(onTap: () {}, child: const WText('Nuts')),
        'a labelled WButton': WButton(
          onTap: () {},
          semanticLabel: 'Add nuts',
          child: const WIcon(Icons.add),
        ),
        'a placed and scaled WButton': WButton(
          onTap: () {},
          className: 'self-center scale-95 opacity-50',
          child: const WText('Nuts'),
        ),
        'a disabled WButton': WButton(
          onTap: () {},
          disabled: true,
          child: const WText('Nuts'),
        ),
        'a WButton without a callback': const WButton(child: WText('Nuts')),
        'a labelled WButton without a callback': const WButton(
          semanticLabel: 'Add nuts',
          child: WText('Nuts'),
        ),
        'a WCheckbox': WCheckbox(value: true, onChanged: (_) {}),
        'a WSwitch': WSwitch(
          value: true,
          onChanged: (_) {},
          className: 'w-10 h-6',
        ),
        'a WRadio': WRadio<int>(value: 1, groupValue: 2, onChanged: (_) {}),
        'a WPopover with a WButton trigger': WPopover(
          triggerBuilder: (_, _, _) => const WButton(child: WText('Nuts')),
          contentBuilder: (_, _) => const WText('Content'),
        ),
        'a styled WDiv around a WButton': WDiv(
          className: 'p-2 hover:bg-gray-100 dark:hover:bg-gray-800',
          child: WButton(onTap: () {}, child: const WText('Nuts')),
        ),
        'a WAnchor with a nested WAnchor': WAnchor(
          onTap: () {},
          child: WAnchor(onTap: () {}, child: const WText('Nuts')),
        ),
      };

      for (final MapEntry<String, Widget> entry in controls.entries) {
        _testSemantics(
          'puts the message on the button of ${entry.key} (#413)',
          (tester) async {
            SemanticsData button() => _nodes(
              tester,
              (SemanticsData data) => data.flagsCollection.isButton,
            ).single.getSemanticsData();

            await tester.pumpWidget(wrapWithTheme(entry.value));
            final SemanticsData bare = button();

            await tester.pumpWidget(
              wrapWithTheme(WTooltip(message: _message, child: entry.value)),
            );

            expect(_isOnButton(tester), isTrue);
            expect(button().label, bare.label);
            expect(button().flagsCollection, bare.flagsCollection);
            expect(button().actions, bare.actions);
          },
        );
      }

      _testSemantics('runs the tap from the node with the message (#413)', (
        tester,
      ) async {
        int taps = 0;
        await tester.pumpWidget(
          wrapWithTheme(
            WTooltip(
              message: _message,
              child: WAnchor(onTap: () => taps++, child: const WText('Nuts')),
            ),
          ),
        );

        final SemanticsNode carrier = _carriers(tester).single;
        carrier.owner!.performAction(carrier.id, SemanticsAction.tap);

        expect(taps, 1);
      });

      final Map<String, Widget> others = {
        'a WText': const WText('Nuts'),
        'a WIcon': const WIcon(Icons.add),
        'several controls': WDiv(
          className: 'flex',
          children: [
            WButton(onTap: () {}, child: const WText('Less')),
            WButton(onTap: () {}, child: const WText('More')),
          ],
        ),
        'a field with a control inside': WInput(
          placeholder: 'Search',
          suffix: WButton(onTap: () {}, child: const WText('Clear')),
        ),
        'a control whose semantics are replaced': WDiv(
          semanticLabel: 'Nuts',
          child: WButton(onTap: () {}, child: const WText('Add')),
        ),
        'a control whose semantics are excluded': WDiv(
          excludeSemantics: true,
          child: WButton(onTap: () {}, child: const WText('Add')),
        ),
        'a control that is not a W widget': TextButton(
          onPressed: () {},
          child: const Text('Nuts'),
        ),
        'a WPopover with a plain trigger': WPopover(
          triggerBuilder: (_, _, _) => const WText('Nuts'),
          contentBuilder: (_, _) => const WText('Content'),
        ),
      };

      for (final MapEntry<String, Widget> entry in others.entries) {
        _testSemantics('keeps the message around ${entry.key} (#413)', (
          tester,
        ) async {
          await tester.pumpWidget(
            wrapWithTheme(WTooltip(message: _message, child: entry.value)),
          );

          expect(_isOnButton(tester), isFalse);
        });

        _testSemantics('drops the message around ${entry.key} (#413)', (
          tester,
        ) async {
          await tester.pumpWidget(
            wrapWithTheme(
              WTooltip(
                message: _message,
                excludeFromSemantics: true,
                child: entry.value,
              ),
            ),
          );

          expect(_carriers(tester), isEmpty);
        });
      }

      _testSemantics('leaves a button bare for an empty message (#413)', (
        tester,
      ) async {
        await tester.pumpWidget(
          wrapWithTheme(WTooltip(message: '', child: controls['a WButton']!)),
        );

        final SemanticsData button = tester
            .getSemantics(find.byType(WButton))
            .getSemanticsData();

        expect(button.flagsCollection.isButton, isTrue);
        expect(button.label, 'Nuts');
        expect(button.tooltip, isEmpty);
      });

      _testSemantics('moves the message as the child and text change (#413)', (
        tester,
      ) async {
        Future<void> pump(
          Widget child, {
          String message = _message,
          bool excluded = false,
        }) {
          return tester.pumpWidget(
            wrapWithTheme(
              WTooltip(
                message: message,
                excludeFromSemantics: excluded,
                child: child,
              ),
            ),
          );
        }

        final Widget anchor = controls['a WAnchor']!;

        await pump(const WText('Nuts'));
        expect(_isOnButton(tester), isFalse);

        await pump(anchor);
        expect(_isOnButton(tester), isTrue);

        await pump(anchor, excluded: true);
        expect(_carriers(tester), isEmpty);

        await pump(anchor, message: 'Other');
        expect(_carriers(tester), isEmpty);
        expect(_isOnButton(tester, 'Other'), isTrue);

        await pump(const WText('Nuts'));
        expect(_isOnButton(tester), isFalse);
      });

      _testSemantics('keeps the message off an open popover menu (#413)', (
        tester,
      ) async {
        await tester.pumpWidget(
          wrapWithTheme(
            WTooltip(
              message: _message,
              child: WPopover(
                triggerBuilder: (_, _, _) => const WText('Open'),
                contentBuilder: (_, _) =>
                    WButton(onTap: () {}, child: const WText('Item')),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
        expect(find.text('Item'), findsOneWidget);

        expect(_isOnButton(tester), isFalse);
      });

      _testSemantics('follows a control moved to another tooltip (#413)', (
        tester,
      ) async {
        final GlobalKey key = GlobalKey();
        Widget button() =>
            WAnchor(key: key, onTap: () {}, child: const WText('Nuts'));
        Widget pair({required bool swapped}) => wrapWithTheme(
          Column(
            children: [
              WTooltip(
                message: 'A',
                child: swapped ? const WText('Plain') : button(),
              ),
              WTooltip(
                message: 'B',
                child: swapped ? button() : const WText('Plain'),
              ),
            ],
          ),
        );
        String onButton() => _nodes(
          tester,
          (SemanticsData data) => data.flagsCollection.isButton,
        ).single.getSemanticsData().tooltip;

        await tester.pumpWidget(pair(swapped: false));
        expect(onButton(), 'A');

        await tester.pumpWidget(pair(swapped: true));
        expect(onButton(), 'B');
        expect(
          _nodes(tester, (SemanticsData data) => data.tooltip == 'A'),
          hasLength(1),
        );
      });

      _testSemantics('gives each nested tooltip its own node (#413)', (
        tester,
      ) async {
        await tester.pumpWidget(
          wrapWithTheme(
            WTooltip(
              message: _message,
              child: WTooltip(message: 'Inner', child: controls['a WButton']!),
            ),
          ),
        );

        expect(_isOnButton(tester), isFalse);
        expect(_isOnButton(tester, 'Inner'), isTrue);
      });

      _testSemantics('announces the message once when it shows (#413)', (
        tester,
      ) async {
        final List<String> announced = _recordAnnouncements(tester);
        await tester.pumpWidget(wrapWithTheme(_tooltip()));

        await _showByHover(tester);

        expect(announced, [_message]);
      });

      _testSemantics('announces nothing when excluded (#413)', (tester) async {
        final List<String> announced = _recordAnnouncements(tester);
        await tester.pumpWidget(
          wrapWithTheme(_tooltip(excludeFromSemantics: true)),
        );

        await _showByHover(tester);

        expect(find.text(_message), findsOneWidget);
        expect(announced, isEmpty);
      });
    });

    group('Styling', () {
      testWidgets('paints the box with gray-900 in light mode (#323)', (
        tester,
      ) async {
        await tester.pumpWidget(wrapWithTheme(_tooltip()));
        await _showByHover(tester);

        expect(_boxFill(tester), lightTheme.colors['gray']![900]);
      });

      testWidgets('paints the box with gray-100 in dark mode (#323)', (
        tester,
      ) async {
        await tester.pumpWidget(
          wrapWithTheme(_tooltip(), brightness: Brightness.dark),
        );
        await _showByHover(tester);

        expect(_boxFill(tester), darkTheme.colors['gray']![100]);
      });

      testWidgets('replaces the default fill with a custom className (#323)', (
        tester,
      ) async {
        await tester.pumpWidget(
          wrapWithTheme(
            _tooltip(className: 'bg-red-500 dark:bg-red-500 text-xs px-2 py-1'),
          ),
        );
        await _showByHover(tester);

        expect(_boxFill(tester), lightTheme.colors['red']![500]);
      });

      testWidgets('shrink-wraps a short message (#323)', (tester) async {
        await tester.pumpWidget(wrapWithTheme(_tooltip()));
        await _showByHover(tester);

        final Finder box = find
            .ancestor(
              of: find.text(_message),
              matching: find.byType(DecoratedBox),
            )
            .first;

        expect(tester.getSize(box).width, lessThan(200));
        expect(
          tester.getSize(box).width,
          lessThan(tester.view.physicalSize.width / 2),
        );
      });
    });

    group('Position', () {
      const Offset gap = Offset(6, 10);

      for (final PopoverAlignment alignment in PopoverAlignment.values) {
        testWidgets('places the box for $alignment (#323)', (tester) async {
          _sizeView(tester, const Size(800, 600));
          await tester.pumpWidget(
            wrapWithTheme(
              _tooltip(alignment: alignment, offset: gap),
              placement: Alignment.center,
            ),
          );
          await _showByHover(tester);

          final Rect child = tester.getRect(find.byKey(_triggerKey));
          final Rect box = _boxRect(tester);
          final String name = alignment.name;

          if (name.startsWith('bottom')) {
            expect(box.top, closeTo(child.bottom + gap.dy, 0.01));
          } else {
            expect(box.bottom, closeTo(child.top - gap.dy, 0.01));
          }

          if (name.endsWith('Left')) {
            expect(box.left, closeTo(child.left + gap.dx, 0.01));
          } else if (name.endsWith('Right')) {
            expect(box.right, closeTo(child.right + gap.dx, 0.01));
          } else {
            expect(box.center.dx, closeTo(child.center.dx + gap.dx, 0.01));
          }
        });
      }

      testWidgets(
        'keeps the box inside a narrow view at the right edge (#323)',
        (tester) async {
          _sizeView(tester, const Size(300, 600));
          await tester.pumpWidget(
            wrapWithTheme(_tooltip(), placement: Alignment.centerRight),
          );
          await _showByHover(tester);

          final Rect box = _boxRect(tester);

          expect(box.left, greaterThanOrEqualTo(0));
          expect(box.right, lessThanOrEqualTo(300));
        },
      );

      testWidgets(
        'keeps the box inside a narrow view at the left edge (#323)',
        (tester) async {
          _sizeView(tester, const Size(300, 600));
          await tester.pumpWidget(
            wrapWithTheme(_tooltip(), placement: Alignment.centerLeft),
          );
          await _showByHover(tester);

          final Rect box = _boxRect(tester);

          expect(box.left, greaterThanOrEqualTo(0));
          expect(box.right, lessThanOrEqualTo(300));
        },
      );

      testWidgets(
        'opens below a top-aligned tooltip with no room above (#323)',
        (tester) async {
          _sizeView(tester, const Size(800, 600));
          await tester.pumpWidget(
            wrapWithTheme(
              _tooltip(alignment: PopoverAlignment.topCenter),
              placement: Alignment.topCenter,
            ),
          );
          await _showByHover(tester);

          final Rect child = tester.getRect(find.byKey(_triggerKey));

          expect(_boxRect(tester).top, closeTo(child.bottom + 4, 0.01));
        },
      );

      testWidgets(
        'opens above a bottom-aligned tooltip with no room below (#323)',
        (tester) async {
          _sizeView(tester, const Size(800, 600));
          await tester.pumpWidget(
            wrapWithTheme(_tooltip(), placement: Alignment.bottomCenter),
          );
          await _showByHover(tester);

          final Rect child = tester.getRect(find.byKey(_triggerKey));

          expect(_boxRect(tester).bottom, closeTo(child.top - 4, 0.01));
        },
      );

      testWidgets('keeps a box taller than both sides inside the view (#323)', (
        tester,
      ) async {
        _sizeView(tester, const Size(800, 200));
        await tester.pumpWidget(
          wrapWithTheme(
            _tooltip(className: 'bg-gray-900 dark:bg-gray-100 h-36 px-2'),
            placement: Alignment.center,
          ),
        );
        await _showByHover(tester);

        final Rect box = _boxRect(tester);

        expect(box.height, greaterThan(72));
        expect(box.top, greaterThanOrEqualTo(8));
        expect(box.bottom, lessThanOrEqualTo(200 - 8));
      });

      testWidgets('shrinks a box taller than the view to fit it (#323)', (
        tester,
      ) async {
        _sizeView(tester, const Size(800, 200));
        await tester.pumpWidget(
          wrapWithTheme(
            _tooltip(className: 'bg-gray-900 dark:bg-gray-100 h-72 px-2'),
            placement: Alignment.center,
          ),
        );
        await _showByHover(tester);

        final Rect box = _boxRect(tester);

        expect(box.top, greaterThanOrEqualTo(8));
        expect(box.bottom, lessThanOrEqualTo(200 - 8));
      });

      testWidgets('scrolls a message taller than the view (#323)', (
        tester,
      ) async {
        _sizeView(tester, const Size(800, 120));
        await tester.pumpWidget(
          wrapWithTheme(
            _tooltip(
              message: List<String>.filled(30, 'Line').join('\n'),
              className: 'bg-gray-900 dark:bg-gray-100 text-xs px-2 py-1',
            ),
            placement: Alignment.center,
          ),
        );
        final TestGesture gesture = await _mouse(tester);
        await gesture.moveTo(tester.getCenter(find.byKey(_triggerKey)));
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pump(const Duration(milliseconds: 200));

        final Finder box = find
            .ancestor(
              of: find.byType(SingleChildScrollView),
              matching: find.byType(DecoratedBox),
            )
            .first;

        expect(tester.getRect(box).top, greaterThanOrEqualTo(8));
        expect(tester.getRect(box).bottom, lessThanOrEqualTo(120 - 8));
        expect(
          tester
              .state<ScrollableState>(find.byType(Scrollable))
              .position
              .maxScrollExtent,
          greaterThan(0),
        );
      });
    });

    group('Scrolling', () {
      final String tallMessage = List<String>.filled(30, 'Line').join('\n');

      testWidgets(
        'leaves an inherited primary scroll controller alone (#323)',
        (tester) async {
          debugDefaultTargetPlatformOverride = TargetPlatform.android;
          try {
            _sizeView(tester, const Size(800, 120));
            final ScrollController page = ScrollController();
            addTearDown(page.dispose);
            await tester.pumpWidget(
              wrapWithTheme(
                PrimaryScrollController(
                  controller: page,
                  child: _tooltip(message: tallMessage),
                ),
                placement: Alignment.center,
              ),
            );
            final TestGesture gesture = await _mouse(tester);
            await gesture.moveTo(tester.getCenter(find.byKey(_triggerKey)));
            await tester.pump(const Duration(milliseconds: 500));
            await tester.pump(const Duration(milliseconds: 200));
            expect(find.byType(SingleChildScrollView), findsOneWidget);

            expect(page.positions, isEmpty);
          } finally {
            debugDefaultTargetPlatformOverride = null;
          }
        },
      );

      testWidgets('stays open while a touch drag scrolls the message (#323)', (
        tester,
      ) async {
        _sizeView(tester, const Size(800, 120));
        await tester.pumpWidget(
          wrapWithTheme(
            _tooltip(message: tallMessage),
            placement: Alignment.center,
          ),
        );
        await tester.longPress(find.byKey(_triggerKey));
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.byType(SingleChildScrollView), findsOneWidget);

        await tester.drag(
          find.byType(SingleChildScrollView),
          const Offset(0, -40),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));

        expect(find.byType(SingleChildScrollView), findsOneWidget);
        expect(
          tester
              .state<ScrollableState>(find.byType(Scrollable))
              .position
              .pixels,
          greaterThan(0),
        );
      });

      testWidgets('dismisses on a tap outside once the message fits (#323)', (
        tester,
      ) async {
        _sizeView(tester, const Size(800, 120));
        await tester.pumpWidget(
          wrapWithTheme(
            _tooltip(message: tallMessage),
            placement: Alignment.center,
          ),
        );
        await tester.longPress(find.byKey(_triggerKey));
        await tester.pump(const Duration(milliseconds: 200));
        await _escape(tester);
        expect(find.byType(SingleChildScrollView), findsNothing);

        _sizeView(tester, const Size(800, 2000));
        await tester.pump();
        await tester.longPress(find.byKey(_triggerKey));
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.byType(SingleChildScrollView), findsOneWidget);

        await tester.tapAt(const Offset(10, 10));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(find.byType(SingleChildScrollView), findsNothing);
      });

      testWidgets('still dismisses a short tooltip on a tap outside (#323)', (
        tester,
      ) async {
        await tester.pumpWidget(wrapWithTheme(_tooltip()));
        await tester.longPress(find.byKey(_triggerKey));
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.text(_message), findsOneWidget);

        await tester.tapAt(const Offset(500, 400));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(find.text(_message), findsNothing);
      });
    });

    group('Focus', () {
      testWidgets('refuses focus on a focus-styled tooltip box (#323)', (
        tester,
      ) async {
        await tester.pumpWidget(
          wrapWithTheme(
            _tooltip(className: 'bg-gray-900 focus:ring-2 text-xs px-2 py-1'),
          ),
        );
        await _showByHover(tester);
        expect(find.text(_message), findsOneWidget);

        final FocusNode box = Focus.of(tester.element(find.text(_message)));
        box.requestFocus();
        await tester.pump();

        expect(box.canRequestFocus, isFalse);
        expect(box.hasFocus, isFalse);
      });
    });
  });
}

@TestOn('mac-os || linux')
library;

import 'dart:convert';
import 'dart:ffi';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' hide Size;
import 'package:wind_kit/wind_kit.dart';

/// Moves the local zone of this test process to [zone].
///
/// `flutter test` runs each file in a process of its own, so no other file sees
/// it. Without it these cases would prove nothing on a machine whose zone has
/// no clock changes.
void _useLocalZone(String zone) {
  final DynamicLibrary libc = DynamicLibrary.process();
  final malloc = libc
      .lookupFunction<
        Pointer<Uint8> Function(Size),
        Pointer<Uint8> Function(int)
      >('malloc');
  final free = libc
      .lookupFunction<
        Void Function(Pointer<Uint8>),
        void Function(Pointer<Uint8>)
      >('free');
  final setenv = libc
      .lookupFunction<
        Int Function(Pointer<Uint8>, Pointer<Uint8>, Int),
        int Function(Pointer<Uint8>, Pointer<Uint8>, int)
      >('setenv');
  final tzset = libc.lookupFunction<Void Function(), void Function()>('tzset');

  Pointer<Uint8> cString(String text) {
    final List<int> bytes = <int>[...utf8.encode(text), 0];
    final Pointer<Uint8> pointer = malloc(bytes.length);
    pointer.asTypedList(bytes.length).setAll(0, bytes);

    return pointer;
  }

  final Pointer<Uint8> name = cString('TZ');
  final Pointer<Uint8> value = cString(zone);
  setenv(name, value, 1);
  tzset();
  free(name);
  free(value);
}

/// New York: 01:00 repeats on 2026-11-01 and 02:00 is skipped on 2027-03-14.
void main() {
  setUpAll(() => _useLocalZone('America/New_York'));

  setUp(WindParser.clearCache);

  /// The day numbers of the open grid, in reading order.
  List<String> days(WidgetTester tester) => [
    for (final WText text in tester.widgetList<WText>(find.byType(WText)))
      if (RegExp(r'^\d{1,2}$').hasMatch(text.data)) text.data,
  ];

  List<String> run(int first, int last) => [
    for (int day = first; day <= last; day++) '$day',
  ];

  Future<void> open(WidgetTester tester, WDatePicker picker) async {
    await tester.pumpWidget(
      MaterialApp(
        home: WindTheme(
          data: WindThemeData(syncWithSystem: false),
          child: Scaffold(
            body: Align(alignment: Alignment.topLeft, child: picker),
          ),
        ),
      ),
    );
    await tester.tap(find.byType(WDatePicker));
    await tester.pumpAndSettle();
  }

  test('the local zone of this process is New York', () {
    expect(DateTime(2026, 7).timeZoneOffset, const Duration(hours: -4));
    expect(DateTime(2026, 12).timeZoneOffset, const Duration(hours: -5));
  });

  group('WDatePicker in a zone with clock changes', () {
    testWidgets('shows each day of an autumn month once', (tester) async {
      await open(tester, WDatePicker(value: DateTime(2026, 11, 10)));

      expect(days(tester), [...run(26, 31), ...run(1, 30), ...run(1, 6)]);
    });

    testWidgets('shows each day of a spring month once', (tester) async {
      await open(tester, WDatePicker(value: DateTime(2027, 3, 10)));

      expect(days(tester), [...run(1, 31), ...run(1, 11)]);
    });

    testWidgets('starts the grid on a Monday across a clock change', (
      tester,
    ) async {
      // December 2026 is reached from November through the header.
      await open(tester, WDatePicker(value: DateTime(2026, 11, 10)));
      await tester.tap(find.byIcon(Icons.chevron_right));
      await tester.pumpAndSettle();

      expect(days(tester), [...run(30, 30), ...run(1, 31), ...run(1, 10)]);
    });

    testWidgets('hands out the tapped day at midnight', (tester) async {
      DateTime? picked;
      await open(
        tester,
        WDatePicker(
          value: DateTime(2026, 11, 10),
          onChanged: (DateTime date) => picked = date,
        ),
      );
      await tester.tap(find.text('15'));

      expect(picked, DateTime(2026, 11, 15));
    });

    testWidgets('ends a range on the tapped day', (tester) async {
      DateRange? picked;
      await open(
        tester,
        WDatePicker(
          mode: WDatePickerMode.range,
          range: DateRange(start: DateTime(2027, 3, 10)),
          onRangeChanged: (DateRange range) => picked = range,
        ),
      );
      await tester.tap(find.text('13'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('15'));

      expect(picked?.start, DateTime(2027, 3, 13));
      expect(picked?.end, DateTime(2027, 3, 15));
    });

    testWidgets('keeps the tapped day and the time in dateTime mode', (
      tester,
    ) async {
      DateTime? picked;
      await open(
        tester,
        WDatePicker(
          mode: WDatePickerMode.dateTime,
          value: DateTime(2027, 3, 10, 9, 30),
          onChanged: (DateTime date) => picked = date,
        ),
      );
      await tester.tap(find.text('14'));

      expect(picked, DateTime(2027, 3, 14, 9, 30));
    });
  });
}

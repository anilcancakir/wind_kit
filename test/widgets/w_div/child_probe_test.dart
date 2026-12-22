import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/wind_kit.dart';

int _misses = 0;

/// A widget with neither `className` nor `style`: each dynamic read of one
/// lands in [noSuchMethod], where the framework throws.
class _Plain extends StatelessWidget {
  const _Plain();

  @override
  Widget build(BuildContext context) => const SizedBox(width: 20, height: 20);

  @override
  dynamic noSuchMethod(Invocation invocation) {
    _misses++;
    return super.noSuchMethod(invocation);
  }
}

void main() {
  for (final String className in [
    'flex flex-row w-full',
    'flex flex-col',
    'grid grid-cols-2',
    'relative',
  ]) {
    testWidgets('$className asks a foreign child for its classes once', (
      tester,
    ) async {
      late StateSetter rebuild;
      await tester.pumpWidget(
        MaterialApp(
          home: WindTheme(
            data: WindThemeData(),
            child: StatefulBuilder(
              builder: (context, setState) {
                rebuild = setState;
                return WDiv(
                  className: className,
                  children: const [_Plain(), _Plain()],
                );
              },
            ),
          ),
        ),
      );
      final int afterMount = _misses;

      rebuild(() {});
      await tester.pump();

      expect(_misses, afterMount);
      expect(find.byType(_Plain), findsNWidgets(2));

      // A hot reload may have given the type the getter it lacked.
      unawaited(tester.binding.reassembleApplication());
      await tester.pump();

      expect(_misses, greaterThan(afterMount));
    });
  }
}

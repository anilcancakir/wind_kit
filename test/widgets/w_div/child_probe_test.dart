import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/wind_kit.dart';

/// How often each getter was asked for in vain.
final Map<Symbol, int> _misses = <Symbol, int>{};

/// A widget without the getters a flex or a grid reads: each dynamic read of
/// one lands in [noSuchMethod], where the framework throws.
class _Plain extends StatelessWidget {
  const _Plain();

  @override
  Widget build(BuildContext context) => const SizedBox(width: 20, height: 20);

  @override
  dynamic noSuchMethod(Invocation invocation) {
    _misses.update(
      invocation.memberName,
      (int count) => count + 1,
      ifAbsent: () => 1,
    );
    return super.noSuchMethod(invocation);
  }
}

/// A [_Plain] with a `className`, which is asked for its `states` too.
class _Classed extends _Plain {
  const _Classed();

  String get className => 'w-4';
}

/// A widget whose `states` getter exists and fails.
class _Broken extends _Classed {
  const _Broken();

  Set<String> get states => throw StateError('no states yet');
}

void main() {
  setUp(() {
    _misses.clear();
    WindParser.clearCache();
  });

  for (final (String className, Widget child, Set<Symbol> missing) in [
    ('flex flex-row w-full', const _Plain(), {#className}),
    // A column looks for `mt-auto` in the `style` too.
    ('flex flex-col', const _Plain(), {#className, #style}),
    ('grid grid-cols-2', const _Plain(), {#className, #style}),
    ('relative', const _Plain(), {#className}),
    ('relative', const _Classed(), {#states}),
  ]) {
    testWidgets(
      '$className asks a ${child.runtimeType} for each missing getter once',
      (tester) async {
        late StateSetter rebuild;
        await tester.pumpWidget(
          MaterialApp(
            home: WindTheme(
              data: WindThemeData(),
              child: StatefulBuilder(
                builder: (context, setState) {
                  rebuild = setState;
                  return WDiv(className: className, children: [child, child]);
                },
              ),
            ),
          ),
        );
        // An earlier case may have asked the type already, so start from a
        // reload, which forgets what is known.
        _misses.clear();
        unawaited(tester.binding.reassembleApplication());
        await tester.pump();
        final Map<Symbol, int> once = {
          for (final Symbol getter in missing) getter: 1,
        };
        expect(_misses, once);

        rebuild(() {});
        await tester.pump();
        expect(_misses, once);
        expect(find.byWidget(child), findsNWidgets(2));

        // A hot reload may have given the type the getter it lacked.
        _misses.clear();
        unawaited(tester.binding.reassembleApplication());
        await tester.pump();
        expect(_misses, once);
      },
    );
  }

  testWidgets('a child getter that fails is reported, not read as missing', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: WindTheme(
          data: WindThemeData(),
          child: const WDiv(className: 'relative', children: [_Broken()]),
        ),
      ),
    );

    expect(tester.takeException(), isStateError);
  });
}

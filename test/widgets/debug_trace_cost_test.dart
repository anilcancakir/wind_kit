import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wind_kit/wind_kit.dart';

/// A child that counts how often it is described as text.
class _Described extends StatelessWidget {
  const _Described(this.onDescribed);

  final VoidCallback onDescribed;

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();

  @override
  String toString({DiagnosticLevel minLevel = DiagnosticLevel.info}) {
    onDescribed();

    return 'Described';
  }
}

void main() {
  setUp(WindParser.clearCache);

  Future<int> describedBy(WidgetTester tester, String className) async {
    int described = 0;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: WindTheme(
          data: WindThemeData(),
          child: WDiv(
            className: className,
            child: _Described(() => described++),
          ),
        ),
      ),
    );

    return described;
  }

  testWidgets('a box without debug never describes its child for the trace', (
    WidgetTester tester,
  ) async {
    expect(await describedBy(tester, 'p-4'), 0);
  });

  testWidgets('a box with debug describes its child for the trace', (
    WidgetTester tester,
  ) async {
    final void Function(String?, {int? wrapWidth}) print = debugPrint;
    debugPrint = (String? message, {int? wrapWidth}) {};
    final int described = await describedBy(tester, 'p-4 debug');
    debugPrint = print;

    expect(described, greaterThan(0));
  });
}

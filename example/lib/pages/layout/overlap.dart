import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/wind_kit.dart';

import '../../widgets/example_scaffold.dart';

/// Overlap Example
/// Demonstrates `-space-x-*` and `-space-y-*`: each child over the one before
class OverlapExamplePage extends StatelessWidget {
  const OverlapExamplePage({super.key});

  @override
  Widget build(BuildContext context) {
    return ExampleScaffold(
      title: 'Overlap',
      description: 'Negative space classes stack each child over the last',
      gradient: 'from-sky-500 to-indigo-500',
      children: [
        _buildExample('flex -space-x-2', 'A step of the spacing scale'),
        _buildExample('flex -space-x-4', 'A deeper overlap'),
        _buildExample('flex -space-x-[6px]', 'An arbitrary value'),
        _buildExample(
          'flex flex-row-reverse justify-end -space-x-2',
          'The last child in drawn order sits on top',
        ),
      ],
    );
  }

  Widget _buildExample(String className, String description) {
    return ExampleSection(
      title: className,
      description: description,
      child: WDiv(
        className: className,
        children: [
          _buildFace('A', 'bg-rose-500'),
          _buildFace('B', 'bg-amber-500'),
          _buildFace('C', 'bg-emerald-500'),
        ],
      ),
    );
  }

  Widget _buildFace(String initial, String colour) {
    return WDiv(
      className:
          '''
        flex items-center justify-center w-10 h-10 rounded-full
        ring-2 ring-white dark:ring-slate-800 $colour
      ''',
      child: WText(initial, className: 'text-sm font-bold text-white'),
    );
  }
}

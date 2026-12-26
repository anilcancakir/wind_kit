import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/wind_kit.dart';

/// Overlap Example
/// Demonstrates `-space-x-*` and `-space-y-*`: each child over the one before
class OverlapExamplePage extends StatelessWidget {
  const OverlapExamplePage({super.key});

  @override
  Widget build(BuildContext context) {
    return WDiv(
      className: 'w-full h-full overflow-y-auto p-4',
      child: WDiv(
        className: 'flex flex-col gap-6 max-w-2xl',
        children: [
          // Header
          WDiv(
            className: '''
              w-full p-4 rounded-xl
              bg-gradient-to-r from-sky-500 to-indigo-500
            ''',
            children: [
              WText('Overlap', className: 'text-lg font-bold text-white'),
              WText(
                'Negative space classes stack each child over the last',
                className: 'text-sm text-sky-100',
              ),
            ],
          ),

          _buildExample('flex -space-x-2', 'flex -space-x-2'),
          _buildExample('flex -space-x-4', 'flex -space-x-4'),
          _buildExample('flex -space-x-[6px]', 'flex -space-x-[6px]'),
          _buildExample(
            'flex flex-row-reverse justify-end -space-x-2',
            'flex flex-row-reverse justify-end -space-x-2',
          ),
        ],
      ),
    );
  }

  Widget _buildExample(String label, String className) {
    return WDiv(
      className: '''
        flex flex-col gap-2 p-4 rounded-xl
        bg-white dark:bg-slate-900
      ''',
      children: [
        WText(
          label,
          className: 'text-xs font-mono text-slate-600 dark:text-slate-300',
        ),
        WDiv(
          className: className,
          children: [
            _buildFace('A', 'bg-rose-500'),
            _buildFace('B', 'bg-amber-500'),
            _buildFace('C', 'bg-emerald-500'),
          ],
        ),
      ],
    );
  }

  Widget _buildFace(String initial, String colour) {
    return WDiv(
      className:
          '''
        flex items-center justify-center w-10 h-10 rounded-full
        ring-2 ring-white dark:ring-slate-900 $colour
      ''',
      child: WText(initial, className: 'text-sm font-bold text-white'),
    );
  }
}

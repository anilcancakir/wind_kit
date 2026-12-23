import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/wind_kit.dart';

/// Z-Index Example
/// Demonstrates z-index utilities on the children of a `relative` box
class ZIndexExamplePage extends StatelessWidget {
  const ZIndexExamplePage({super.key});

  @override
  Widget build(BuildContext context) {
    return WDiv(
      className: 'w-full h-full overflow-y-auto p-4',
      child: WDiv(
        className: 'flex flex-col gap-6',
        children: [
          // Header
          WDiv(
            className: '''
              w-full p-4 rounded-xl
              bg-gradient-to-r from-slate-700 to-slate-900
            ''',
            children: [
              WText('Z-Index', className: 'text-lg font-bold text-white'),
              WText(
                'Control the paint order of the children of a relative box',
                className: 'text-sm text-slate-300',
              ),
            ],
          ),

          // Important Note
          WDiv(
            className: 'p-4 bg-amber-100 dark:bg-amber-900/30 rounded-lg border border-amber-300 dark:border-amber-700',
            child: WText(
              'z-* orders the direct children of a relative WDiv. It does nothing in a plain flex or in a Flutter Stack.',
              className: 'text-sm text-amber-800 dark:text-amber-200',
            ),
          ),

          _buildSection(
            title: 'Basic Z-Index',
            description: 'Listed from the top box down: z-* decides the order, not the list',
            children: [
              WDiv(
                className: 'p-4 bg-gray-100 dark:bg-slate-800 rounded-lg',
                child: WDiv(
                  className: 'relative h-40',
                  children: [
                    _box(
                      'absolute top-[60px] left-[80px] z-30 bg-green-600 dark:bg-green-700',
                      'z-30',
                    ),
                    _box(
                      'absolute top-[30px] left-[40px] z-20 bg-red-500 dark:bg-red-600',
                      'z-20',
                    ),
                    _box(
                      'absolute top-0 left-0 z-10 bg-blue-500 dark:bg-blue-600',
                      'z-10',
                    ),
                  ],
                ),
              ),
              WText(
                'Green (z-30) is on top, then red (z-20), then blue (z-10)',
                className: 'text-xs text-gray-500 dark:text-gray-400 mt-1',
              ),
            ],
          ),

          // Preset Values
          _buildSection(
            title: 'Preset Values',
            description: 'Standard z-index values from theme',
            children: [
              WDiv(
                className: 'flex wrap gap-2 overflow-x-auto',
                children: [
                  _buildZIndexChip('z-0', '0'),
                  _buildZIndexChip('z-10', '10'),
                  _buildZIndexChip('z-20', '20'),
                  _buildZIndexChip('z-30', '30'),
                  _buildZIndexChip('z-40', '40'),
                  _buildZIndexChip('z-50', '50'),
                ],
              ),
            ],
          ),

          // Arbitrary Values
          _buildSection(
            title: 'Arbitrary Values',
            description: 'Custom z-index with bracket notation',
            children: [
              WDiv(
                className: 'flex wrap gap-2 overflow-x-auto',
                children: [
                  _buildZIndexChip('z-[100]', '100'),
                  _buildZIndexChip('z-[1000]', '1000'),
                  _buildZIndexChip('z-[-1]', '-1'),
                ],
              ),
            ],
          ),

          _buildSection(
            title: 'Overlapping Cards',
            description: 'Card 1 is in the flow and sizes the box; its z-20 puts it over the cards after it',
            children: [
              WDiv(
                className: 'p-4 bg-gray-100 dark:bg-slate-800 rounded-lg',
                child: WDiv(
                  className: 'relative',
                  children: [
                    _card('z-20 mb-16', 'Card 1', 'z-20, in the flow'),
                    _card(
                      'absolute top-8 left-8 z-10',
                      'Card 2',
                      'z-10, absolute',
                    ),
                    _card('absolute top-16 left-16', 'Card 3', 'absolute'),
                  ],
                ),
              ),
            ],
          ),

          // Reference Table
          WDiv(
            className: 'p-4 bg-gray-100 dark:bg-slate-800 rounded-lg',
            children: [
              WText(
                'Quick Reference',
                className: 'font-semibold text-gray-800 dark:text-white mb-2',
              ),
              WDiv(
                className: 'flex flex-col gap-1',
                children: [
                  _buildRefRow('z-0', 'Base layer'),
                  _buildRefRow('z-10...z-50', 'Standard layers'),
                  _buildRefRow('z-auto', 'Reset/unset'),
                  _buildRefRow('z-[n]', 'Custom value'),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSection({
    required String title,
    required String description,
    required List<Widget> children,
  }) {
    return WDiv(
      className: 'flex flex-col gap-2',
      children: [
        WText(
          title,
          className: 'font-semibold text-gray-800 dark:text-white font-mono',
        ),
        WText(
          description,
          className: 'text-sm text-gray-500 dark:text-gray-400',
        ),
        ...children,
      ],
    );
  }

  // A WDiv and not a widget of its own: the box reads the position and the z-*
  // of its absolute children from the className they expose.
  WDiv _box(String place, String label) {
    return WDiv(
      className: '$place w-24 h-24 rounded-lg flex items-center justify-center',
      child: WText(label, className: 'text-white font-bold'),
    );
  }

  WDiv _card(String place, String title, String note) {
    return WDiv(
      className:
          '$place w-48 p-4 bg-white dark:bg-slate-700 rounded-xl shadow-lg',
      children: [
        WText(title, className: 'font-bold text-gray-800 dark:text-white'),
        WText(note, className: 'text-sm text-gray-500 dark:text-gray-300'),
      ],
    );
  }

  Widget _buildZIndexChip(String className, String value) {
    return WDiv(
      className: 'px-3 py-1 bg-indigo-100 dark:bg-indigo-900/50 rounded-full',
      child: WText(
        '$className → $value',
        className: 'text-sm font-mono text-indigo-700 dark:text-indigo-300',
      ),
    );
  }

  Widget _buildRefRow(String className, String description) {
    return WDiv(
      className: 'flex gap-4',
      children: [
        WText(
          className,
          className:
              'font-mono text-sm text-indigo-600 dark:text-indigo-400 w-28',
        ),
        WText(
          description,
          className: 'text-sm text-gray-600 dark:text-gray-300',
        ),
      ],
    );
  }
}

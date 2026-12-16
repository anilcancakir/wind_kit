import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/wind_kit.dart';

import '../../widgets/example_scaffold.dart';

class WWheelPickerBasicExamplePage extends StatefulWidget {
  const WWheelPickerBasicExamplePage({super.key});

  @override
  State<WWheelPickerBasicExamplePage> createState() =>
      _WWheelPickerBasicExamplePageState();
}

class _WWheelPickerBasicExamplePageState
    extends State<WWheelPickerBasicExamplePage> {
  static const List<String> _fruits = [
    'Apple',
    'Banana',
    'Cherry',
    'Grape',
    'Mango',
    'Orange',
    'Peach',
    'Pear',
  ];

  static const List<String> _months = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  static final List<int> _days = List<int>.generate(31, (int i) => i + 1);
  static final List<int> _years = List<int>.generate(30, (int i) => 2000 + i);
  static final List<int> _hours = List<int>.generate(24, (int i) => i);

  String _fruit = 'Mango';
  int _day = 31;
  int _month = 1;
  int _year = 2024;
  int _hour = 9;

  /// Day zero of the next month is the last day of this one.
  int get _daysInMonth => DateTime(_year, _month + 1, 0).day;

  @override
  Widget build(BuildContext context) {
    return ExampleScaffold(
      title: 'WWheelPicker',
      description:
          'An iOS-style rotating column that snaps to an item. Drag it, tap a '
          'row, or use the mouse wheel: one notch moves one item.',
      gradient: 'from-sky-500 to-blue-600',
      children: [
        ExampleSection(
          title: 'Single Column',
          description: 'Reports the item the wheel settles on.',
          child: WDiv(
            className: 'flex flex-col gap-3',
            children: [
              WWheelPicker<String>(
                items: _fruits,
                value: _fruit,
                onChanged: (String fruit) => setState(() => _fruit = fruit),
                semanticLabel: 'Fruit',
              ),
              WText(
                'Selected: $_fruit',
                className: 'text-sm text-gray-600 dark:text-gray-400',
              ),
            ],
          ),
        ),
        ExampleSection(
          title: 'Three Columns With Disabled Items',
          description:
              'Days past the end of the month are disabled; settling on one '
              'moves the wheel to the last valid day.',
          child: WDiv(
            className: 'flex flex-col gap-3',
            children: [
              WDiv(
                className: 'flex flex-row',
                children: [
                  Expanded(
                    child: WWheelPicker<int>(
                      items: _days,
                      value: _day,
                      isEnabled: (int day) => day <= _daysInMonth,
                      onChanged: (int day) => setState(() => _day = day),
                      semanticLabel: 'Day',
                    ),
                  ),
                  Expanded(
                    flex: 2,
                    child: WWheelPicker<int>(
                      items: List<int>.generate(12, (int i) => i + 1),
                      value: _month,
                      labelBuilder: (int month) => _months[month - 1],
                      onChanged: _selectMonth,
                      semanticLabel: 'Month',
                    ),
                  ),
                  Expanded(
                    child: WWheelPicker<int>(
                      items: _years,
                      value: _year,
                      onChanged: (int year) => setState(() {
                        _year = year;
                        _day = _day.clamp(1, _daysInMonth);
                      }),
                      semanticLabel: 'Year',
                    ),
                  ),
                ],
              ),
              WText(
                'Selected: $_day ${_months[_month - 1]} $_year',
                className: 'text-sm text-gray-600 dark:text-gray-400',
              ),
            ],
          ),
        ),
        ExampleSection(
          title: 'Looping and Custom Classes',
          description:
              'looping wraps 23 back to 0. Every part takes its own className.',
          child: WWheelPicker<int>(
            items: _hours,
            value: _hour,
            looping: true,
            itemExtent: 40,
            labelBuilder: (int hour) => hour.toString().padLeft(2, '0'),
            onChanged: (int hour) => setState(() => _hour = hour),
            semanticLabel: 'Hour',
            className: 'bg-sky-50 dark:bg-sky-900 rounded-xl px-2',
            itemClassName: 'text-base text-sky-400 dark:text-sky-500',
            selectedItemClassName:
                'text-xl font-bold text-sky-700 dark:text-sky-200',
            selectionClassName: 'bg-sky-100 dark:bg-sky-800 rounded-lg',
          ),
        ),
      ],
    );
  }

  void _selectMonth(int month) {
    setState(() {
      _month = month;
      _day = _day.clamp(1, _daysInMonth);
    });
  }
}

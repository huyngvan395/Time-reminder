import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';

/// 24-hour wheel time picker.
class WheelTimePicker extends StatefulWidget {
  final int initialHour;
  final int initialMinute;
  final void Function(int hour, int minute) onChanged;

  const WheelTimePicker({
    super.key,
    required this.initialHour,
    required this.initialMinute,
    required this.onChanged,
  });

  @override
  State<WheelTimePicker> createState() => _WheelTimePickerState();
}

class _WheelTimePickerState extends State<WheelTimePicker> {
  late int _hour = widget.initialHour;
  late int _minute = widget.initialMinute;
  late final _hours = FixedExtentScrollController(initialItem: _hour);
  late final _minutes = FixedExtentScrollController(initialItem: _minute);

  @override
  void dispose() {
    _hours.dispose();
    _minutes.dispose();
    super.dispose();
  }

  Widget _wheel(
    FixedExtentScrollController controller,
    int count,
    int value,
    ValueChanged<int> onChanged,
  ) {
    final p = context.palette;
    final text = Theme.of(context).textTheme;
    void step(int by) => controller.animateToItem(
          controller.selectedItem + by,
          duration: const Duration(milliseconds: 150),
          curve: Curves.easeOut,
        );

    return Semantics(
      value: '$value',
      increasedValue: '${(value + 1) % count}',
      decreasedValue: '${(value - 1) % count}',
      onIncrease: () => step(1),
      onDecrease: () => step(-1),
      excludeSemantics: true,
      child: SizedBox(
        width: 84,
        child: ListWheelScrollView.useDelegate(
          controller: controller,
          itemExtent: 44,
          diameterRatio: 1.6,
          physics: const FixedExtentScrollPhysics(),
          onSelectedItemChanged: (i) {
            HapticFeedback.selectionClick();
            onChanged(i % count);
          },
          childDelegate: ListWheelChildLoopingListDelegate(
            children: [
              for (var i = 0; i < count; i++)
                Center(
                  child: Text(
                    i.toString().padLeft(2, '0'),
                    textScaler: TextScaler.noScaling,
                    style: AppTheme.tabularDigits(
                      i == value
                          ? text.headlineMedium!
                          : text.titleLarge!.copyWith(
                              color: p.textMuted,
                              fontWeight: FontWeight.w500,
                            ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SizedBox(
      height: 164,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            height: 46,
            margin: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: p.surfaceHigh,
              borderRadius: BorderRadius.circular(AppRadius.control),
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _wheel(_hours, 24, _hour, (v) {
                setState(() => _hour = v);
                widget.onChanged(_hour, _minute);
              }),
              Text(':', style: Theme.of(context).textTheme.headlineMedium),
              _wheel(_minutes, 60, _minute, (v) {
                setState(() => _minute = v);
                widget.onChanged(_hour, _minute);
              }),
            ],
          ),
        ],
      ),
    );
  }
}

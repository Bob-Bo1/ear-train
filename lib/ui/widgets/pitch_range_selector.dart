import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../core/audio/midi_utils.dart';

class PitchRangePreset {
  final String label;
  final int lowestMidi;
  final int highestMidi;

  const PitchRangePreset(this.label, this.lowestMidi, this.highestMidi);

  static const presets = [
    PitchRangePreset('低音区', 36, 47),
    PitchRangePreset('中音区', 48, 59),
    PitchRangePreset('高音区', 60, 71),
    PitchRangePreset('全键盘', 36, 96),
  ];
}

class PitchRangeSelector extends StatefulWidget {
  final int lowestMidi;
  final int highestMidi;
  final void Function(int lowest, int highest)? onChanged;

  const PitchRangeSelector({
    super.key,
    required this.lowestMidi,
    required this.highestMidi,
    this.onChanged,
  });

  @override
  State<PitchRangeSelector> createState() => _PitchRangeSelectorState();
}

class _PitchRangeSelectorState extends State<PitchRangeSelector> {
  late double _lowerValue;
  late double _upperValue;
  String? _selectedPreset;

  @override
  void initState() {
    super.initState();
    _lowerValue = widget.lowestMidi.toDouble();
    _upperValue = widget.highestMidi.toDouble();
    _syncPreset();
  }

  @override
  void didUpdateWidget(PitchRangeSelector oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.lowestMidi != widget.lowestMidi ||
        oldWidget.highestMidi != widget.highestMidi) {
      _lowerValue = widget.lowestMidi.toDouble();
      _upperValue = widget.highestMidi.toDouble();
      _syncPreset();
    }
  }

  void _syncPreset() {
    for (final p in PitchRangePreset.presets) {
      if (widget.lowestMidi == p.lowestMidi &&
          widget.highestMidi == p.highestMidi) {
        _selectedPreset = p.label;
        return;
      }
    }
    _selectedPreset = null;
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          children: PitchRangePreset.presets.map((preset) {
            final isSelected = _selectedPreset == preset.label;
            return GestureDetector(
              onTap: () {
                setState(() {
                  _selectedPreset = preset.label;
                  _lowerValue = preset.lowestMidi.toDouble();
                  _upperValue = preset.highestMidi.toDouble();
                });
                widget.onChanged?.call(preset.lowestMidi, preset.highestMidi);
              },
              child: ChoiceChip(
                label: Text(preset.label),
                selected: isSelected,
                selectedColor: AppColors.primary,
                backgroundColor: AppColors.surfaceLight,
                labelStyle: TextStyle(
                  color: isSelected ? Colors.white : AppColors.textSecondary,
                  fontSize: 13,
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Text(
              MidiUtils.midiToNoteName(_lowerValue.toInt()),
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 13,
              ),
            ),
            Expanded(
              child: RangeSlider(
                values: RangeValues(_lowerValue, _upperValue),
                min: 36,
                max: 96,
                divisions: 60,
                labels: RangeLabels(
                  MidiUtils.midiToNoteName(_lowerValue.toInt()),
                  MidiUtils.midiToNoteName(_upperValue.toInt()),
                ),
                onChanged: (values) {
                  setState(() {
                    _lowerValue = values.start;
                    _upperValue = values.end;
                    _selectedPreset = null;
                  });
                  widget.onChanged
                      ?.call(values.start.toInt(), values.end.toInt());
                },
              ),
            ),
            Text(
              MidiUtils.midiToNoteName(_upperValue.toInt()),
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

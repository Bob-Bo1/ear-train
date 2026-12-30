import 'package:flutter/material.dart';
import '../../core/audio/midi_utils.dart';
import '../../core/theme/app_colors.dart';

class NoteButtons extends StatelessWidget {
  final int lowestMidi;
  final int highestMidi;
  final int? selectedMidi;
  final void Function(int midiNote)? onSelect;
  final bool enabled;

  const NoteButtons({
    super.key,
    required this.lowestMidi,
    required this.highestMidi,
    this.selectedMidi,
    this.onSelect,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    final notes = <int>[];
    for (int midi = lowestMidi; midi <= highestMidi; midi++) {
      notes.add(midi);
    }

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: notes.map((midi) {
        final name = MidiUtils.midiToNoteName(midi);
        final isSelected = midi == selectedMidi;
        return GestureDetector(
          onTap: enabled ? () => onSelect?.call(midi) : null,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: isSelected ? AppColors.primary : AppColors.surfaceLight,
              borderRadius: BorderRadius.circular(10),
              border: isSelected
                  ? Border.all(color: AppColors.primaryLight, width: 1.5)
                  : null,
            ),
            child: Text(
              name,
              style: TextStyle(
                color: Colors.white,
                fontSize: 15,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}

import 'dart:math';

class MidiUtils {
  MidiUtils._();

  static const noteNames = [
    'C', 'C#', 'D', 'D#', 'E', 'F', 'F#', 'G', 'G#', 'A', 'A#', 'B',
  ];

  static const midiMin = 0;
  static const midiMax = 127;
  static const midiA4 = 69;

  static String midiToNoteName(int midi) {
    final noteIndex = midi % 12;
    final octave = (midi / 12).floor() - 1;
    return '${noteNames[noteIndex]}$octave';
  }

  static int noteNameToMidi(String name, int octave) {
    final index = noteNames.indexOf(name);
    if (index < 0) return -1;
    return (octave + 1) * 12 + index;
  }

  static double midiToFrequency(int midi) {
    return 440.0 * pow(2, (midi - midiA4) / 12);
  }

  static bool isBlackKey(int midi) {
    final noteIndex = midi % 12;
    return [1, 3, 6, 8, 10].contains(noteIndex);
  }

  static String formatPitchRange(int lowestMidi, int highestMidi) {
    return '${midiToNoteName(lowestMidi)} — ${midiToNoteName(highestMidi)}';
  }
}

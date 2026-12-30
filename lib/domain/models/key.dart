import '../../core/audio/midi_utils.dart';
import '../enums/scale_type.dart';

class MusicalKey {
  final int tonicMidi;
  final ScaleType scaleType;

  const MusicalKey({required this.tonicMidi, this.scaleType = ScaleType.major});

  String get name {
    final noteName = MidiUtils.midiToNoteName(tonicMidi);
    return '$noteName${scaleType.label}';
  }

  String get shortName => MidiUtils.noteNames[tonicMidi % 12];

  bool contains(int midi) {
    final noteIndex = midi % 12;
    final offset = tonicMidi % 12;
    return scaleType.semitones.any((s) => (s + offset) % 12 == noteIndex);
  }

  int? scaleDegree(int midi) {
    final noteIndex = midi % 12;
    final offset = tonicMidi % 12;
    for (var i = 0; i < scaleType.semitones.length; i++) {
      if ((scaleType.semitones[i] + offset) % 12 == noteIndex) {
        return i + 1;
      }
    }
    return null;
  }

  static const cMajor = MusicalKey(tonicMidi: 60);

  static const allMajorKeys = [
    MusicalKey(tonicMidi: 60), // C
    MusicalKey(tonicMidi: 61), // C#
    MusicalKey(tonicMidi: 62), // D
    MusicalKey(tonicMidi: 63), // D#
    MusicalKey(tonicMidi: 64), // E
    MusicalKey(tonicMidi: 65), // F
    MusicalKey(tonicMidi: 66), // F#
    MusicalKey(tonicMidi: 67), // G
    MusicalKey(tonicMidi: 68), // G#
    MusicalKey(tonicMidi: 69), // A
    MusicalKey(tonicMidi: 70), // A#
    MusicalKey(tonicMidi: 71), // B
  ];
}

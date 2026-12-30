import 'dart:math';

class Note {
  final int midiNumber;
  final String name;
  final int octave;

  const Note({
    required this.midiNumber,
    required this.name,
    required this.octave,
  });

  static const noteNames = [
    'C', 'C#', 'D', 'D#', 'E', 'F', 'F#', 'G', 'G#', 'A', 'A#', 'B',
  ];

  factory Note.fromMidi(int midi) {
    final octave = (midi / 12).floor() - 1;
    final noteIndex = midi % 12;
    return Note(
      midiNumber: midi,
      name: noteNames[noteIndex],
      octave: octave,
    );
  }

  String get fullName => '$name$octave';
  double get frequency => 440.0 * pow(2, (midiNumber - 69) / 12);

  @override
  bool operator ==(Object other) =>
      other is Note && other.midiNumber == midiNumber;

  @override
  int get hashCode => midiNumber.hashCode;

  @override
  String toString() => fullName;
}

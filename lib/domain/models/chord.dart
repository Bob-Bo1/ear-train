import '../enums/chord_degree.dart';
import '../enums/chord_quality.dart';

class Chord {
  final List<int> midiNotes;
  final ChordDegree? degree;
  final ChordQuality quality;
  final String label;

  const Chord({
    required this.midiNotes,
    required this.quality,
    required this.label,
    this.degree,
  });

  factory Chord.fromDegree(ChordDegree degree, {int tonicMidi = 60}) {
    return Chord(
      degree: degree,
      quality: switch (degree) {
        ChordDegree.one ||
        ChordDegree.four ||
        ChordDegree.five => ChordQuality.major,
        ChordDegree.two ||
        ChordDegree.three ||
        ChordDegree.six => ChordQuality.minor,
        ChordDegree.seven => ChordQuality.diminished,
      },
      label: degree.label,
      midiNotes: degree.majorKeyOffsets
          .map((offset) => tonicMidi + offset)
          .toList(),
    );
  }

  factory Chord.fromQuality(ChordQuality quality, {int rootMidi = 60}) {
    return Chord(
      quality: quality,
      label: quality.label,
      midiNotes: quality.offsets.map((offset) => rootMidi + offset).toList(),
    );
  }
}

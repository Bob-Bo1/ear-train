import '../enums/interval_type.dart';
import 'note.dart';

class MInterval {
  final int semitones;
  final IntervalType type;

  const MInterval({required this.semitones, required this.type});

  factory MInterval.fromNotes(Note a, Note b) {
    final semitones = (b.midiNumber - a.midiNumber).abs();
    final type = IntervalType.fromSemitones(semitones) ??
        IntervalType.perfectOctave;
    return MInterval(semitones: semitones, type: type);
  }

  String get name => type.name;
  String get shortName => type.shortName;

  @override
  bool operator ==(Object other) =>
      other is MInterval && other.semitones == semitones;

  @override
  int get hashCode => semitones.hashCode;

  @override
  String toString() => name;
}

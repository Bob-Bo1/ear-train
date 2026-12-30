import '../enums/chord_degree.dart';
import '../enums/chord_quality.dart';
import 'chord.dart';
import 'interval.dart';
import 'note.dart';

class Question {
  final Note? referenceNote;
  final Note targetNote;
  final MInterval? interval;
  final Chord? referenceChord;
  final Chord? targetChord;
  final ChordDegree? chordDegree;
  final ChordQuality? chordQuality;

  const Question({
    this.referenceNote,
    required this.targetNote,
    this.interval,
    this.referenceChord,
    this.targetChord,
    this.chordDegree,
    this.chordQuality,
  });

  bool get hasReference => referenceNote != null || referenceChord != null;
  bool get isChordQuestion => targetChord != null;

  static Question absolutePitch(Note targetNote) {
    return Question(targetNote: targetNote);
  }

  static Question relativeInterval(Note referenceNote, Note targetNote) {
    final interval = MInterval.fromNotes(referenceNote, targetNote);
    return Question(
      referenceNote: referenceNote,
      targetNote: targetNote,
      interval: interval,
    );
  }

  static Question relativeTargetNote(Note referenceNote, Note targetNote) {
    return Question(referenceNote: referenceNote, targetNote: targetNote);
  }

  static Question forChordDegree({
    required Chord referenceChord,
    required Chord targetChord,
    required ChordDegree degree,
  }) {
    return Question(
      targetNote: Note.fromMidi(targetChord.midiNotes.first),
      referenceChord: referenceChord,
      targetChord: targetChord,
      chordDegree: degree,
      chordQuality: targetChord.quality,
    );
  }

  static Question forChordQuality({
    required Chord targetChord,
    required ChordQuality quality,
  }) {
    return Question(
      targetNote: Note.fromMidi(targetChord.midiNotes.first),
      targetChord: targetChord,
      chordQuality: quality,
    );
  }

  @override
  String toString() {
    if (targetChord != null) {
      return targetChord!.label;
    }
    if (referenceNote != null) {
      final suffix = interval != null ? ' (${interval!.name})' : '';
      return '${referenceNote!.fullName} -> ${targetNote.fullName}$suffix';
    }
    return targetNote.fullName;
  }
}

import 'dart:math';

import '../../domain/enums/chord_degree.dart';
import '../../domain/enums/chord_degree_range.dart';
import '../../domain/enums/chord_quality.dart';
import '../../domain/enums/interval_type.dart';
import '../../domain/enums/training_mode.dart';
import '../../domain/models/chord.dart';
import '../../domain/models/note.dart';
import '../../domain/models/question.dart';
import '../../domain/models/training_config.dart';

Random _random = Random();

class QuestionGenerator {
  QuestionGenerator._();

  static const _cMajorPitchClasses = {0, 2, 4, 5, 7, 9, 11};
  static const _tonicMidi = 60;

  static List<Question> generate(TrainingConfig config, int count) {
    final questions = <Question>[];
    final midiRange = _availableMidiRange(config);

    for (int i = 0; i < count; i++) {
      questions.add(_generateOne(config, midiRange));
    }
    return questions;
  }

  static List<int> _availableMidiRange(TrainingConfig config) {
    final all = List.generate(
      config.noteRangeSize,
      (i) => config.lowestMidi + i,
    );
    if (!config.inKeyOnly || config.mode.isChord) return all;
    final inKey = all.where((midi) => _cMajorPitchClasses.contains(midi % 12));
    return inKey.isEmpty ? all : inKey.toList();
  }

  static Question _generateOne(TrainingConfig config, List<int> midiRange) {
    switch (config.mode) {
      case TrainingMode.absolutePitch:
        return _relativeTargetNote(midiRange);
      case TrainingMode.relativeInterval:
        return _relativeInterval(midiRange);
      case TrainingMode.relativeTargetNote:
        return _relativeTargetNote(midiRange);
      case TrainingMode.chordDegree:
        return _chordDegree(config.chordDegreeRange);
      case TrainingMode.chordQuality:
        return _chordQuality();
    }
  }

  static Question _relativeInterval(List<int> midiRange) {
    for (var attempts = 0; attempts < 60; attempts++) {
      final interval = IntervalType
          .trainable[_random.nextInt(IntervalType.trainable.length)];
      final direction = _random.nextBool() ? 1 : -1;
      final referenceMidi = midiRange[_random.nextInt(midiRange.length)];
      final targetMidi = referenceMidi + (interval.semitones * direction);

      if (targetMidi < 21 || targetMidi > 108) continue;
      if (!midiRange.contains(targetMidi)) continue;

      return Question.relativeInterval(
        Note.fromMidi(referenceMidi),
        Note.fromMidi(targetMidi),
      );
    }

    final reference = Note.fromMidi(
      midiRange[_random.nextInt(midiRange.length)],
    );
    final target = Note.fromMidi(midiRange[_random.nextInt(midiRange.length)]);
    return Question.relativeInterval(reference, target);
  }

  static Question _relativeTargetNote(List<int> midiRange) {
    final reference = Note.fromMidi(_tonicMidi);
    int targetMidi = midiRange[_random.nextInt(midiRange.length)];
    while (targetMidi == reference.midiNumber && midiRange.length > 1) {
      targetMidi = midiRange[_random.nextInt(midiRange.length)];
    }
    return Question.relativeTargetNote(reference, Note.fromMidi(targetMidi));
  }

  static Question _chordDegree(ChordDegreeRange range) {
    final degrees = range == ChordDegreeRange.basic
        ? ChordDegree.basic
        : ChordDegree.full;
    final degree = degrees[_random.nextInt(degrees.length)];
    return Question.forChordDegree(
      referenceChord: Chord.fromDegree(ChordDegree.one, tonicMidi: _tonicMidi),
      targetChord: Chord.fromDegree(degree, tonicMidi: _tonicMidi),
      degree: degree,
    );
  }

  static Question _chordQuality() {
    final quality =
        ChordQuality.values[_random.nextInt(ChordQuality.values.length)];
    return Question.forChordQuality(
      targetChord: Chord.fromQuality(quality, rootMidi: _tonicMidi),
      quality: quality,
    );
  }
}

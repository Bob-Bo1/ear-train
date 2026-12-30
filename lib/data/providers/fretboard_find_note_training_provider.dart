import 'fretboard_provider.dart';
import '../../domain/models/key.dart' show MusicalKey;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/models/guitar_string.dart';
import '../../domain/models/note.dart';

enum FretboardFindNotePhase { idle, answering, submitted, finished }

class FretboardFindQuestion {
  final int index;
  final String noteName;
  final Set<String> correctPositionIds;

  const FretboardFindQuestion({
    required this.index,
    required this.noteName,
    required this.correctPositionIds,
  });
}

class FretboardFindAnswerRecord {
  final FretboardFindQuestion question;
  final Set<String> selectedPositionIds;
  final Set<String> correctSelected;
  final Set<String> missed;
  final Set<String> wrongSelected;
  final double score;

  const FretboardFindAnswerRecord({
    required this.question,
    required this.selectedPositionIds,
    required this.correctSelected,
    required this.missed,
    required this.wrongSelected,
    required this.score,
  });

  bool get isPerfect => missed.isEmpty && wrongSelected.isEmpty;
}

class FretboardFindNoteTrainingState {
  final FretboardFindNotePhase phase;
  final List<FretboardFindQuestion> questions;
  final int currentIndex;
  final Set<String> selectedPositionIds;
  final List<FretboardFindAnswerRecord> records;

  const FretboardFindNoteTrainingState({
    required this.phase,
    required this.questions,
    required this.currentIndex,
    required this.selectedPositionIds,
    required this.records,
  });

  factory FretboardFindNoteTrainingState.idle() {
    return const FretboardFindNoteTrainingState(
      phase: FretboardFindNotePhase.idle,
      questions: [],
      currentIndex: 0,
      selectedPositionIds: {},
      records: [],
    );
  }

  FretboardFindQuestion? get currentQuestion {
    if (questions.isEmpty || currentIndex >= questions.length) return null;
    return questions[currentIndex];
  }

  FretboardFindAnswerRecord? get latestRecord {
    return records.isEmpty ? null : records.last;
  }

  int get totalCount => questions.isEmpty ? 10 : questions.length;

  bool get canSubmit {
    return phase == FretboardFindNotePhase.answering &&
        selectedPositionIds.isNotEmpty;
  }

  double get averageScore {
    if (records.isEmpty) return 0;
    final total = records.fold<double>(0, (sum, record) => sum + record.score);
    return total / records.length;
  }

  int get perfectCount => records.where((record) => record.isPerfect).length;
  int get missedCount =>
      records.fold<int>(0, (sum, record) => sum + record.missed.length);
  int get wrongCount =>
      records.fold<int>(0, (sum, record) => sum + record.wrongSelected.length);

  FretboardFindNoteTrainingState copyWith({
    FretboardFindNotePhase? phase,
    List<FretboardFindQuestion>? questions,
    int? currentIndex,
    Set<String>? selectedPositionIds,
    List<FretboardFindAnswerRecord>? records,
  }) {
    return FretboardFindNoteTrainingState(
      phase: phase ?? this.phase,
      questions: questions ?? this.questions,
      currentIndex: currentIndex ?? this.currentIndex,
      selectedPositionIds: selectedPositionIds ?? this.selectedPositionIds,
      records: records ?? this.records,
    );
  }
}

class FretboardFindNoteTrainingNotifier
    extends StateNotifier<FretboardFindNoteTrainingState> {
  FretboardFindNoteTrainingNotifier(this.musicalKey)
    : super(FretboardFindNoteTrainingState.idle());

  static const questionCount = 10;
  final MusicalKey musicalKey;

  void start() {
    state = FretboardFindNoteTrainingState(
      phase: FretboardFindNotePhase.answering,
      questions: _buildQuestions(),
      currentIndex: 0,
      selectedPositionIds: const {},
      records: const [],
    );
  }

  void togglePosition(String positionId) {
    if (state.phase != FretboardFindNotePhase.answering) return;
    final selected = {...state.selectedPositionIds};
    if (!selected.add(positionId)) {
      selected.remove(positionId);
    }
    state = state.copyWith(selectedPositionIds: selected);
  }

  void submit() {
    final question = state.currentQuestion;
    if (question == null || !state.canSubmit) return;

    final selected = state.selectedPositionIds;
    final correct = question.correctPositionIds;
    final correctSelected = selected.intersection(correct);
    final missed = correct.difference(selected);
    final wrongSelected = selected.difference(correct);
    final precision = selected.isEmpty
        ? 0.0
        : correctSelected.length / selected.length;
    final recall = correct.isEmpty
        ? 0.0
        : correctSelected.length / correct.length;
    final score = precision * recall * 100;

    final record = FretboardFindAnswerRecord(
      question: question,
      selectedPositionIds: selected,
      correctSelected: correctSelected,
      missed: missed,
      wrongSelected: wrongSelected,
      score: score,
    );

    state = state.copyWith(
      phase: FretboardFindNotePhase.submitted,
      records: [...state.records, record],
    );
  }

  void nextQuestion() {
    if (state.phase != FretboardFindNotePhase.submitted) return;
    final nextIndex = state.currentIndex + 1;
    if (nextIndex >= state.questions.length) {
      state = state.copyWith(
        phase: FretboardFindNotePhase.finished,
        selectedPositionIds: const {},
      );
      return;
    }

    state = state.copyWith(
      phase: FretboardFindNotePhase.answering,
      currentIndex: nextIndex,
      selectedPositionIds: const {},
    );
  }

  void reset() {
    state = FretboardFindNoteTrainingState.idle();
  }

  List<FretboardFindQuestion> _buildQuestions() {
    final inKeyNotes = [
      for (final interval in musicalKey.scaleType.semitones)
        Note.fromMidi(musicalKey.tonicMidi + interval).name,
    ];
    return [
      for (var index = 0; index < questionCount; index++)
        FretboardFindQuestion(
          index: index,
          noteName: inKeyNotes[index % inKeyNotes.length],
          correctPositionIds: _positionsForNote(
            inKeyNotes[index % inKeyNotes.length],
          ),
        ),
    ];
  }

  Set<String> _positionsForNote(String noteName) {
    final positions = <String>{};
    for (final guitarString in GuitarString.standardTuning) {
      for (var fret = 0; fret <= 12; fret++) {
        final note = Note.fromMidi(guitarString.midiAtFret(fret));
        if (note.name == noteName) {
          positions.add(positionId(guitarString.number, fret));
        }
      }
    }
    return positions;
  }
}

String positionId(int stringNumber, int fret) => '$stringNumber:$fret';

final fretboardFindNoteTrainingProvider =
    StateNotifierProvider.autoDispose<
      FretboardFindNoteTrainingNotifier,
      FretboardFindNoteTrainingState
    >(
      (ref) => FretboardFindNoteTrainingNotifier(ref.watch(currentKeyProvider)),
    );

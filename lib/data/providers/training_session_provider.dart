import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/enums/chord_degree.dart';
import '../../domain/enums/chord_quality.dart';
import '../../domain/enums/interval_type.dart';
import '../../domain/enums/training_mode.dart';
import '../../domain/models/question.dart';
import '../../domain/models/session_result.dart';
import '../../domain/models/training_config.dart';
import '../repositories/question_generator.dart';
import 'audio_provider.dart';

enum SessionState { idle, playing, waitingForAnswer, answered, finished }

class TrainingSessionState {
  final SessionState sessionState;
  final List<Question> questions;
  final int currentIndex;
  final List<AnswerRecord> records;
  final TrainingConfig config;
  final DateTime? questionStartTime;

  const TrainingSessionState({
    this.sessionState = SessionState.idle,
    this.questions = const [],
    this.currentIndex = 0,
    this.records = const [],
    this.config = TrainingConfig.defaultConfig,
    this.questionStartTime,
  });

  Question? get currentQuestion =>
      questions.isEmpty || currentIndex >= questions.length
      ? null
      : questions[currentIndex];

  int get answeredCount => records.length;
  int get totalCount => questions.length;
  bool get isLastQuestion => currentIndex >= questions.length - 1;
}

class TrainingSessionNotifier extends StateNotifier<TrainingSessionState> {
  final Ref _ref;

  TrainingSessionNotifier(this._ref) : super(const TrainingSessionState());

  void start(TrainingConfig config) {
    final questions = QuestionGenerator.generate(config, config.questionCount);
    state = TrainingSessionState(
      sessionState: SessionState.playing,
      questions: questions,
      currentIndex: 0,
      records: [],
      config: config,
    );
  }

  Future<void> playCurrentQuestion() async {
    final question = state.currentQuestion;
    if (question == null) return;

    state = TrainingSessionState(
      sessionState: SessionState.playing,
      questions: state.questions,
      currentIndex: state.currentIndex,
      records: state.records,
      config: state.config,
      questionStartTime: DateTime.now(),
    );

    await _playQuestionAudio(question);
    if (!identical(state.currentQuestion, question)) return;
    state = TrainingSessionState(
      sessionState: SessionState.waitingForAnswer,
      questions: state.questions,
      currentIndex: state.currentIndex,
      records: state.records,
      config: state.config,
      questionStartTime: DateTime.now(),
    );
  }

  Future<void> replayQuestion() async {
    final question = state.currentQuestion;
    if (question == null) return;
    await _playQuestionAudio(question);
  }

  Future<void> _playQuestionAudio(Question question) async {
    final engine = _ref.read(soundFontEngineProvider);
    const noteDuration = Duration(milliseconds: 800);
    const chordDuration = Duration(milliseconds: 1000);
    const gapBetween = Duration(milliseconds: 320);

    if (state.config.mode == TrainingMode.chordDegree &&
        question.referenceChord != null &&
        question.targetChord != null) {
      await engine.playChordSequence(
        [question.referenceChord!.midiNotes, question.targetChord!.midiNotes],
        chordDuration,
        gapBetween,
      );
      await Future.delayed(chordDuration * 2 + gapBetween);
      return;
    }

    if (state.config.mode == TrainingMode.chordQuality &&
        question.targetChord != null) {
      await engine.playChord(question.targetChord!.midiNotes, chordDuration);
      await Future.delayed(chordDuration);
      return;
    }

    if (question.referenceNote != null) {
      await engine.playSequence(
        [question.referenceNote!.midiNumber, question.targetNote.midiNumber],
        noteDuration,
        gapBetween,
      );
      await Future.delayed(noteDuration * 2 + gapBetween);
      return;
    }

    await engine.playNote(question.targetNote.midiNumber, noteDuration);
    await Future.delayed(noteDuration);
  }

  void submitAnswer(dynamic userAnswer) {
    final question = state.currentQuestion;
    if (question == null ||
        state.sessionState != SessionState.waitingForAnswer) {
      return;
    }

    final isCorrect = _checkAnswer(question, state.config.mode, userAnswer);
    final responseTimeMs = DateTime.now()
        .difference(state.questionStartTime!)
        .inMilliseconds;

    if (!isCorrect &&
        question.chordQuality != null &&
        userAnswer is ChordQuality) {
      final root = question.targetChord!.midiNotes.first;
      _ref
          .read(soundFontEngineProvider)
          .playChordSequence(
            [
              [for (final n in userAnswer.offsets) root + n],
              question.targetChord!.midiNotes,
            ],
            const Duration(milliseconds: 850),
            const Duration(milliseconds: 160),
          );
    }
    final record = AnswerRecord(
      questionIndex: state.currentIndex,
      question: question,
      userAnswer: userAnswer,
      isCorrect: isCorrect,
      responseTimeMs: responseTimeMs,
    );

    state = TrainingSessionState(
      sessionState: SessionState.answered,
      questions: state.questions,
      currentIndex: state.currentIndex,
      records: [...state.records, record],
      config: state.config,
      questionStartTime: state.questionStartTime,
    );
  }

  void nextQuestion() {
    final nextIndex = state.currentIndex + 1;
    if (nextIndex >= state.questions.length) {
      state = TrainingSessionState(
        sessionState: SessionState.finished,
        questions: state.questions,
        currentIndex: state.currentIndex,
        records: state.records,
        config: state.config,
      );
    } else {
      state = TrainingSessionState(
        sessionState: SessionState.playing,
        questions: state.questions,
        currentIndex: nextIndex,
        records: state.records,
        config: state.config,
      );
    }
  }

  void reset() {
    state = const TrainingSessionState();
  }

  bool _checkAnswer(Question question, TrainingMode mode, dynamic userAnswer) {
    switch (mode) {
      case TrainingMode.absolutePitch:
      case TrainingMode.relativeTargetNote:
        return userAnswer == question.targetNote.midiNumber;
      case TrainingMode.relativeInterval:
        return userAnswer is IntervalType &&
            userAnswer.semitones == question.interval?.semitones;
      case TrainingMode.chordDegree:
        return userAnswer is ChordDegree && userAnswer == question.chordDegree;
      case TrainingMode.chordQuality:
        return userAnswer is ChordQuality &&
            userAnswer == question.chordQuality;
    }
  }

  SessionResult buildResult() {
    return SessionResult(
      completedAt: DateTime.now(),
      config: state.config,
      records: state.records,
    );
  }
}

final trainingSessionProvider =
    StateNotifierProvider<TrainingSessionNotifier, TrainingSessionState>(
      (ref) => TrainingSessionNotifier(ref),
    );

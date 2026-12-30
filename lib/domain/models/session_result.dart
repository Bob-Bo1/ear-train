import 'question.dart';
import 'training_config.dart';

class AnswerRecord {
  final int questionIndex;
  final Question question;
  final dynamic userAnswer;
  final bool isCorrect;
  final int responseTimeMs;

  const AnswerRecord({
    required this.questionIndex,
    required this.question,
    required this.userAnswer,
    required this.isCorrect,
    required this.responseTimeMs,
  });
}

class SessionResult {
  final DateTime completedAt;
  final TrainingConfig config;
  final List<AnswerRecord> records;

  const SessionResult({
    required this.completedAt,
    required this.config,
    required this.records,
  });

  int get totalQuestions => records.length;
  int get correctAnswers => records.where((r) => r.isCorrect).length;
  double get accuracy =>
      totalQuestions > 0 ? correctAnswers / totalQuestions : 0;
  int get totalDurationMs =>
      records.fold(0, (sum, r) => sum + r.responseTimeMs);

  Duration get totalDuration => Duration(milliseconds: totalDurationMs);
  Duration get averageResponseTime =>
      Duration(milliseconds: totalDurationMs ~/ (totalQuestions.clamp(1, 9999)));
}

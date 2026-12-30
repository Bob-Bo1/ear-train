import 'package:flutter/material.dart';

import '../../core/audio/midi_utils.dart';
import '../../core/theme/app_colors.dart';
import '../../domain/enums/training_mode.dart';
import '../../domain/models/question.dart';

class FeedbackOverlay extends StatelessWidget {
  final bool isCorrect;
  final Question question;
  final TrainingMode mode;
  final bool compact;

  const FeedbackOverlay({
    super.key,
    required this.isCorrect,
    required this.question,
    required this.mode,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final correctAnswer = _getCorrectAnswerText();

    return Container(
      padding: EdgeInsets.all(compact ? 12 : 20),
      decoration: BoxDecoration(
        color: isCorrect
            ? AppColors.correct.withAlpha(25)
            : AppColors.wrong.withAlpha(25),
        borderRadius: BorderRadius.circular(compact ? 14 : 16),
        border: Border.all(
          color: isCorrect ? AppColors.correct : AppColors.wrong,
        ),
      ),
      child: Row(
        children: [
          Icon(
            isCorrect ? Icons.check_circle : Icons.cancel,
            color: isCorrect ? AppColors.correct : AppColors.wrong,
            size: compact ? 24 : 32,
          ),
          SizedBox(width: compact ? 10 : 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isCorrect ? '回答正确' : '回答错误',
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: compact ? 15 : 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                SizedBox(height: compact ? 2 : 4),
                Text(
                  '正确答案：$correctAnswer',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: compact ? 12 : 14,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _getCorrectAnswerText() {
    switch (mode) {
      case TrainingMode.absolutePitch:
      case TrainingMode.relativeTargetNote:
        return MidiUtils.midiToNoteName(question.targetNote.midiNumber);
      case TrainingMode.relativeInterval:
        return question.interval?.name ?? '';
      case TrainingMode.chordDegree:
        return question.chordDegree?.label ?? '';
      case TrainingMode.chordQuality:
        return question.chordQuality?.label ?? '';
    }
  }
}

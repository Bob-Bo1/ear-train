import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/app_router.dart';
import '../../data/providers/training_session_provider.dart';
import '../../domain/models/session_result.dart';
import '../theme/stage_theme.dart';

class ResultScreen extends ConsumerWidget {
  const ResultScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final result = GoRouterState.of(context).extra as SessionResult?;

    if (result == null) {
      return const StageScaffold(
        appBar: StageAppBar(),
        child: Center(
          child: Text(
            '没有训练数据',
            style: TextStyle(color: StageTheme.textSecondary),
          ),
        ),
      );
    }

    final accuracy = (result.accuracy * 100).round();
    final avgSeconds = result.averageResponseTime.inMilliseconds / 1000;

    return StageScaffold(
      appBar: StageAppBar(
        title: '练习结果',
        leading: IconButton(
          tooltip: '返回首页',
          icon: const Icon(Icons.close_rounded),
          onPressed: () => context.go(AppRouter.home),
        ),
      ),
      child: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 18),
              children: [
                _ScoreHero(
                  accuracy: accuracy,
                  correct: result.correctAnswers,
                  total: result.totalQuestions,
                ),
                const SizedBox(height: 24),
                _StatsRow(result: result, avgSeconds: avgSeconds),
                const SizedBox(height: 24),
                _TipCard(accuracy: accuracy),
              ],
            ),
          ),
          SafeArea(
            top: false,
            minimum: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                FilledButton(
                  onPressed: () {
                    ref.read(trainingSessionProvider.notifier).reset();
                    context.go(AppRouter.training);
                  },
                  style: StageTheme.primaryButtonStyle(),
                  child: const Text('再来一组'),
                ),
                const SizedBox(height: 10),
                OutlinedButton(
                  onPressed: () => context.go(AppRouter.earTraining),
                  style: StageTheme.secondaryButtonStyle(height: 50),
                  child: const Text('返回配置'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ScoreHero extends StatelessWidget {
  final int accuracy;
  final int correct;
  final int total;

  const _ScoreHero({
    required this.accuracy,
    required this.correct,
    required this.total,
  });

  @override
  Widget build(BuildContext context) {
    final title = accuracy >= 80
        ? '状态不错'
        : accuracy >= 60
        ? '继续加油'
        : '多多练习';

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 24),
      decoration: StageTheme.panelDecoration(radius: 22),
      child: Column(
        children: [
          SizedBox(
            width: 148,
            height: 148,
            child: Stack(
              fit: StackFit.expand,
              children: [
                CircularProgressIndicator(
                  value: accuracy / 100,
                  strokeWidth: 12,
                  strokeCap: StrokeCap.round,
                  backgroundColor: StageTheme.line,
                  color: StageTheme.accent,
                ),
                Center(
                  child: Text(
                    '$accuracy%',
                    style: const TextStyle(
                      color: StageTheme.textPrimary,
                      fontSize: 36,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Text(
            title,
            style: const TextStyle(
              color: StageTheme.textPrimary,
              fontSize: 22,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            '$total 题中答对 $correct 题',
            style: const TextStyle(
              color: StageTheme.textSecondary,
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatsRow extends StatelessWidget {
  final SessionResult result;
  final double avgSeconds;

  const _StatsRow({required this.result, required this.avgSeconds});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _StatCard(
            icon: Icons.timer_rounded,
            value: '${avgSeconds.toStringAsFixed(1)}s',
            label: '平均用时',
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _StatCard(
            icon: Icons.tag_rounded,
            value: '${result.totalQuestions}',
            label: '总题数',
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _StatCard(
            icon: Icons.library_music_rounded,
            value: result.config.mode.label,
            label: '训练模式',
          ),
        ),
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  final IconData icon;
  final String value;
  final String label;

  const _StatCard({
    required this.icon,
    required this.value,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 94,
      padding: const EdgeInsets.all(10),
      decoration: StageTheme.panelDecoration(radius: 14),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: StageTheme.accent, size: 20),
          const SizedBox(height: 8),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: StageTheme.textPrimary,
              fontSize: 15,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: const TextStyle(
              color: StageTheme.textSecondary,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}

class _TipCard extends StatelessWidget {
  final int accuracy;

  const _TipCard({required this.accuracy});

  @override
  Widget build(BuildContext context) {
    final tip = accuracy >= 80
        ? '保持这个节奏，下轮可以扩大范围或切换练习类型。'
        : accuracy >= 60
        ? '建议把容易混淆的答案单独记下来，再做一组巩固。'
        : '先用较小范围练稳定，听清参考和目标的关系后再提速。';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: StageTheme.panelDecoration(radius: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '练习建议',
            style: TextStyle(
              color: StageTheme.textPrimary,
              fontSize: 17,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            tip,
            style: const TextStyle(
              color: StageTheme.textSecondary,
              fontSize: 13,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }
}

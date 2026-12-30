import '../../data/providers/fretboard_provider.dart';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/app_router.dart';
import '../../data/providers/fretboard_find_note_training_provider.dart';
import '../../domain/models/guitar_string.dart';
import '../../domain/models/note.dart';
import '../theme/stage_theme.dart';
import '../utils/page_orientation.dart';

class FretboardFindNoteTrainingScreen extends ConsumerStatefulWidget {
  const FretboardFindNoteTrainingScreen({super.key});

  @override
  ConsumerState<FretboardFindNoteTrainingScreen> createState() =>
      _FretboardFindNoteTrainingScreenState();
}

class _FretboardFindNoteTrainingScreenState
    extends ConsumerState<FretboardFindNoteTrainingScreen> {
  bool _lockedLandscape = false;
  bool _portrait = false;

  @override
  void dispose() {
    PageOrientation.portrait();
    super.dispose();
  }

  Future<void> _enterLandscape() async {
    setState(() {
      _portrait = false;
      _lockedLandscape = true;
    });
    await PageOrientation.landscape();
  }

  Future<void> _restorePortrait() async {
    setState(() {
      _portrait = true;
      _lockedLandscape = false;
    });
    await PageOrientation.portrait();
  }

  void _exitToFretboard() {
    PageOrientation.portrait();
    ref.read(fretboardFindNoteTrainingProvider.notifier).reset();
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRouter.fretboard);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(fretboardFindNoteTrainingProvider);
    final notifier = ref.read(fretboardFindNoteTrainingProvider.notifier);
    final isLandscape =
        !_portrait &&
            MediaQuery.sizeOf(context).width >
                MediaQuery.sizeOf(context).height ||
        _lockedLandscape;

    return StageScaffold(
      appBar: isLandscape
          ? StageAppBar(
              title: '找音训练',
              leading: IconButton(
                tooltip: '返回指板',
                icon: const Icon(Icons.arrow_back),
                onPressed: _exitToFretboard,
              ),
            )
          : StageAppBar(
              title: _titleFor(state),
              leading: IconButton(
                tooltip: '返回指板',
                icon: const Icon(Icons.close_rounded),
                onPressed: _exitToFretboard,
              ),
              actions: [
                IconButton(
                  tooltip: '横屏练习',
                  icon: const Icon(Icons.stay_current_landscape_rounded),
                  onPressed: _enterLandscape,
                ),
              ],
            ),
      child: isLandscape
          ? _LandscapeTrainingView(
              state: state,
              notifier: notifier,
              onRestorePortrait: _restorePortrait,
              onExit: _exitToFretboard,
            )
          : _PortraitTrainingView(
              state: state,
              notifier: notifier,
              onExit: _exitToFretboard,
            ),
    );
  }

  String _titleFor(FretboardFindNoteTrainingState state) {
    if (state.phase == FretboardFindNotePhase.finished) return '训练结果';
    if (state.phase == FretboardFindNotePhase.idle) return '找音配置';
    return '${state.currentIndex + 1} / ${state.totalCount}';
  }
}

class _PortraitTrainingView extends StatelessWidget {
  final FretboardFindNoteTrainingState state;
  final FretboardFindNoteTrainingNotifier notifier;
  final VoidCallback onExit;

  const _PortraitTrainingView({
    required this.state,
    required this.notifier,
    required this.onExit,
  });

  @override
  Widget build(BuildContext context) {
    switch (state.phase) {
      case FretboardFindNotePhase.idle:
        return _ConfigView(onStart: notifier.start);
      case FretboardFindNotePhase.finished:
        return _ResultView(
          state: state,
          onRestart: notifier.start,
          onExit: onExit,
        );
      case FretboardFindNotePhase.answering:
      case FretboardFindNotePhase.submitted:
        return Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
                children: [
                  _QuestionHeader(state: state),
                  const SizedBox(height: 16),
                  _FindNoteFretboard(
                    state: state,
                    onToggle: notifier.togglePosition,
                  ),
                  if (state.phase == FretboardFindNotePhase.submitted) ...[
                    const SizedBox(height: 14),
                    const _FeedbackLegend(),
                  ],
                ],
              ),
            ),
            SafeArea(
              top: false,
              minimum: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              child: _BottomAction(state: state, notifier: notifier),
            ),
          ],
        );
    }
  }
}

class _LandscapeTrainingView extends StatelessWidget {
  final FretboardFindNoteTrainingState state;
  final FretboardFindNoteTrainingNotifier notifier;
  final VoidCallback onRestorePortrait;
  final VoidCallback onExit;

  const _LandscapeTrainingView({
    required this.state,
    required this.notifier,
    required this.onRestorePortrait,
    required this.onExit,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
          child: Row(
            children: [
              SizedBox(
                width: 230,
                child: _LandscapeSidePanel(
                  state: state,
                  notifier: notifier,
                  onExit: onExit,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: state.phase == FretboardFindNotePhase.finished
                    ? _ResultView(
                        state: state,
                        onRestart: notifier.start,
                        onExit: onExit,
                        compact: true,
                      )
                    : _FindNoteFretboard(
                        state: state,
                        onToggle: notifier.togglePosition,
                        compact: true,
                      ),
              ),
            ],
          ),
        ),
        Positioned(
          top: 8,
          right: 10,
          child: IconButton.filledTonal(
            tooltip: '恢复竖屏',
            icon: const Icon(Icons.stay_current_portrait_rounded),
            onPressed: onRestorePortrait,
            style: IconButton.styleFrom(
              backgroundColor: StageTheme.panelSoft,
              foregroundColor: StageTheme.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}

class _LandscapeSidePanel extends StatelessWidget {
  final FretboardFindNoteTrainingState state;
  final FretboardFindNoteTrainingNotifier notifier;
  final VoidCallback onExit;

  const _LandscapeSidePanel({
    required this.state,
    required this.notifier,
    required this.onExit,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: const BoxDecoration(color: StageTheme.panel),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    state.phase == FretboardFindNotePhase.idle
                        ? '找音配置'
                        : state.phase == FretboardFindNotePhase.finished
                        ? '训练结果'
                        : '${state.currentIndex + 1} / ${state.totalCount}',
                    style: const TextStyle(
                      color: StageTheme.textPrimary,
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            if (state.phase == FretboardFindNotePhase.idle)
              _ConfigSummary(onStart: notifier.start)
            else if (state.phase == FretboardFindNotePhase.finished)
              _ResultSummary(state: state)
            else ...[
              _QuestionHeader(state: state, compact: true),
              const SizedBox(height: 18),
              _BottomAction(state: state, notifier: notifier),
              if (state.phase == FretboardFindNotePhase.submitted) ...[
                const SizedBox(height: 12),
                const _FeedbackLegend(compact: true),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

class _ConfigView extends ConsumerWidget {
  final VoidCallback onStart;

  const _ConfigView({required this.onStart});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final keyName = ref.watch(currentKeyProvider).shortName;
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
            children: [
              const Text(
                '指板找音训练',
                style: TextStyle(
                  color: StageTheme.textPrimary,
                  fontSize: 26,
                  height: 1.1,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 5),
              const Text(
                '把音名落到指板位置上',
                style: TextStyle(color: StageTheme.textSecondary, fontSize: 13),
              ),
              const SizedBox(height: 28),
              _ConfigCard(label: '调性', value: '$keyName Major', badge: '调'),
              const SizedBox(height: 10),
              const _ConfigCard(label: '品位范围', value: '0 - 12', badge: '品'),
              const SizedBox(height: 10),
              const _ConfigCard(label: '题目数量', value: '10 题', badge: '题'),
              const SizedBox(height: 10),
              const _ConfigCard(label: '出题范围', value: '调内音', badge: '音'),
            ],
          ),
        ),
        SafeArea(
          top: false,
          minimum: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: FilledButton(
            onPressed: onStart,
            style: StageTheme.primaryButtonStyle(),
            child: const Text('开始训练'),
          ),
        ),
      ],
    );
  }
}

class _ConfigSummary extends ConsumerWidget {
  final VoidCallback onStart;

  const _ConfigSummary({required this.onStart});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final keyName = ref.watch(currentKeyProvider).shortName;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          '指板找音训练',
          style: TextStyle(
            color: StageTheme.textPrimary,
            fontSize: 24,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          '$keyName Major · 0-12 品 · 10 题',
          style: const TextStyle(color: StageTheme.textSecondary, fontSize: 13),
        ),
        const SizedBox(height: 20),
        FilledButton(
          onPressed: onStart,
          style: StageTheme.primaryButtonStyle(height: 50),
          child: const Text('开始训练'),
        ),
      ],
    );
  }
}

class _ConfigCard extends StatelessWidget {
  final String label;
  final String value;
  final String badge;

  const _ConfigCard({
    required this.label,
    required this.value,
    required this.badge,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: StageTheme.panelDecoration(radius: 16),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: StageTheme.accentSoft,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              badge,
              style: const TextStyle(
                color: StageTheme.accent,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    color: StageTheme.textPrimary,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                const Text(
                  '点击可调整',
                  style: TextStyle(color: StageTheme.textMuted, fontSize: 12),
                ),
              ],
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              color: StageTheme.accent,
              fontSize: 13,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(width: 6),
          const Icon(
            Icons.chevron_right_rounded,
            color: StageTheme.textSecondary,
          ),
        ],
      ),
    );
  }
}

class _QuestionHeader extends ConsumerWidget {
  final FretboardFindNoteTrainingState state;
  final bool compact;

  const _QuestionHeader({required this.state, this.compact = false});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final keyName = ref.watch(currentKeyProvider).shortName;
    final question = state.currentQuestion;
    final record = state.latestRecord;
    final noteName = question?.noteName ?? '-';
    final subtitle =
        state.phase == FretboardFindNotePhase.submitted && record != null
        ? '找对 ${record.correctSelected.length} 个 · 漏 ${record.missed.length} 个 · 误选 ${record.wrongSelected.length} 个'
        : '$keyName Major · 0-12 品 · 已选 ${state.selectedPositionIds.length} 个';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '找出所有 $noteName',
          style: TextStyle(
            color: StageTheme.textPrimary,
            fontSize: compact ? 24 : 26,
            height: 1.1,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          subtitle,
          style: TextStyle(
            color: StageTheme.textSecondary,
            fontSize: compact ? 12 : 13,
          ),
        ),
      ],
    );
  }
}

class _FindNoteFretboard extends StatelessWidget {
  final FretboardFindNoteTrainingState state;
  final ValueChanged<String> onToggle;
  final bool compact;

  const _FindNoteFretboard({
    required this.state,
    required this.onToggle,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final strings = GuitarString.standardTuning.reversed.toList();

    return LayoutBuilder(
      builder: (context, constraints) {
        final canvasWidth = compact
            ? math.max(640.0, constraints.maxWidth - 28)
            : 560.0;
        final canvasHeight = compact
            ? math.max(260.0, constraints.maxHeight - 28)
            : 360.0;
        final spec = _TrainingBoardSpec(
          width: canvasWidth,
          height: canvasHeight,
          compact: compact,
        );

        return Container(
          padding: EdgeInsets.all(compact ? 12 : 14),
          decoration: StageTheme.panelDecoration(radius: 18),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SizedBox(
              width: canvasWidth,
              height: canvasHeight,
              child: Stack(
                children: [
                  CustomPaint(
                    size: Size(canvasWidth, canvasHeight),
                    painter: _TrainingBoardPainter(spec),
                  ),
                  for (var fret = 0; fret <= 12; fret++)
                    for (
                      var stringIndex = 0;
                      stringIndex < strings.length;
                      stringIndex++
                    )
                      _TrainingPositionDot(
                        spec: spec,
                        fret: fret,
                        stringNumber: strings[stringIndex].number,
                        stringIndex: stringIndex,
                        noteName: Note.fromMidi(
                          strings[stringIndex].midiAtFret(fret),
                        ).name,
                        state: state,
                        onToggle: onToggle,
                      ),
                  for (var fret = 0; fret <= 12; fret++)
                    Positioned(
                      left: spec.xForFret(fret) - 5,
                      bottom: 0,
                      child: Text(
                        '$fret',
                        style: TextStyle(
                          color: StageTheme.textMuted,
                          fontSize: compact ? 10 : 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  for (var index = 0; index < strings.length; index++)
                    Positioned(
                      left: 0,
                      top: spec.yForString(index) - 7,
                      child: Text(
                        '${strings[index].number}弦',
                        style: TextStyle(
                          color: StageTheme.textSecondary,
                          fontSize: compact ? 10 : 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _TrainingPositionDot extends StatelessWidget {
  final _TrainingBoardSpec spec;
  final int fret;
  final int stringNumber;
  final int stringIndex;
  final String noteName;
  final FretboardFindNoteTrainingState state;
  final ValueChanged<String> onToggle;

  const _TrainingPositionDot({
    required this.spec,
    required this.fret,
    required this.stringNumber,
    required this.stringIndex,
    required this.noteName,
    required this.state,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final id = positionId(stringNumber, fret);
    final selected = state.selectedPositionIds.contains(id);
    final record = state.latestRecord;
    final submitted = state.phase == FretboardFindNotePhase.submitted;
    final targetName = state.currentQuestion?.noteName;
    final correct =
        state.currentQuestion?.correctPositionIds.contains(id) ?? false;
    final correctSelected = record?.correctSelected.contains(id) ?? false;
    final missed = record?.missed.contains(id) ?? false;
    final wrong = record?.wrongSelected.contains(id) ?? false;
    final showLabel = selected || submitted && (correct || wrong);
    final touchSize = spec.compact ? 42.0 : 44.0;
    final dotSize = spec.compact ? 28.0 : 30.0;

    Color fill = Colors.transparent;
    Color border = StageTheme.line;
    Color textColor = StageTheme.textPrimary;
    double borderWidth = 1;

    if (submitted) {
      if (correctSelected) {
        fill = StageTheme.correct;
        border = StageTheme.correct;
        textColor = StageTheme.background;
      } else if (missed) {
        fill = Colors.transparent;
        border = StageTheme.accent;
        textColor = StageTheme.accent;
        borderWidth = 2.4;
      } else if (wrong) {
        fill = StageTheme.wrong;
        border = StageTheme.wrong;
        textColor = StageTheme.textPrimary;
      } else {
        fill = const Color(0xFF14141F);
        border = const Color(0xFF252536);
        textColor = StageTheme.textMuted;
      }
    } else if (selected) {
      fill = StageTheme.accent;
      border = StageTheme.accent;
      textColor = StageTheme.accentText;
    } else {
      fill = const Color(0xFF151522);
      border = const Color(0xFF2A2A3D);
      textColor = StageTheme.textMuted;
    }

    return Positioned(
      left: spec.xForFret(fret) - touchSize / 2,
      top: spec.yForString(stringIndex) - touchSize / 2,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: state.phase == FretboardFindNotePhase.answering
            ? () => onToggle(id)
            : null,
        child: SizedBox(
          width: touchSize,
          height: touchSize,
          child: Center(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 140),
              width: dotSize,
              height: dotSize,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: fill,
                shape: BoxShape.circle,
                border: Border.all(color: border, width: borderWidth),
                boxShadow: (selected || correctSelected)
                    ? const [
                        BoxShadow(
                          color: StageTheme.accentSoft,
                          blurRadius: 12,
                          spreadRadius: 1,
                        ),
                      ]
                    : null,
              ),
              child: showLabel
                  ? Text(
                      submitted ? noteName : targetName ?? noteName,
                      style: TextStyle(
                        color: textColor,
                        fontSize: spec.compact ? 10 : 11,
                        fontWeight: FontWeight.w900,
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
          ),
        ),
      ),
    );
  }
}

class _TrainingBoardSpec {
  final double width;
  final double height;
  final bool compact;

  const _TrainingBoardSpec({
    required this.width,
    required this.height,
    required this.compact,
  });

  double get leftPad => compact ? 54 : 44;
  double get rightPad => compact ? 22 : 26;
  double get topPad => compact ? 42 : 54;
  double get bottomPad => compact ? 34 : 42;
  double get fretGap => (width - leftPad - rightPad) / 12;
  double get stringGap => (height - topPad - bottomPad) / 5;

  double xForFret(int fret) => leftPad + fret * fretGap;
  double yForString(int index) => topPad + index * stringGap;
}

class _TrainingBoardPainter extends CustomPainter {
  final _TrainingBoardSpec spec;

  const _TrainingBoardPainter(this.spec);

  @override
  void paint(Canvas canvas, Size size) {
    final stringPaint = Paint()..color = const Color(0xFF7E786E);
    final fretPaint = Paint()
      ..color = const Color(0xFF343449)
      ..strokeWidth = 1;
    final nutPaint = Paint()
      ..color = StageTheme.line
      ..strokeWidth = 4;

    for (var index = 0; index < 6; index++) {
      final y = spec.yForString(index);
      canvas.drawLine(
        Offset(spec.leftPad, y),
        Offset(spec.xForFret(12), y),
        stringPaint..strokeWidth = 1.1 + index * 0.22,
      );
    }

    for (var fret = 0; fret <= 12; fret++) {
      final x = spec.xForFret(fret);
      canvas.drawLine(
        Offset(x, spec.topPad - 22),
        Offset(x, spec.yForString(5) + 22),
        fret == 0 ? nutPaint : fretPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _TrainingBoardPainter oldDelegate) {
    return oldDelegate.spec != spec;
  }
}

class _BottomAction extends StatelessWidget {
  final FretboardFindNoteTrainingState state;
  final FretboardFindNoteTrainingNotifier notifier;

  const _BottomAction({required this.state, required this.notifier});

  @override
  Widget build(BuildContext context) {
    if (state.phase == FretboardFindNotePhase.answering) {
      return FilledButton(
        onPressed: state.canSubmit ? notifier.submit : null,
        style: StageTheme.primaryButtonStyle(),
        child: const Text('提交'),
      );
    }

    if (state.phase == FretboardFindNotePhase.submitted) {
      final isLast = state.currentIndex + 1 >= state.totalCount;
      return FilledButton(
        onPressed: notifier.nextQuestion,
        style: StageTheme.primaryButtonStyle(),
        child: Text(isLast ? '查看结果' : '下一题'),
      );
    }

    return const SizedBox.shrink();
  }
}

class _FeedbackLegend extends StatelessWidget {
  final bool compact;

  const _FeedbackLegend({this.compact = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(compact ? 12 : 14),
      decoration: StageTheme.panelDecoration(radius: 14),
      child: Wrap(
        spacing: 12,
        runSpacing: 8,
        children: const [
          _LegendItem(color: StageTheme.correct, label: '绿色点对', filled: true),
          _LegendItem(color: StageTheme.accent, label: '黄色漏选', filled: false),
          _LegendItem(color: StageTheme.wrong, label: '红色误选', filled: true),
        ],
      ),
    );
  }
}

class _LegendItem extends StatelessWidget {
  final Color color;
  final String label;
  final bool filled;

  const _LegendItem({
    required this.color,
    required this.label,
    required this.filled,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 14,
          height: 14,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: filled ? color : Colors.transparent,
            border: Border.all(color: color, width: 2),
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(color: StageTheme.textSecondary, fontSize: 12),
        ),
      ],
    );
  }
}

class _ResultView extends StatelessWidget {
  final FretboardFindNoteTrainingState state;
  final VoidCallback onRestart;
  final VoidCallback onExit;
  final bool compact;

  const _ResultView({
    required this.state,
    required this.onRestart,
    required this.onExit,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: EdgeInsets.fromLTRB(
              compact ? 14 : 20,
              compact ? 12 : 18,
              compact ? 14 : 20,
              16,
            ),
            children: [
              _ResultSummary(state: state, centered: !compact),
              const SizedBox(height: 22),
              _ResultStats(state: state),
              const SizedBox(height: 22),
              _AdviceCard(state: state),
            ],
          ),
        ),
        SafeArea(
          top: false,
          minimum: EdgeInsets.fromLTRB(
            compact ? 14 : 20,
            0,
            compact ? 14 : 20,
            16,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              FilledButton(
                onPressed: onRestart,
                style: StageTheme.primaryButtonStyle(),
                child: const Text('再练一轮'),
              ),
              const SizedBox(height: 10),
              OutlinedButton(
                onPressed: onExit,
                style: StageTheme.secondaryButtonStyle(height: 50),
                child: const Text('返回指板'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ResultSummary extends StatelessWidget {
  final FretboardFindNoteTrainingState state;
  final bool centered;

  const _ResultSummary({required this.state, this.centered = false});

  @override
  Widget build(BuildContext context) {
    final score = state.averageScore.round();

    return Container(
      padding: const EdgeInsets.fromLTRB(18, 20, 18, 20),
      decoration: StageTheme.panelDecoration(radius: 18),
      child: Column(
        crossAxisAlignment: centered
            ? CrossAxisAlignment.center
            : CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 124,
            height: 124,
            child: Stack(
              fit: StackFit.expand,
              children: [
                CircularProgressIndicator(
                  value: score / 100,
                  strokeWidth: 10,
                  strokeCap: StrokeCap.round,
                  backgroundColor: StageTheme.line,
                  color: StageTheme.accent,
                ),
                Center(
                  child: Text(
                    '$score',
                    style: const TextStyle(
                      color: StageTheme.textPrimary,
                      fontSize: 34,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            '平均分',
            style: TextStyle(color: StageTheme.textSecondary, fontSize: 13),
          ),
        ],
      ),
    );
  }
}

class _ResultStats extends StatelessWidget {
  final FretboardFindNoteTrainingState state;

  const _ResultStats({required this.state});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _StatCard(value: '${state.perfectCount}', label: '全对题'),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _StatCard(value: '${state.missedCount}', label: '漏选'),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _StatCard(value: '${state.wrongCount}', label: '误选'),
        ),
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  final String value;
  final String label;

  const _StatCard({required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 92,
      alignment: Alignment.center,
      decoration: StageTheme.panelDecoration(radius: 14),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            value,
            style: const TextStyle(
              color: StageTheme.accent,
              fontSize: 24,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 6),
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

class _AdviceCard extends StatelessWidget {
  final FretboardFindNoteTrainingState state;

  const _AdviceCard({required this.state});

  @override
  Widget build(BuildContext context) {
    final advice = state.averageScore >= 85
        ? '状态不错。下一轮可以尝试加快选择速度。'
        : state.missedCount >= state.wrongCount
        ? '容易漏选，建议先盯住 0-5 品的小范围重复练。'
        : '误选偏多，先放慢速度，按弦逐行确认后再提交。';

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
            advice,
            style: const TextStyle(
              color: StageTheme.textSecondary,
              fontSize: 13,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}

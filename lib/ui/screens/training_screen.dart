import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/audio/midi_utils.dart';
import '../../core/router/app_router.dart';
import '../../data/providers/audio_provider.dart';
import '../../data/providers/training_config_provider.dart';
import '../../data/providers/training_session_provider.dart';
import '../../domain/enums/chord_degree.dart';
import '../../domain/enums/chord_quality.dart';
import '../../domain/enums/input_mode.dart';
import '../../domain/enums/interval_type.dart';
import '../../domain/enums/training_mode.dart';
import '../../domain/models/question.dart';
import '../../domain/models/training_config.dart';
import '../theme/stage_theme.dart';
import '../utils/page_orientation.dart';
import '../widgets/feedback_overlay.dart';
import '../widgets/interval_buttons.dart';
import '../widgets/note_buttons.dart';
import '../widgets/piano_keyboard.dart';

enum _PracticeSkin {
  studio('Studio', '舞台'),
  sheet('Sheet', '谱面');

  final String title;
  final String label;

  const _PracticeSkin(this.title, this.label);
}

class TrainingScreen extends ConsumerStatefulWidget {
  const TrainingScreen({super.key});

  @override
  ConsumerState<TrainingScreen> createState() => _TrainingScreenState();
}

class _TrainingScreenState extends ConsumerState<TrainingScreen> {
  dynamic _userAnswer;
  bool _pianoMode = false;
  bool _lockedLandscape = false;
  bool _portrait = false;
  late final VoidCallback _stopAudio;
  @override
  void initState() {
    super.initState();
    _stopAudio = ref.read(soundFontEngineProvider).allNotesOff;
  }

  _PracticeSkin _skin = _PracticeSkin.studio;

  @override
  void dispose() {
    PageOrientation.portrait();
    _stopAudio();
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

  void _exitTraining() {
    PageOrientation.portrait();
    ref.read(trainingSessionProvider.notifier).reset();
    ref.read(soundFontEngineProvider).allNotesOff();
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRouter.earTraining);
    }
  }

  void _startSession() {
    final config = ref.read(trainingConfigProvider);
    ref.read(trainingSessionProvider.notifier).start(config);
    _playCurrent();
  }

  Future<void> _playCurrent() async {
    await ref.read(trainingSessionProvider.notifier).playCurrentQuestion();
    if (!mounted) return;
    setState(() {
      _userAnswer = null;
      _pianoMode = false;
    });
  }

  Future<void> _replay() async {
    await ref.read(trainingSessionProvider.notifier).replayQuestion();
  }

  void _submitAnswer(dynamic answer) {
    setState(() {
      _userAnswer = answer;
      _pianoMode = true;
    });
    ref.read(trainingSessionProvider.notifier).submitAnswer(answer);
  }

  void _nextQuestion() {
    final session = ref.read(trainingSessionProvider);
    if (session.isLastQuestion &&
        session.sessionState == SessionState.answered) {
      ref.read(trainingSessionProvider.notifier).nextQuestion();
      final result = ref.read(trainingSessionProvider.notifier).buildResult();
      PageOrientation.portrait();
      context.pushReplacement(AppRouter.result, extra: result);
      return;
    }

    if (session.sessionState == SessionState.finished) {
      final result = ref.read(trainingSessionProvider.notifier).buildResult();
      PageOrientation.portrait();
      context.pushReplacement(AppRouter.result, extra: result);
      return;
    }

    ref.read(trainingSessionProvider.notifier).nextQuestion();
    _playCurrent();
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(trainingSessionProvider);
    final config = ref.watch(trainingConfigProvider);
    final palette = _TrainingPalette.fromSkin(_skin);
    final size = MediaQuery.sizeOf(context);
    final isLandscape =
        !_portrait && size.width > size.height || _lockedLandscape;

    return Scaffold(
      extendBodyBehindAppBar: true,
      backgroundColor: palette.background,
      appBar: isLandscape
          ? null
          : AppBar(
              backgroundColor: Colors.transparent,
              leading: IconButton(
                tooltip: '退出训练',
                icon: const Icon(Icons.close_rounded),
                onPressed: _exitTraining,
              ),
              title: _shouldShowStart(session)
                  ? null
                  : Text(
                      '${session.currentIndex + 1} / ${session.totalCount}',
                      style: TextStyle(
                        color: palette.textPrimary,
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
              actions: [
                if (config.timeLimitSeconds != null &&
                    session.sessionState == SessionState.waitingForAnswer)
                  _TimerWidget(
                    seconds: config.timeLimitSeconds!,
                    color: palette.textSecondary,
                  ),
                IconButton(
                  tooltip: '横屏练习',
                  icon: const Icon(Icons.stay_current_landscape_rounded),
                  onPressed: _enterLandscape,
                ),
              ],
            ),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: palette.backgroundGradient,
          ),
        ),
        child: SafeArea(
          child: isLandscape
              ? _buildLandscapeView(session, config, palette)
              : _shouldShowStart(session)
              ? _buildStartView(config, palette)
              : _buildTrainingView(session, config, palette),
        ),
      ),
    );
  }

  bool _shouldShowStart(TrainingSessionState session) {
    return session.sessionState == SessionState.idle ||
        session.sessionState == SessionState.finished ||
        session.totalCount == 0;
  }

  Widget _buildStartView(TrainingConfig config, _TrainingPalette palette) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Spacer(flex: 2),
          Icon(
            config.mode.isChord
                ? Icons.library_music_rounded
                : config.mode == TrainingMode.relativeInterval
                ? Icons.compare_arrows_rounded
                : Icons.piano_rounded,
            size: 68,
            color: palette.accent,
          ),
          const SizedBox(height: 24),
          Text(
            config.mode.label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 25,
              fontWeight: FontWeight.w800,
              color: palette.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '${config.questionCount} 题',
            style: TextStyle(fontSize: 16, color: palette.textSecondary),
          ),
          const Spacer(),
          FilledButton.icon(
            onPressed: _startSession,
            icon: const Icon(Icons.play_arrow_rounded),
            label: const Text('开始训练'),
            style: FilledButton.styleFrom(
              backgroundColor: palette.accent,
              foregroundColor: palette.accentText,
              minimumSize: const Size(double.infinity, 56),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
            ),
          ),
          const Spacer(flex: 2),
        ],
      ),
    );
  }

  Widget _buildTrainingView(
    TrainingSessionState session,
    TrainingConfig config,
    _TrainingPalette palette,
  ) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final answerHeight = config.mode.isChord
            ? (constraints.maxHeight * 0.24).clamp(118.0, 178.0)
            : (constraints.maxHeight * 0.25).clamp(104.0, 168.0);
        final canReplay =
            session.sessionState == SessionState.waitingForAnswer ||
            session.sessionState == SessionState.answered;

        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Column(
            children: [
              _buildSkinSwitch(palette),
              const SizedBox(height: 16),
              _buildPromptCard(session, config, palette, canReplay),
              const Spacer(),
              _buildAnswerDeck(session, config, palette, answerHeight),
              if (!config.mode.isChord) ...[
                const SizedBox(height: 16),
                _buildPianoModeToggle(palette),
              ],
              const SizedBox(height: 12),
              AnimatedSize(
                duration: const Duration(milliseconds: 160),
                curve: Curves.easeOut,
                child: session.sessionState == SessionState.answered
                    ? Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _buildFeedbackSection(session),
                          const SizedBox(height: 12),
                          _buildActionButton(session, palette),
                        ],
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildLandscapeView(
    TrainingSessionState session,
    TrainingConfig config,
    _TrainingPalette palette,
  ) {
    final started = !_shouldShowStart(session);

    return Stack(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
          child: Row(
            children: [
              SizedBox(
                width: 190,
                child: _buildLandscapeControlPanel(
                  session,
                  config,
                  palette,
                  started,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: started
                    ? LayoutBuilder(
                        builder: (context, constraints) {
                          final answerHeight = (constraints.maxHeight - 26)
                              .clamp(176.0, 280.0);
                          return Center(
                            child: _buildAnswerDeck(
                              session,
                              config,
                              palette,
                              answerHeight,
                              landscape: true,
                            ),
                          );
                        },
                      )
                    : _LandscapeReadyCard(config: config, palette: palette),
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
            onPressed: _restorePortrait,
            style: IconButton.styleFrom(
              backgroundColor: palette.panel,
              foregroundColor: palette.textPrimary,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildLandscapeControlPanel(
    TrainingSessionState session,
    TrainingConfig config,
    _TrainingPalette palette,
    bool started,
  ) {
    final canReplay =
        started &&
        (session.sessionState == SessionState.waitingForAnswer ||
            session.sessionState == SessionState.answered);
    final showFeedback =
        started && session.sessionState == SessionState.answered;

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(color: palette.panel),
      child: MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: const TextScaler.linear(0.9)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                IconButton(
                  tooltip: '退出训练',
                  icon: const Icon(Icons.close_rounded),
                  color: palette.textPrimary,
                  onPressed: _exitTraining,
                  style: IconButton.styleFrom(
                    fixedSize: const Size(32, 32),
                    padding: EdgeInsets.zero,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    started
                        ? '训练 ${session.currentIndex + 1} / ${session.totalCount}'
                        : '训练准备',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: palette.textPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              started
                  ? session.sessionState == SessionState.playing
                        ? '正在播放'
                        : '请选择答案'
                  : config.mode.label,
              style: TextStyle(
                color: palette.textPrimary,
                fontSize: 20,
                height: 1.05,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              started
                  ? _promptSubtitle(config.mode)
                  : '${config.questionCount} 题',
              style: TextStyle(color: palette.textSecondary, fontSize: 13),
            ),
            if (started && !showFeedback) ...[
              const SizedBox(height: 10),
              _ReplayControl(
                enabled: canReplay,
                palette: palette,
                onTap: _replay,
                compact: true,
              ),
            ] else if (!started) ...[
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _startSession,
                icon: const Icon(Icons.play_arrow_rounded),
                label: const Text('开始'),
                style: FilledButton.styleFrom(
                  backgroundColor: palette.accent,
                  foregroundColor: palette.accentText,
                  minimumSize: const Size(double.infinity, 50),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ),
            ],
            if (showFeedback) ...[
              const Spacer(),
              Flexible(child: _buildLandscapeFeedbackSection(session, palette)),
              const SizedBox(height: 6),
              _buildActionButton(session, palette, compact: true),
            ] else
              const Spacer(),
          ],
        ),
      ),
    );
  }

  Widget _buildSkinSwitch(_TrainingPalette palette) {
    return Align(
      alignment: Alignment.centerRight,
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: palette.panel.withAlpha(210),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: palette.line),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final skin in _PracticeSkin.values)
              _SkinPill(
                label: skin.label,
                selected: _skin == skin,
                palette: palette,
                onTap: () => setState(() => _skin = skin),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildPromptCard(
    TrainingSessionState session,
    TrainingConfig config,
    _TrainingPalette palette,
    bool canReplay,
  ) {
    final isPlaying = session.sessionState == SessionState.playing;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
      decoration: BoxDecoration(
        color: palette.panel,
        borderRadius: BorderRadius.circular(
          _skin == _PracticeSkin.studio ? 24 : 10,
        ),
        border: Border.all(color: palette.line),
        boxShadow: [
          BoxShadow(
            color: palette.shadow,
            blurRadius: 28,
            offset: const Offset(0, 18),
          ),
        ],
      ),
      child: Column(
        children: [
          Text(
            isPlaying ? '正在播放' : '请选择答案',
            style: TextStyle(
              color: palette.textPrimary,
              fontSize: 22,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            _promptSubtitle(config.mode),
            textAlign: TextAlign.center,
            style: TextStyle(color: palette.textSecondary, fontSize: 13),
          ),
          const SizedBox(height: 18),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 180),
            child: isPlaying
                ? _ListeningMark(
                    key: const ValueKey('playing'),
                    palette: palette,
                  )
                : _ReplayControl(
                    key: const ValueKey('replay'),
                    enabled: canReplay,
                    palette: palette,
                    onTap: _replay,
                  ),
          ),
        ],
      ),
    );
  }

  String _promptSubtitle(TrainingMode mode) {
    return switch (mode) {
      TrainingMode.relativeInterval => '先听参考，再听目标，判断音程距离',
      TrainingMode.relativeTargetNote ||
      TrainingMode.absolutePitch => '先听参考，再听目标，判断目标音',
      TrainingMode.chordDegree => '先听 C 和弦，再听目标，判断目标级数',
      TrainingMode.chordQuality => '听一个柱式和弦，判断它的属性',
    };
  }

  Widget _buildAnswerDeck(
    TrainingSessionState session,
    TrainingConfig config,
    _TrainingPalette palette,
    double answerHeight, {
    bool landscape = false,
  }) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(
        landscape ? 12 : (_skin == _PracticeSkin.studio ? 10 : 8),
        landscape ? 12 : 12,
        landscape ? 12 : (_skin == _PracticeSkin.studio ? 10 : 8),
        landscape ? 10 : 10,
      ),
      decoration: BoxDecoration(
        color: palette.keyboardBed,
        borderRadius: BorderRadius.circular(
          landscape ? 18 : (_skin == _PracticeSkin.studio ? 28 : 8),
        ),
        border: Border.all(color: palette.line),
      ),
      child: SizedBox(
        height: answerHeight,
        child: _buildInputSection(
          session,
          config,
          answerHeight,
          palette,
          landscape: landscape,
        ),
      ),
    );
  }

  Widget _buildPianoModeToggle(
    _TrainingPalette palette, {
    bool compact = false,
  }) {
    return GestureDetector(
      onTap: () => setState(() => _pianoMode = !_pianoMode),
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 8 : 12,
          vertical: compact ? 6 : 8,
        ),
        decoration: BoxDecoration(
          color: palette.panel.withAlpha(180),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: palette.line),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Switch(
              value: _pianoMode,
              onChanged: (value) => setState(() => _pianoMode = value),
              activeThumbColor: palette.accent,
            ),
            const SizedBox(width: 4),
            Text(
              '弹琴模式',
              style: TextStyle(
                color: palette.textSecondary,
                fontSize: compact ? 12 : 14,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInputSection(
    TrainingSessionState session,
    TrainingConfig config,
    double answerHeight,
    _TrainingPalette palette, {
    bool landscape = false,
  }) {
    if (session.sessionState == SessionState.idle ||
        session.sessionState == SessionState.finished) {
      return const SizedBox.shrink();
    }

    final question = session.currentQuestion;
    if (question == null) return const SizedBox.shrink();

    final enabled =
        _pianoMode || session.sessionState == SessionState.waitingForAnswer;

    if (config.mode == TrainingMode.chordDegree) {
      final values = config.chordDegreeRange.name == 'basic'
          ? ChordDegree.basic
          : ChordDegree.full;
      return _ChoiceGrid<ChordDegree>(
        values: values,
        selected: _userAnswer is ChordDegree ? _userAnswer : null,
        enabled: session.sessionState == SessionState.waitingForAnswer,
        labelOf: (value) => value.label,
        onSelect: _submitAnswer,
        palette: palette,
      );
    }

    if (config.mode == TrainingMode.chordQuality) {
      return _ChoiceGrid<ChordQuality>(
        values: ChordQuality.values,
        selected: _userAnswer is ChordQuality ? _userAnswer : null,
        enabled: session.sessionState == SessionState.waitingForAnswer,
        labelOf: (value) => value.label,
        onSelect: _submitAnswer,
        palette: palette,
      );
    }

    if (config.inputMode == InputMode.piano &&
        config.mode != TrainingMode.relativeInterval) {
      return PianoKeyboard(
        lowestMidi: config.lowestMidi,
        highestMidi: config.highestMidi,
        selectedMidi: _userAnswer is int ? _userAnswer : null,
        enabled: enabled,
        appearance: _skin == _PracticeSkin.studio
            ? const PianoKeyboardAppearance.studio()
            : const PianoKeyboardAppearance.sheet(),
        keyWidth: landscape ? 40 : PianoKeyboard.whiteKeyWidth,
        blackKeyVisualWidth: landscape ? 24 : PianoKeyboard.blackKeyWidth,
        onKeyTap: (midi) {
          if (_pianoMode) {
            ref
                .read(soundFontEngineProvider)
                .playNote(midi, const Duration(milliseconds: 800));
            setState(() => _userAnswer = midi);
          } else {
            _submitAnswer(midi);
          }
        },
        height: answerHeight,
      );
    }

    final input = config.mode == TrainingMode.relativeInterval
        ? IntervalButtons(
            selected: _userAnswer is IntervalType ? _userAnswer : null,
            enabled: enabled,
            onSelect: _submitAnswer,
          )
        : NoteButtons(
            lowestMidi: config.lowestMidi,
            highestMidi: config.highestMidi,
            selectedMidi: _userAnswer is int ? _userAnswer : null,
            enabled: enabled,
            onSelect: _submitAnswer,
          );

    return SingleChildScrollView(child: input);
  }

  Widget _buildFeedbackSection(
    TrainingSessionState session, {
    bool compact = false,
  }) {
    if (session.sessionState != SessionState.answered) {
      return const SizedBox.shrink();
    }

    final record = session.records.last;
    return FeedbackOverlay(
      isCorrect: record.isCorrect,
      question: record.question,
      mode: session.config.mode,
      compact: compact,
    );
  }

  Widget _buildLandscapeFeedbackSection(
    TrainingSessionState session,
    _TrainingPalette palette,
  ) {
    if (session.sessionState != SessionState.answered) {
      return const SizedBox.shrink();
    }

    final record = session.records.last;
    final color = record.isCorrect ? Colors.greenAccent : Colors.redAccent;
    final correctAnswer = _correctAnswerText(
      record.question,
      session.config.mode,
    );

    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(maxHeight: 48),
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
      decoration: BoxDecoration(
        color: color.withAlpha(24),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color, width: 1.2),
      ),
      child: Row(
        children: [
          Icon(
            record.isCorrect
                ? Icons.check_circle_rounded
                : Icons.cancel_rounded,
            color: color,
            size: 18,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  record.isCorrect ? '回答正确' : '回答错误',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  '正确答案：$correctAnswer',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: palette.textSecondary, fontSize: 10),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _correctAnswerText(Question question, TrainingMode mode) {
    return switch (mode) {
      TrainingMode.absolutePitch || TrainingMode.relativeTargetNote =>
        MidiUtils.midiToNoteName(question.targetNote.midiNumber),
      TrainingMode.relativeInterval => question.interval?.name ?? '',
      TrainingMode.chordDegree => question.chordDegree?.label ?? '',
      TrainingMode.chordQuality => question.chordQuality?.label ?? '',
    };
  }

  Widget _buildActionButton(
    TrainingSessionState session,
    _TrainingPalette palette, {
    bool compact = false,
  }) {
    if (session.sessionState == SessionState.answered) {
      return FilledButton(
        onPressed: _nextQuestion,
        style: FilledButton.styleFrom(
          backgroundColor: palette.accent,
          foregroundColor: palette.accentText,
          minimumSize: Size(double.infinity, compact ? 40 : 50),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(
              _skin == _PracticeSkin.studio ? 18 : 8,
            ),
          ),
        ),
        child: Text(session.isLastQuestion ? '查看结果' : '下一题'),
      );
    }

    if (session.sessionState == SessionState.finished) {
      return FilledButton(
        onPressed: () {
          final result = ref
              .read(trainingSessionProvider.notifier)
              .buildResult();
          PageOrientation.portrait();
          context.pushReplacement(AppRouter.result, extra: result);
        },
        child: const Text('查看结果'),
      );
    }

    return const SizedBox.shrink();
  }
}

class _ChoiceGrid<T> extends StatelessWidget {
  final List<T> values;
  final T? selected;
  final bool enabled;
  final String Function(T value) labelOf;
  final ValueChanged<T> onSelect;
  final _TrainingPalette palette;

  const _ChoiceGrid({
    required this.values,
    required this.selected,
    required this.enabled,
    required this.labelOf,
    required this.onSelect,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final itemWidth = ((constraints.maxWidth - 16) / 3).clamp(64.0, 150.0);
        return Center(
          child: SingleChildScrollView(
            child: Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final value in values)
                  SizedBox(
                    width: itemWidth,
                    child: _AnswerChip(
                      label: labelOf(value),
                      selected: selected == value,
                      enabled: enabled,
                      palette: palette,
                      onTap: () => onSelect(value),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _AnswerChip extends StatelessWidget {
  final String label;
  final bool selected;
  final bool enabled;
  final _TrainingPalette palette;
  final VoidCallback onTap;

  const _AnswerChip({
    required this.label,
    required this.selected,
    required this.enabled,
    required this.palette,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: enabled ? onTap : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        height: 44,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? palette.accent : palette.panel,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? palette.accent : palette.line,
            width: 1.2,
          ),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: selected ? palette.accentText : palette.textPrimary,
            fontSize: 16,
            fontWeight: FontWeight.w900,
          ),
        ),
      ),
    );
  }
}

class _TrainingPalette {
  final Color background;
  final List<Color> backgroundGradient;
  final Color panel;
  final Color keyboardBed;
  final Color line;
  final Color accent;
  final Color accentText;
  final Color textPrimary;
  final Color textSecondary;
  final Color shadow;

  const _TrainingPalette({
    required this.background,
    required this.backgroundGradient,
    required this.panel,
    required this.keyboardBed,
    required this.line,
    required this.accent,
    required this.accentText,
    required this.textPrimary,
    required this.textSecondary,
    required this.shadow,
  });

  factory _TrainingPalette.fromSkin(_PracticeSkin skin) {
    switch (skin) {
      case _PracticeSkin.studio:
        return const _TrainingPalette(
          background: StageTheme.background,
          backgroundGradient: [
            StageTheme.backgroundTop,
            StageTheme.background,
            Color(0xFF050506),
          ],
          panel: StageTheme.panel,
          keyboardBed: StageTheme.panelDeep,
          line: StageTheme.line,
          accent: StageTheme.accent,
          accentText: StageTheme.accentText,
          textPrimary: StageTheme.textPrimary,
          textSecondary: StageTheme.textSecondary,
          shadow: Color(0x77000000),
        );
      case _PracticeSkin.sheet:
        return const _TrainingPalette(
          background: Color(0xFFEEE8DA),
          backgroundGradient: [
            Color(0xFFF8F2E5),
            Color(0xFFEDE7DA),
            Color(0xFFE1D8C8),
          ],
          panel: Color(0xFFFFFBF1),
          keyboardBed: Color(0xFFE6DDCA),
          line: Color(0xFFD5CAB6),
          accent: Color(0xFF2EC4B6),
          accentText: Color(0xFFFFFFFF),
          textPrimary: Color(0xFF202523),
          textSecondary: Color(0xFF69716D),
          shadow: Color(0x2237291C),
        );
    }
  }
}

class _LandscapeReadyCard extends StatelessWidget {
  final TrainingConfig config;
  final _TrainingPalette palette;

  const _LandscapeReadyCard({required this.config, required this.palette});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: palette.keyboardBed,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: palette.line),
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              config.mode.isChord
                  ? Icons.library_music_rounded
                  : Icons.piano_rounded,
              color: palette.accent,
              size: 48,
            ),
            const SizedBox(height: 12),
            Text(
              config.mode.label,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: palette.textPrimary,
                fontSize: 24,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '点击左侧开始训练',
              style: TextStyle(color: palette.textSecondary, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }
}

class _SkinPill extends StatelessWidget {
  final String label;
  final bool selected;
  final _TrainingPalette palette;
  final VoidCallback onTap;

  const _SkinPill({
    required this.label,
    required this.selected,
    required this.palette,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? palette.accent : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? palette.accentText : palette.textSecondary,
            fontSize: 12,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}

class _ListeningMark extends StatelessWidget {
  final _TrainingPalette palette;

  const _ListeningMark({super.key, required this.palette});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 64,
      height: 64,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CircularProgressIndicator(color: palette.accent, strokeWidth: 3),
          Icon(Icons.graphic_eq_rounded, color: palette.accent, size: 28),
        ],
      ),
    );
  }
}

class _ReplayControl extends StatelessWidget {
  final bool enabled;
  final _TrainingPalette palette;
  final VoidCallback onTap;
  final bool compact;

  const _ReplayControl({
    super.key,
    required this.enabled,
    required this.palette,
    required this.onTap,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: '重播',
      onPressed: enabled ? onTap : null,
      icon: const Icon(Icons.replay_rounded),
      iconSize: compact ? 24 : 30,
      color: enabled ? palette.accentText : palette.textSecondary,
      style: IconButton.styleFrom(
        fixedSize: Size.square(compact ? 44 : 58),
        backgroundColor: enabled ? palette.accent : palette.line,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(compact ? 14 : 18),
        ),
      ),
    );
  }
}

class _TimerWidget extends StatelessWidget {
  final int seconds;
  final Color color;

  const _TimerWidget({required this.seconds, required this.color});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.timer_rounded, color: color, size: 18),
          const SizedBox(width: 4),
          Text('${seconds}s', style: TextStyle(color: color, fontSize: 15)),
        ],
      ),
    );
  }
}

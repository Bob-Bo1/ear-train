import 'ear_studio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/audio/midi_utils.dart';
import '../../core/router/app_router.dart';
import '../../data/providers/training_config_provider.dart';
import '../../data/providers/training_session_provider.dart';
import '../../domain/enums/chord_degree_range.dart';
import '../../domain/enums/input_mode.dart';

import '../../domain/enums/training_mode.dart';
import '../../domain/models/training_config.dart';
import '../theme/stage_theme.dart';
import '../widgets/pitch_range_selector.dart';

class EarTrainingConfigScreen extends ConsumerStatefulWidget {
  const EarTrainingConfigScreen({super.key});

  @override
  ConsumerState<EarTrainingConfigScreen> createState() =>
      _EarTrainingConfigScreenState();
}

class _EarTrainingConfigScreenState
    extends ConsumerState<EarTrainingConfigScreen> {
  bool _showChordConfig = false;

  @override
  void initState() {
    super.initState();
    Future.microtask(() async {
      await ref.read(trainingConfigProvider.notifier).loadConfig();
      if (!mounted) return;
      final mode = ref.read(trainingConfigProvider).mode;
      if (mounted) setState(() => _showChordConfig = mode.isChord);
    });
  }

  @override
  Widget build(BuildContext context) {
    final config = ref.watch(trainingConfigProvider);

    return StageScaffold(
      appBar: StageAppBar(
        title: '听音训练',
        leading: IconButton(
          tooltip: '返回首页',
          icon: const Icon(Icons.home_outlined),
          onPressed: () => context.go(AppRouter.home),
        ),
      ),
      child: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
              children: [
                const _Header(),
                TextButton.icon(
                  icon: const Icon(Icons.tune),
                  label: const Text('自定义音组、和弦与错题练习'),
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(builder: (_) => const EarStudio()),
                  ),
                ),
                const SizedBox(height: 18),
                _SectionCard(
                  title: '选择练习对象',
                  subtitle: '先选单音或和弦，减少模式混杂',
                  child: _SegmentedChoice(
                    options: const ['单音练习', '和弦练习'],
                    selectedIndex: _showChordConfig ? 1 : 0,
                    onChanged: (index) => _switchPracticeGroup(index == 1),
                  ),
                ),
                const SizedBox(height: 12),
                if (_showChordConfig)
                  _buildChordConfig(config)
                else
                  _buildSingleNoteConfig(config),
              ],
            ),
          ),
          SafeArea(
            top: false,
            minimum: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            child: FilledButton(
              onPressed: () {
                ref.read(trainingConfigProvider.notifier).updateConfig(config);
                ref.read(trainingSessionProvider.notifier).reset();
                context.push(AppRouter.training);
              },
              style: StageTheme.primaryButtonStyle(),
              child: const Text('开始练习'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSingleNoteConfig(TrainingConfig config) {
    return Column(
      children: [
        _SectionCard(
          title: '单音练习',
          subtitle: '沿用当前：听音 / 音程',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _SegmentedChoice(
                options: const ['听音', '音程'],
                selectedIndex: config.mode == TrainingMode.relativeInterval
                    ? 1
                    : 0,
                onChanged: (index) {
                  ref
                      .read(trainingConfigProvider.notifier)
                      .setMode(
                        index == 0
                            ? TrainingMode.relativeTargetNote
                            : TrainingMode.relativeInterval,
                      );
                },
              ),
              const SizedBox(height: 8),
              const Text(
                '听音：先听参考，再听目标。音程：判断两个音之间的距离。',
                style: TextStyle(color: StageTheme.textMuted, fontSize: 12),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        _SwitchCard(
          icon: Icons.key_rounded,
          title: '只练调内音',
          subtitle: '默认 C 大调；关闭后允许十二音出题',
          value: config.inKeyOnly,
          onChanged: (value) =>
              ref.read(trainingConfigProvider.notifier).setInKeyOnly(value),
        ),
        const SizedBox(height: 10),
        const _InfoPill(label: '钢琴采样'),
        const SizedBox(height: 10),
        _ConfigCard(
          icon: Icons.touch_app_rounded,
          title: '输入方式',
          value: config.inputMode.label,
          onTap: () => _pickInputMode(context, config),
        ),
        const SizedBox(height: 10),
        _ConfigCard(
          icon: Icons.straighten_rounded,
          title: '音域范围',
          value: MidiUtils.formatPitchRange(
            config.lowestMidi,
            config.highestMidi,
          ),
          onTap: () => _showPitchRangeDialog(context, config),
        ),
        const SizedBox(height: 10),
        _commonCountAndTime(config),
      ],
    );
  }

  Widget _buildChordConfig(TrainingConfig config) {
    return Column(
      children: [
        _SectionCard(
          title: '和弦练习',
          subtitle: '新增训练能力：级数 / 属性',
          child: _SegmentedChoice(
            options: const ['和弦级数', '和弦属性'],
            selectedIndex: config.mode == TrainingMode.chordQuality ? 1 : 0,
            onChanged: (index) {
              ref
                  .read(trainingConfigProvider.notifier)
                  .setMode(
                    index == 0
                        ? TrainingMode.chordDegree
                        : TrainingMode.chordQuality,
                  );
            },
          ),
        ),
        const SizedBox(height: 10),
        if (config.mode == TrainingMode.chordDegree) ...[
          _SectionCard(
            title: '级数练习配置',
            subtitle: 'C 大调，默认只练调内和弦',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _InfoPill(label: 'C 大调'),
                const SizedBox(height: 10),
                _SegmentedChoice(
                  options: const ['I IV V vi', '完整七级'],
                  selectedIndex:
                      config.chordDegreeRange == ChordDegreeRange.basic ? 0 : 1,
                  onChanged: (index) {
                    ref
                        .read(trainingConfigProvider.notifier)
                        .setChordDegreeRange(
                          index == 0
                              ? ChordDegreeRange.basic
                              : ChordDegreeRange.full,
                        );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
        ] else ...[
          _SectionCard(
            title: '属性练习基础版',
            subtitle: '根音位置，柱式和弦',
            child: const Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _InfoPill(label: '大三'),
                _InfoPill(label: '小三'),
                _InfoPill(label: '减三'),
              ],
            ),
          ),
          const SizedBox(height: 10),
        ],
        const _InfoPill(label: '钢琴采样'),
        const SizedBox(height: 10),
        _commonCountAndTime(config),
      ],
    );
  }

  Widget _commonCountAndTime(TrainingConfig config) {
    return Column(
      children: [
        _ConfigCard(
          icon: Icons.format_list_numbered_rounded,
          title: '题目数量',
          value: '${config.questionCount} 题',
          onTap: () => _pickQuestionCount(context, config),
        ),
        const SizedBox(height: 10),
        _ConfigCard(
          icon: Icons.timer_rounded,
          title: '时间限制',
          value: config.timeLimitSeconds == null
              ? '无限制'
              : '${config.timeLimitSeconds} 秒',
          onTap: () => _pickTimeLimit(context, config),
        ),
      ],
    );
  }

  void _switchPracticeGroup(bool chord) {
    setState(() => _showChordConfig = chord);
    ref
        .read(trainingConfigProvider.notifier)
        .setMode(
          chord ? TrainingMode.chordDegree : TrainingMode.relativeTargetNote,
        );
  }

  void _pickInputMode(BuildContext context, TrainingConfig config) {
    _showOptionSheet<InputMode>(
      context: context,
      title: '选择输入方式',
      values: InputMode.values,
      selected: config.inputMode,
      labelOf: (value) => value.label,
      onSelected: (value) =>
          ref.read(trainingConfigProvider.notifier).setInputMode(value),
    );
  }

  void _showPitchRangeDialog(BuildContext context, TrainingConfig config) {
    int lowest = config.lowestMidi;
    int highest = config.highestMidi;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: StageTheme.panel,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return SafeArea(
              top: false,
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  20,
                  20,
                  20,
                  MediaQuery.of(ctx).viewInsets.bottom + 20,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      '音域范围',
                      style: TextStyle(
                        color: StageTheme.textPrimary,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 16),
                    PitchRangeSelector(
                      lowestMidi: lowest,
                      highestMidi: highest,
                      onChanged: (l, h) {
                        setSheetState(() {
                          lowest = l;
                          highest = h;
                        });
                      },
                    ),
                    const SizedBox(height: 18),
                    FilledButton(
                      onPressed: () {
                        ref
                            .read(trainingConfigProvider.notifier)
                            .setPitchRange(lowest, highest);
                        Navigator.pop(ctx);
                      },
                      style: StageTheme.primaryButtonStyle(height: 50),
                      child: const Text('确认'),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _pickQuestionCount(BuildContext context, TrainingConfig config) {
    _showOptionSheet<int>(
      context: context,
      title: '题目数量',
      values: const [10, 20, 30, 50],
      selected: config.questionCount,
      labelOf: (value) => '$value 题',
      onSelected: (value) =>
          ref.read(trainingConfigProvider.notifier).setQuestionCount(value),
    );
  }

  void _pickTimeLimit(BuildContext context, TrainingConfig config) {
    _showOptionSheet<int?>(
      context: context,
      title: '时间限制',
      values: const [null, 10, 15, 30, 60],
      selected: config.timeLimitSeconds,
      labelOf: (value) => value == null ? '无限制' : '$value 秒',
      onSelected: (value) =>
          ref.read(trainingConfigProvider.notifier).setTimeLimit(value),
    );
  }

  void _showOptionSheet<T>({
    required BuildContext context,
    required String title,
    required List<T> values,
    required T selected,
    required String Function(T value) labelOf,
    required ValueChanged<T> onSelected,
  }) {
    showModalBottomSheet(
      context: context,
      backgroundColor: StageTheme.panel,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) {
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
                  child: Text(
                    title,
                    style: const TextStyle(
                      color: StageTheme.textPrimary,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                ...values.map((value) {
                  final isSelected = value == selected;
                  return ListTile(
                    dense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    leading: Icon(
                      isSelected
                          ? Icons.radio_button_checked_rounded
                          : Icons.radio_button_off_rounded,
                      color: isSelected
                          ? StageTheme.accent
                          : StageTheme.textMuted,
                    ),
                    title: Text(
                      labelOf(value),
                      style: const TextStyle(color: StageTheme.textPrimary),
                    ),
                    onTap: () {
                      onSelected(value);
                      Navigator.pop(ctx);
                    },
                  );
                }),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(height: 18),
        Text(
          '选择本轮练习',
          style: TextStyle(
            color: StageTheme.textPrimary,
            fontSize: 27,
            height: 1.1,
            fontWeight: FontWeight.w900,
          ),
        ),
        SizedBox(height: 4),
        Text(
          '单音沿用现有配置，和弦练习从基础能力开始',
          style: TextStyle(color: StageTheme.textSecondary, fontSize: 14),
        ),
      ],
    );
  }
}

class _SectionCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final Widget child;

  const _SectionCard({
    required this.title,
    required this.subtitle,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: StageTheme.panelDecoration(radius: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: StageTheme.textPrimary,
              fontSize: 18,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: const TextStyle(
              color: StageTheme.textSecondary,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

class _SegmentedChoice extends StatelessWidget {
  final List<String> options;
  final int selectedIndex;
  final ValueChanged<int> onChanged;

  const _SegmentedChoice({
    required this.options,
    required this.selectedIndex,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: StageTheme.panelDeep,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: StageTheme.line),
      ),
      child: Row(
        children: [
          for (var i = 0; i < options.length; i++)
            Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => onChanged(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: selectedIndex == i
                        ? StageTheme.accent
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    options[i],
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: selectedIndex == i
                          ? StageTheme.accentText
                          : StageTheme.textSecondary,
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _SwitchCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _SwitchCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: StageTheme.panelDecoration(radius: 16),
      child: Row(
        children: [
          _IconBox(icon: icon),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: StageTheme.textPrimary,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: StageTheme.textMuted,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          Switch(
            value: value,
            activeThumbColor: StageTheme.accent,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}

class _ConfigCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String value;
  final VoidCallback onTap;

  const _ConfigCard({
    required this.icon,
    required this.title,
    required this.value,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Ink(
          padding: const EdgeInsets.all(12),
          decoration: StageTheme.panelDecoration(radius: 16),
          child: Row(
            children: [
              _IconBox(icon: icon),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    color: StageTheme.textPrimary,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 130),
                child: Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.right,
                  style: const TextStyle(
                    color: StageTheme.accent,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              const Icon(
                Icons.chevron_right_rounded,
                color: StageTheme.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _IconBox extends StatelessWidget {
  final IconData icon;

  const _IconBox({required this.icon});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(
        color: StageTheme.accentSoft,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(icon, color: StageTheme.accent, size: 22),
    );
  }
}

class _InfoPill extends StatelessWidget {
  final String label;

  const _InfoPill({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      decoration: BoxDecoration(
        color: StageTheme.accentSoft,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: StageTheme.accent.withAlpha(120)),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: StageTheme.accent,
          fontSize: 13,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }
}

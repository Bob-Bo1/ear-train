import 'coach_actions.dart';
import 'ear_studio.dart';
import 'groove.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/app_router.dart';
import '../theme/stage_theme.dart';
import 'song_lab.dart';
import 'practice_sheet.dart';

class ModuleHomeScreen extends StatelessWidget {
  const ModuleHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return StageScaffold(
      appBar: StageAppBar(
        title: '主页',
        actions: [
          IconButton(
            tooltip: '关于',
            icon: const Icon(Icons.info_outline_rounded),
            onPressed: () => _showAbout(context),
          ),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 18),
      child: ListView(
        children: [
          const _HeroHeader(),
          const CoachActions(),
          const SizedBox(height: 14),
          _ModuleCard(
            icon: Icons.play_circle_fill_rounded,
            title: '每日练耳',
            subtitle: '自选项目和范围 · 计时或按题数',
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const EarStudio(daily: true),
              ),
            ),
          ),
          const SizedBox(height: 14),
          _ModuleCard(
            icon: Icons.tune,
            title: '练耳工作室',
            subtitle: '自选练测 · 单项练习 · 错题与报告',
            onTap: () => Navigator.of(
              context,
            ).push(MaterialPageRoute<void>(builder: (_) => const EarStudio())),
          ),
          const SizedBox(height: 18),
          _ModuleCard(
            icon: Icons.album_rounded,
            title: '节奏与律动',
            subtitle: '钢琴节拍 / 鼓组分轨 / 扫弦跟练',
            onTap: () => Navigator.of(
              context,
            ).push(MaterialPageRoute<void>(builder: (_) => const Groove())),
          ),
          const SizedBox(height: 14),
          _ModuleCard(
            icon: Icons.graphic_eq_rounded,
            title: '听歌伴奏',
            subtitle: '哼旋律 · 扒和弦 · 换调跟弹',
            onTap: () => Navigator.of(
              context,
            ).push(MaterialPageRoute<void>(builder: (_) => const SongLab())),
          ),
          const SizedBox(height: 14),
          _ModuleCard(
            icon: Icons.library_music_rounded,
            title: '练习谱',
            subtitle: '看按法 · 慢速跟弹 · 自填四小节',
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const PracticeSheet()),
            ),
          ),
          const SizedBox(height: 14),
          _ModuleCard(
            icon: Icons.hearing_rounded,
            title: '听音训练',
            subtitle: '单音练习 / 和弦练习',
            onTap: () => context.push(AppRouter.earTraining),
          ),
          const SizedBox(height: 14),
          _ModuleCard(
            icon: Icons.grid_on_rounded,
            title: '指板音阶',
            subtitle: '12 品位音名与调性',
            onTap: () => context.push(AppRouter.fretboard),
          ),
          const SizedBox(height: 32),
          const _SuggestionCard(),
        ],
      ),
    );
  }

  void _showAbout(BuildContext context) {
    showAboutDialog(
      context: context,
      applicationName: '吉他学习助手',
      applicationVersion: '2.0.0',
      children: const [Text('用于听音训练和吉他指板音阶练习。')],
    );
  }
}

class _HeroHeader extends StatelessWidget {
  const _HeroHeader();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 18),
        const Text(
          '吉他学习助手',
          style: TextStyle(
            color: StageTheme.textPrimary,
            fontSize: 27,
            height: 1.1,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          '先听，再唱，最后拿起琴。',
          style: TextStyle(
            color: StageTheme.textSecondary,
            fontSize: 14,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

class _ModuleCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _ModuleCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Ink(
          padding: const EdgeInsets.all(16),
          decoration: StageTheme.panelDecoration(radius: 18),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: StageTheme.accentSoft,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: StageTheme.accent, size: 26),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: StageTheme.textPrimary,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: StageTheme.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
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

class _SuggestionCard extends StatelessWidget {
  const _SuggestionCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: StageTheme.panelDecoration(
        radius: 16,
        color: StageTheme.panelDeep,
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '今日建议',
            style: TextStyle(
              color: StageTheme.textPrimary,
              fontSize: 17,
              fontWeight: FontWeight.w800,
            ),
          ),
          SizedBox(height: 6),
          Text(
            '从每日练耳开始，结束后在练耳工作室复习错题。',
            style: TextStyle(color: StageTheme.textSecondary, fontSize: 13),
          ),
        ],
      ),
    );
  }
}

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../domain/models/free_set.dart';
import '../../domain/models/daily_ear.dart';
import '../theme/stage_theme.dart';
import 'coach_store.dart';
import 'free_set_screen.dart';

class CoachActions extends StatefulWidget {
  const CoachActions({super.key});
  @override
  State<CoachActions> createState() => _CoachState();
}

class _CoachState extends State<CoachActions> {
  List<Data> jobs = [];
  Timer? timer;
  SharedPreferences? prefs;
  String status = '';
  bool loading = false;
  @override
  void initState() {
    super.initState();
    if (localCoach) {
      refresh();
      timer = Timer.periodic(const Duration(seconds: 8), (_) {
        if (ModalRoute.of(context)?.isCurrent == true) {
          refresh();
        }
      });
    }
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  Future<void> refresh() async {
    if (loading) return;
    loading = true;
    try {
      final p = prefs ??= await SharedPreferences.getInstance();
      final left = await flushReports(p);
      final list = await loadJobs();
      if (mounted) {
        setState(() {
          jobs = list;
          status = left == 0 ? '' : '$left 份报告等待写入本机，将自动重试';
        });
      }
    } catch (_) {
      if (mounted) setState(() => status = '本机预设暂不可用，请重新打开电脑版');
    } finally {
      loading = false;
    }
  }

  Future<void> launch(Data j) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => FreeSetScreen(Plan(), prefs!, assignment: j),
      ),
    );
    if (mounted) {
      refresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (jobs.isEmpty && status.isEmpty) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.only(top: 14),
      padding: const EdgeInsets.all(15),
      decoration: StageTheme.panelDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (jobs.isNotEmpty) ...[
            Text(
              jobs.first['title'],
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
            ),
            const SizedBox(height: 6),
            const Text(
              '已配好 · 交卷自动记到本机，仅保存答题数据',
              style: TextStyle(fontSize: 13, color: StageTheme.textSecondary),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [for (final j in jobs) entry(j)],
            ),
          ],
          if (status.isNotEmpty) Text(status),
        ],
      ),
    );
  }

  Widget entry(Data job) {
    final raw = prefs?.getString(draftKey(job));
    final running = raw != null;
    final repeat = job['completed'] == true;
    final count = (job['cfg']['tasks'] as Map).values.fold<int>(
      0,
      (a, b) => a + (b as int),
    );
    final exam = job['cfg']['exam'] == true;
    final label = job['label'] ?? (exam ? '测试' : '练习');
    final text = Text(
      '${running
          ? "继续"
          : repeat
          ? "再做"
          : "开始"}$label · $count 题',
    );
    return exam
        ? OutlinedButton(onPressed: () => launch(job), child: text)
        : FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: StageTheme.accent,
              foregroundColor: StageTheme.accentText,
            ),
            onPressed: () => launch(job),
            child: text,
          );
  }
}

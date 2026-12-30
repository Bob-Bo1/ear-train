import 'dart:math';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/audio/soundfont_engine.dart';

import '../../domain/models/ear_phrase.dart';
import '../theme/stage_theme.dart';

class SongLab extends StatefulWidget {
  const SongLab({super.key, this.createEngine});
  final SoundFontEngine Function()? createEngine;
  @override
  State<SongLab> createState() => _LabState();
}

class _LabState extends State<SongLab> {
  final rng = Random();
  late final engine = (widget.createEngine?.call() ?? SoundFontEngine());
  final store = SharedPreferences.getInstance();
  late EarPhrase phrase = EarPhrase.next(true, rng);
  final answers = <int>[];
  int scale = 0;
  bool revealed = false, busy = false, heard = false;
  double bpm = 80;
  String stats = '';
  String get prefix => 'songLab.${phrase.melody}';
  @override
  void initState() {
    super.initState();
    refresh();
  }

  Future<void> refresh() async {
    final prefs = await store;
    if (!mounted) return;
    final counts = prefs.getStringList(prefix) ?? ['0', '0'];
    setState(() => stats = '累计整组答对  ${counts[0]} / ${counts[1]}');
  }

  @override
  void dispose() {
    engine.dispose();
    super.dispose();
  }

  void reset(bool melody) {
    if (engine.isLoaded) engine.allNotesOff();
    setState(() {
      phrase = EarPhrase.next(melody, rng);
      answers.clear();
      revealed = false;
      heard = false;
      stats = '';
    });
    refresh();
  }

  Future<void> play({
    bool bass = false,
    bool tonic = false,
    bool mine = false,
    bool loop = false,
  }) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      if (!engine.isLoaded) await engine.load('');
      if (!mounted) return;
      final notes = tonic
          ? [1]
          : mine
          ? answers
          : phrase.degrees;
      final beat = (60000 / bpm).round();
      final group = [for (final d in notes) phrase.sound(d, scale, bass: bass)];
      await engine.playChordSequence(
        loop ? [...group, ...group, ...group] : group,
        Duration(milliseconds: beat * (loop ? 4 : 1) - 60),
        const Duration(milliseconds: 60),
      );
      if (!tonic && !mine && !bass) heard = true;
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('播放失败，请重试')));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> check() async {
    final ok = answers.join() == phrase.degrees.join();
    final id = prefix;
    setState(() => revealed = true);
    try {
      final prefs = await store;
      final counts = prefs.getStringList(id) ?? ['0', '0'];
      await prefs.setStringList(id, [
        '${int.parse(counts.first) + (ok ? 1 : 0)}',
        '${int.parse(counts.last) + 1}',
      ]);
      await refresh();
    } catch (_) {
      if (mounted) setState(() => stats = '本次记录未保存');
    }
  }

  @override
  Widget build(BuildContext context) {
    final m = phrase.melody;
    String name(int d) => phrase.label(d, scale);
    return StageScaffold(
      appBar: const StageAppBar(title: '听歌伴奏'),
      child: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: true, label: Text('四音旋律')),
              ButtonSegment(value: false, label: Text('四个和弦')),
            ],
            selected: {m},
            onSelectionChanged: busy ? null : (v) => reset(v.first),
          ),
          const SizedBox(height: 18),
          Text(
            m ? '先哼出来，再用吉他找音' : '先听低音走向，再试着配和弦',
            style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
          ),
          Text(m ? '大调 1–5 级 · 每拍一个音' : '大调 1–6 级 · 每拍一个原位三和弦'),
          Row(
            children: [
              for (int k = 0; k < 2; k++)
                ChoiceChip(
                  label: Text(k == 0 ? 'C 调' : 'G 调'),
                  selected: scale == k,
                  onSelected: busy
                      ? null
                      : (_) {
                          if (engine.isLoaded) engine.allNotesOff();
                          setState(() {
                            scale = k;
                            heard = false;
                          });
                        },
                ),
              const Spacer(),
              Text('${bpm.round()} BPM'),
            ],
          ),
          Slider(
            value: bpm,
            min: 50,
            max: 110,
            divisions: 12,
            onChanged: (v) => setState(() => bpm = v),
          ),
          Wrap(
            spacing: 6,
            children: [
              OutlinedButton(
                onPressed: busy ? null : () => play(tonic: true),
                child: Text(m ? '听主音' : '听主和弦'),
              ),
              FilledButton(
                onPressed: busy ? null : () => play(),
                child: Text(heard ? '重听' : '播放题目'),
              ),
              if (!m)
                TextButton(
                  onPressed: busy ? null : () => play(bass: true),
                  child: const Text('只听低音'),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              for (int i = 0; i < 4; i++)
                Expanded(
                  child: Container(
                    margin: const EdgeInsets.all(2),
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    decoration: BoxDecoration(
                      color: StageTheme.panelSoft,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      i < answers.length ? name(answers[i]) : '—',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: !revealed
                            ? StageTheme.accent
                            : answers[i] == phrase.degrees[i]
                            ? StageTheme.correct
                            : StageTheme.wrong,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (!revealed) ...[
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (int d = 1; d <= (m ? 5 : 6); d++)
                  OutlinedButton(
                    onPressed: !heard || answers.length == 4
                        ? null
                        : () => setState(() => answers.add(d)),
                    child: Text(name(d)),
                  ),
              ],
            ),
            Wrap(
              children: [
                TextButton(
                  onPressed: answers.isEmpty
                      ? null
                      : () => setState(() => answers.removeLast()),
                  child: const Text('撤回'),
                ),
                FilledButton(
                  onPressed: answers.length == 4 && heard && !busy
                      ? check
                      : null,
                  child: const Text('核对答案'),
                ),
              ],
            ),
          ] else ...[
            Text(
              '答案   ${phrase.degrees.map(name).join("   ")}',
              style: const TextStyle(fontSize: 18),
            ),
            Text(m ? '用吉他弹一遍，切换调性再试。' : '跟弹时每个和弦占四拍，重复三轮。试着一边弹一边哼。'),
            Wrap(
              children: [
                TextButton(
                  onPressed: busy ? null : () => play(mine: true),
                  child: const Text('听我的答案'),
                ),
                if (!m)
                  TextButton(
                    onPressed: busy ? null : () => play(loop: true),
                    child: const Text('跟弹三轮'),
                  ),
                TextButton(
                  onPressed: busy ? null : engine.allNotesOff,
                  child: const Text('停止'),
                ),
                FilledButton(
                  onPressed: busy ? null : () => reset(m),
                  child: const Text('下一题'),
                ),
              ],
            ),
          ],
          const SizedBox(height: 14),
          Text(stats),
        ],
      ),
    );
  }
}

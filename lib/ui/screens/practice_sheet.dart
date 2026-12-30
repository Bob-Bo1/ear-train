import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/audio/soundfont_engine.dart';

import '../theme/stage_theme.dart';

class PracticeSheet extends StatefulWidget {
  const PracticeSheet({super.key, this.createEngine});
  final SoundFontEngine Function()? createEngine;
  static const shapes = {
    'G': '320003',
    'Bm': 'x24432',
    'C': 'x32010',
    'D': 'xx0232',
    'Am': 'x02210',
    'Em': '022000',
    'F': '133211',
    'A': 'x02220',
    'E': '022100',
    'Dm': 'xx0231',
    'G7': '320001',
    'D7': 'xx0212',
    'Cadd9': 'x32033',
    'Am7': 'x02010',
    'Em7': '022030',
    'Fmaj7': 'xx3210',
    'B7': 'x21202',
  };
  static List<int> pitches(String chord) {
    final shape = shapes[chord]!;
    const open = [40, 45, 50, 55, 59, 64];
    return [
      for (var i = 0; i < 6; i++)
        if (shape[i] != 'x') open[i] + int.parse(shape[i]),
    ];
  }

  @override
  State<PracticeSheet> createState() => _SheetState();
}

class _SheetState extends State<PracticeSheet> {
  late final audio = (widget.createEngine?.call() ?? SoundFontEngine());
  final presets = [
    ['G', 'Bm', 'C', 'D'],
    ['C', 'G', 'Am', 'F'],
    ['Am', 'Em', 'F', 'C'],
    ['G', 'D', 'Em', 'C'],
  ];
  final titles = ['Bm 换把', '流行四和弦', '小调起步', '我的四小节'];
  int index = 0, bar = 0;
  double bpm = 68;
  bool busy = false, ready = false;
  List<String> get chords => presets[index];
  @override
  void initState() {
    super.initState();
    restore();
  }

  Future<void> restore() async {
    try {
      final saved = (await SharedPreferences.getInstance()).getStringList(
        'practiceSheet.bars',
      );
      if (saved != null &&
          saved.length == 4 &&
          saved.every(PracticeSheet.shapes.containsKey)) {
        presets.last = saved;
      }
    } finally {
      if (mounted) setState(() => ready = true);
    }
  }

  void stop() {
    if (audio.isLoaded) audio.allNotesOff();
  }

  @override
  void dispose() {
    audio.dispose();
    super.dispose();
  }

  Future<void> play(bool single) async {
    setState(() => busy = true);
    try {
      if (!audio.isLoaded) await audio.load('');
      if (!mounted) return;
      final beat = (60000 / bpm).round();
      final groups = single
          ? [PracticeSheet.pitches(chords[bar])]
          : [
              for (final c in chords)
                for (int b = 0; b < 4; b++) PracticeSheet.pitches(c),
            ];
      await audio.playChordSequence(
        groups,
        Duration(milliseconds: beat - 60),
        const Duration(milliseconds: 60),
      );
    } catch (_) {
      if (mounted) message('播放失败，请重试');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void message(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  Future<void> edit() async {
    stop();
    final copy = [...chords];
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('保存到我的四小节'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('每小节选一个和弦，保存后替换上次自填的内容。'),
              for (int i = 0; i < 4; i++)
                DropdownButtonFormField<String>(
                  initialValue: copy[i],
                  decoration: InputDecoration(labelText: '第 ${i + 1} 小节'),
                  items: [
                    for (final c in PracticeSheet.shapes.keys)
                      DropdownMenuItem(value: c, child: Text(c)),
                  ],
                  onChanged: (c) {
                    if (c != null) copy[i] = c;
                  },
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('保存'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final saved = await (await SharedPreferences.getInstance()).setStringList(
      'practiceSheet.bars',
      copy,
    );
    if (!mounted) return;
    if (!saved) {
      message('保存失败');
      return;
    }
    setState(() {
      presets.last = copy;
      index = 3;
      bar = 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    final name = chords[bar];
    final shape = PracticeSheet.shapes[name]!;
    return StageScaffold(
      appBar: const StageAppBar(title: '练习谱'),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 30),
        children: [
          FilledButton.icon(
            onPressed: busy
                ? null
                : () async {
                    stop();
                    await Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            FingerTab(chords: [...chords], audio: audio),
                      ),
                    );
                    if (mounted) stop();
                  },
            icon: const Icon(Icons.queue_music),
            label: const Text('逐音六线谱'),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (int i = 0; i < 4; i++)
                ChoiceChip(
                  selected: i == index,
                  label: Text(titles[i]),
                  onSelected: busy || !ready
                      ? null
                      : (_) {
                          stop();
                          setState(() {
                            index = i;
                            bar = 0;
                          });
                        },
                ),
            ],
          ),
          const SizedBox(height: 18),
          const Text('4/4  ·  每拍向下扫一次，点小节看按法'),
          const SizedBox(height: 10),
          Row(
            children: [
              for (int i = 0; i < 4; i++)
                Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => bar = i),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      margin: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        color: bar == i
                            ? StageTheme.accentSoft
                            : StageTheme.panel,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: bar == i ? StageTheme.accent : StageTheme.line,
                        ),
                      ),
                      child: Column(
                        children: [
                          FittedBox(
                            child: Text(
                              chords[i],
                              style: const TextStyle(
                                fontSize: 23,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          const FittedBox(child: Text('↓ ↓ ↓ ↓')),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 18),
          Text(
            '第 ${bar + 1} 小节   ·   $name',
            style: const TextStyle(fontSize: 18, color: StageTheme.accent),
          ),
          Row(
            children: [
              for (int i = 0; i < 6; i++)
                Expanded(
                  child: Column(
                    children: [
                      Text('${6 - i}弦'),
                      Text(
                        shape[i],
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const Text('从粗弦到细弦   ·   x 不弹   ·   0 空弦   ·   数字为品位'),
          if (name == 'Bm') const Text('食指横按第 2 品的 5 至 1 弦，先检查每根弦是否响。'),
          Row(
            children: [
              Text('${bpm.round()} BPM'),
              Expanded(
                child: Slider(
                  value: bpm,
                  min: 48,
                  max: 108,
                  divisions: 30,
                  onChanged: busy ? null : (v) => setState(() => bpm = v),
                ),
              ),
            ],
          ),
          Wrap(
            spacing: 8,
            children: [
              FilledButton(
                onPressed: busy ? null : () => play(false),
                child: const Text('听四小节'),
              ),
              OutlinedButton(
                onPressed: busy ? null : () => play(true),
                child: const Text('听选中和弦'),
              ),
              TextButton(
                onPressed: busy ? null : stop,
                child: const Text('停止'),
              ),
              TextButton(
                onPressed: busy || !ready ? null : edit,
                child: const Text('自填四小节'),
              ),
            ],
          ),
          const Divider(),
          const Text('歌曲参考  ·  周杰伦《晴天》'),
          const Text('在浏览器中打开链接，挑一段自己想练的和弦。上方是基本功练习，与原曲无关。'),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              icon: const Icon(Icons.copy),
              label: const Text('复制 91 谱链接'),
              onPressed: () async {
                await Clipboard.setData(
                  const ClipboardData(
                    text:
                        'https://www.91pu.com.tw/sheet/song/3255da14-dd41-418b-b4a7-18ad3b77f953',
                  ),
                );
                if (mounted) message('已复制，请粘贴到浏览器');
              },
            ),
          ),
        ],
      ),
    );
  }
}

class FingerTab extends StatefulWidget {
  const FingerTab({super.key, required this.chords, required this.audio});
  final List<String> chords;
  final SoundFontEngine audio;
  // Suggested left-hand fingering, strings 6 through 1.
  static const left = {
    'G': '210003',
    'Bm': 'x13421',
    'C': 'x32010',
    'D': 'xx0132',
    'Am': 'x02310',
    'Em': '023000',
    'F': '134211',
    'A': 'x01230',
    'E': '023100',
    'Dm': 'xx0231',
    'G7': '320001',
    'D7': 'xx0213',
    'Cadd9': 'x32034',
    'Am7': 'x02010',
    'Em7': '023040',
    'Fmaj7': 'xx3210',
    'B7': 'x21304',
  };
  static int stringAt(String chord, int step) {
    final bass = 6 - PracticeSheet.shapes[chord]!.indexOf(RegExp('[0-9]'));
    return [bass, 3, 2, 3, 1, 3, 2, 3][step];
  }

  static int midi(String chord, int step) {
    final i = 6 - stringAt(chord, step);
    return [40, 45, 50, 55, 59, 64][i] +
        int.parse(PracticeSheet.shapes[chord]![i]);
  }

  @override
  State<FingerTab> createState() => _TabState();
}

class _TabState extends State<FingerTab> {
  int bar = 0, step = 0;
  double bpm = 60;
  bool busy = false;
  int string(int i) => FingerTab.stringAt(widget.chords[bar], i);
  String fret(int i) =>
      PracticeSheet.shapes[widget.chords[bar]]![6 - string(i)];
  static const beats = ['1', '&', '2', '&', '3', '&', '4', '&'];
  static const fingers = ['p', 'i', 'm', 'i', 'a', 'i', 'm', 'i'];
  Future<void> play(List<int> notes) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final audio = widget.audio;
      if (!audio.isLoaded) await audio.load('');
      if (!mounted) return;
      await audio.playSequence(
        notes,
        Duration(milliseconds: (30000 / bpm).round() - 25),
        const Duration(milliseconds: 25),
      );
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

  List<int> line(String chord) =>
      List.generate(8, (i) => FingerTab.midi(chord, i));
  Widget cell(String text, {bool line = false, bool mark = false}) => SizedBox(
    height: 28,
    child: Stack(
      alignment: Alignment.center,
      children: [
        if (line)
          const Divider(height: 1, thickness: 1, color: StageTheme.textMuted),
        if (text.isNotEmpty)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            decoration: BoxDecoration(
              color: mark ? StageTheme.accent : StageTheme.panel,
              borderRadius: BorderRadius.circular(5),
            ),
            child: Text(
              text,
              style: TextStyle(
                color: mark ? StageTheme.accentText : StageTheme.textPrimary,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
      ],
    ),
  );
  @override
  Widget build(BuildContext context) {
    final chord = widget.chords[bar];
    final finger = int.parse(FingerTab.left[chord]![6 - string(step)]);
    final left = ['空弦', '食指', '中指', '无名指', '小指'][finger];
    final right = ['拇指', '食指', '中指', '无名指']['pima'.indexOf(fingers[step])];
    final degree = [
      'C',
      'C#',
      'D',
      'D#',
      'E',
      'F',
      'F#',
      'G',
      'G#',
      'A',
      'A#',
      'B',
    ][FingerTab.midi(chord, step) % 12];
    return StageScaffold(
      appBar: const StageAppBar(title: '逐音六线谱'),
      child: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          const Text('分解和弦  /  4拍  ·  每拍两个音  ·  标准调弦'),
          Wrap(
            spacing: 5,
            children: [
              for (int i = 0; i < 4; i++)
                ChoiceChip(
                  label: Text('${i + 1}  ${widget.chords[i]}'),
                  showCheckmark: false,
                  selected: bar == i,
                  onSelected: busy
                      ? null
                      : (_) {
                          if (widget.audio.isLoaded) widget.audio.allNotesOff();
                          setState(() {
                            bar = i;
                            step = 0;
                          });
                        },
                ),
            ],
          ),
          const Text('最上面是最细的 1 弦。点任意一列，听音看按法。'),
          const SizedBox(height: 8),
          Container(
            color: StageTheme.panel,
            child: Row(
              children: [
                SizedBox(
                  width: 30,
                  child: Column(
                    children: [
                      cell('拍'),
                      for (int i = 1; i <= 6; i++) cell('$i'),
                      cell('右'),
                    ],
                  ),
                ),
                for (int i = 0; i < 8; i++)
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: busy
                          ? null
                          : () {
                              setState(() => step = i);
                              play([FingerTab.midi(chord, i)]);
                            },
                      child: ColoredBox(
                        color: i == step
                            ? StageTheme.accentSoft
                            : Colors.transparent,
                        child: Column(
                          children: [
                            cell(beats[i]),
                            for (int j = 1; j <= 6; j++)
                              cell(
                                j == string(i) ? fret(i) : '',
                                line: true,
                                mark: i == step,
                              ),
                            cell(fingers[i]),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            '$chord  ·  第 ${step + 1} 音  $degree  ·  ${string(step)} 弦 ${fret(step)} 品',
            style: const TextStyle(
              color: StageTheme.accent,
              fontSize: 19,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text('左手：$left${finger == 0 ? "，不要碰这根弦" : "按弦"}    右手：$right拨弦'),
          const Text('p 拇指   i 食指   m 中指   a 无名指'),
          if (chord == 'Bm' || chord == 'F')
            Text(chord == 'Bm' ? '食指横按 2 品的 5 至 1 弦。' : '食指横按 1 品全部六根弦。'),
          const Text('左手保持和弦手型，让前一个音自然延续。'),
          Row(
            children: [
              Text('${bpm.round()} BPM'),
              Expanded(
                child: Slider(
                  value: bpm,
                  min: 40,
                  max: 100,
                  divisions: 30,
                  onChanged: busy ? null : (v) => setState(() => bpm = v),
                ),
              ),
            ],
          ),
          Wrap(
            spacing: 6,
            children: [
              FilledButton(
                onPressed: busy ? null : () => play(line(chord)),
                child: const Text('听本小节'),
              ),
              OutlinedButton(
                onPressed: busy
                    ? null
                    : () => play([
                        ...line(chord),
                        ...line(chord),
                        ...line(chord),
                      ]),
                child: const Text('练三遍'),
              ),
              OutlinedButton(
                onPressed: busy
                    ? null
                    : () => play(widget.chords.expand(line).toList()),
                child: const Text('听完整四小节'),
              ),
              TextButton(
                onPressed: busy ? null : widget.audio.allNotesOff,
                child: const Text('停止'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

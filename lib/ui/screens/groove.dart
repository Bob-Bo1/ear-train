import 'dart:math';
import 'dart:typed_data';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import '../../core/audio/soundfont_engine.dart';
import '../theme/stage_theme.dart';

const grooves = [
  ['流行', '10001000', '00100010', '11111111', '↓·↓↑·↑↓↑'],
  ['民谣', '10000100', '00100010', '10101010', '↓·↓↑↓·↓↑'],
  ['摇滚', '11001001', '00100010', '11111111', '↓↑↓↑↓↑↓↑'],
  ['切分', '10010001', '00100010', '01010101', '↓··↑·↑↓·'],
];
Uint8List drumWav(int bpm, List<String> rows, List<bool> enabled) {
  const rate = 22050;
  final n = (rate * 240 / bpm).round();
  final pcm = Int16List(n * 4);
  final rng = Random(3);
  for (int s = 0; s < 8; s++) {
    final start = (s * n / 8).round();
    double prev = 0;
    final k = enabled[0] && rows[0][s] == '1',
        sn = enabled[1] && rows[1][s] == '1',
        hat = enabled[2] && rows[2][s] == '1';
    for (int j = 0; j < rate * .25; j++) {
      final t = j / rate;
      final noise = rng.nextDouble() * 2 - 1;
      double v = 0;
      if (k) {
        v +=
            .56 *
            sin(2 * pi * (55 * t + 1.35 * (1 - exp(-65 * t)))) *
            exp(-22 * t);
      }
      if (sn) v += (.32 * noise + .19 * sin(2 * pi * 185 * t)) * exp(-26 * t);
      if (hat) v += (noise - prev) * (s.isEven ? 0.12 : 0.08) * exp(-64 * t);
      prev = noise;
      final i = (start + j) % n;
      pcm[i] = (pcm[i] + v * 30000).round().clamp(-32767, 32767);
    }
  }
  for (int i = n; i < pcm.length; i++) {
    pcm[i] = pcm[i % n];
  }
  return SoundFontEngine.encodeWav(pcm.buffer.asByteData(), rate);
}

Uint8List pianoPulse(
  Int16List bank,
  int bpm,
  List<String> rows,
  List<bool> enabled,
) {
  final bar = (24000 * 240 / bpm).round();
  final pcm = Int16List(bar * 4);
  for (int t = 0; t < 3; t++) {
    if (!enabled[t]) continue;
    final key = ([48, 64, 79][t] - 21) * 48000;
    for (int step = 0; step < 32; step++) {
      if (rows[t][step % 8] != '1') continue;
      final start = (bar * step / 8).round();
      final length = min(bar ~/ 8, [6300, 4600, 1800][t]);
      for (int i = 0; i < length; i++) {
        pcm[start + i] +=
            (bank[key + i] * [.44, .34, .18][t] * (1 - i / length)).round();
      }
    }
  }
  return SoundFontEngine.encodeWav(pcm.buffer.asByteData(), 24000);
}

class Groove extends StatefulWidget {
  const Groove({super.key});
  @override
  State<Groove> createState() => _GrooveState();
}

class _GrooveState extends State<Groove> {
  AudioPlayer? player;
  int bpm = 66, style = 0, current = -1;
  bool usePiano = false;
  bool playing = false, busy = false;
  var rows = grooves.first.sublist(1);
  final enabled = [true, true, true];
  final colors = [
    StageTheme.accent,
    StageTheme.correct,
    const Color(0xff95baff),
    Colors.white,
  ];
  Future<void> run(bool start) async {
    if (busy) return;
    setState(() {
      busy = true;
      playing = false;
      current = -1;
    });
    try {
      if (player != null) await player!.stop();
      if (!start || !mounted) return;
      if (player == null) {
        final p = player = AudioPlayer();
        p.onPositionChanged.listen((d) {
          if (!mounted || !playing) return;
          final step = (d.inMicroseconds * bpm / 30000000).floor() % 8;
          if (current != step) setState(() => current = step);
        });
        await p.setReleaseMode(ReleaseMode.loop);
      }
      if (!mounted) return;
      final bytes = usePiano
          ? pianoPulse(await SoundFontEngine.bank(), bpm, rows, enabled)
          : drumWav(bpm, rows, enabled);
      if (!mounted) return;
      await player!.play(BytesSource(bytes, mimeType: 'audio/wav'));
      playing = true;
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('播放失败 $e')));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void change(VoidCallback f) {
    setState(f);
    if (playing) run(true);
  }

  @override
  void dispose() {
    player?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => StageScaffold(
    appBar: const StageAppBar(title: '节奏与律动'),
    child: ListView(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      children: [
        Wrap(
          spacing: 7,
          children: [
            for (int i = 0; i < 4; i++)
              ChoiceChip(
                showCheckmark: false,
                label: Text(grooves[i][0]),
                selected: style == i,
                onSelected: busy
                    ? null
                    : (_) => change(() {
                        style = i;
                        rows = grooves[i].sublist(1);
                      }),
              ),
          ],
        ),
        Row(
          children: [
            Text(
              '$bpm BPM',
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
            Expanded(
              child: Slider(
                value: bpm.toDouble(),
                min: 40,
                max: 160,
                divisions: 120,
                onChanged: busy ? null : (v) => setState(() => bpm = v.round()),
                onChangeEnd: (_) {
                  if (playing) run(true);
                },
              ),
            ),
            FilledButton(
              onPressed: busy ? null : () => run(!playing),
              child: Text(playing ? '停止' : '播放'),
            ),
          ],
        ),
        Wrap(
          spacing: 10,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            const Text('音色'),
            for (final piano in [false, true])
              ChoiceChip(
                label: Text(piano ? '钢琴' : '鼓组'),
                selected: usePiano == piano,
                onSelected: busy
                    ? null
                    : (selected) {
                        if (selected) change(() => usePiano = piano);
                      },
              ),
          ],
        ),
        const Text('4/4    每格半拍   ·   点轨名静音，点方格改鼓点'),
        const SizedBox(height: 14),
        for (int r = -1; r < 4; r++)
          Row(
            children: [
              SizedBox(
                width: 56,
                child: r < 0
                    ? const Text('拍子')
                    : TextButton(
                        style: TextButton.styleFrom(padding: EdgeInsets.zero),
                        onPressed: busy || r == 3
                            ? null
                            : () => change(() => enabled[r] = !enabled[r]),
                        child: Text(
                          usePiano
                              ? ['低音', '中音', '高音', '扫弦'][r]
                              : ['底鼓', '军鼓', '踩镲', '扫弦'][r],
                          style: TextStyle(
                            color: r < 3 && !enabled[r]
                                ? Colors.grey
                                : colors[r],
                            decoration: r < 3 && !enabled[r]
                                ? TextDecoration.lineThrough
                                : null,
                          ),
                        ),
                      ),
              ),
              for (int i = 0; i < 8; i++)
                Expanded(
                  child: GestureDetector(
                    onTap: r < 0 || busy
                        ? null
                        : () => change(() {
                            final c = rows[r][i];
                            rows[r] = rows[r].replaceRange(
                              i,
                              i + 1,
                              r == 3
                                  ? (c == '·' ? (i.isEven ? '↓' : '↑') : '·')
                                  : (c == '1' ? '0' : '1'),
                            );
                          }),
                    child: Container(
                      height: r < 0 ? 30 : 48,
                      margin: const EdgeInsets.all(2),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(7),
                        border: current == i
                            ? Border.all(color: Colors.white, width: 2)
                            : null,
                        color:
                            r >= 0 && r < 3 && enabled[r] && rows[r][i] == '1'
                            ? colors[r]
                            : i.isEven
                            ? StageTheme.panelSoft
                            : StageTheme.panel,
                      ),
                      child: Text(
                        r < 0
                            ? (i.isEven ? '${1 + i ~/ 2}' : '&')
                            : r == 3
                            ? rows[r][i]
                            : rows[r][i] == '1'
                            ? '●'
                            : '',
                        style: TextStyle(
                          fontSize: r == 3 ? 22 : 14,
                          color: r >= 0 && r < 3 && enabled[r]
                              ? Colors.black
                              : Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        const SizedBox(height: 16),
        const Text(
          '↓ 下扫    ↑ 上扫    · 空挥不停手',
          style: TextStyle(color: StageTheme.accent, fontSize: 17),
        ),
        const SizedBox(height: 12),
        const Text(
          '① 只听底鼓和军鼓，拍腿找重音。\n② 加入踩镲，左手闷弦跟着箭头扫。\n③ 加入熟悉的和弦，试着唱一句。\n\n箭头只作动作提示。调整鼓点或速度后从头播放。点风格可恢复预设。',
          style: TextStyle(height: 1.7),
        ),
      ],
    ),
  );
}

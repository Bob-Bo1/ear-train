import 'dart:async';
import 'free_set_screen.dart';
import '../../domain/models/voice_score.dart';
import 'voice_native.dart' if (dart.library.js_interop) 'voice_web.dart';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../domain/models/daily_ear.dart';
import '../../core/audio/soundfont_engine.dart';
import '../theme/stage_theme.dart';
import 'pitch_link.dart' if (dart.library.js_interop) 'pitch_web.dart';

class EarStudio extends StatefulWidget {
  final bool daily;
  final SoundFontEngine Function()? createEngine;
  const EarStudio({super.key, this.daily = false, this.createEngine});
  @override
  State<EarStudio> createState() => _EarStudioState();
}

class _EarStudioState extends State<EarStudio> with WidgetsBindingObserver {
  final plan = Plan();
  final rng = Random();
  late final piano = widget.createEngine?.call() ?? SoundFontEngine();
  EarLog? log;
  String page = 'menu', message = '';
  bool daily = false,
      review = false,
      paused = false,
      hinted = false,
      heard = false;
  int stage = 0, number = 0, left = 180, epoch = 0;
  late DrillItem q;
  List<DrillItem> queue = [];
  final answers = <int>[];
  bool? right;
  final response = Stopwatch();
  final current = <Map<String, dynamic>>[];
  Timer? clock;
  final scroll = ScrollController();
  List<Drill> get course =>
      order.where((d) => plan.enabled.contains(d.index)).toList();
  int get limit => review
      ? queue.length
      : pairMode
      ? 10
      : plan.counts[q.drill.index];
  bool pairMode = false,
      revealed = false,
      listening = false,
      recording = false,
      micResult = false,
      waiting = false;
  int sessionLevel = 0;
  List<int> pair = [1, 2];
  bool get auto => daily && plan.adaptive;
  Plan get active {
    final p = Plan()..restore(plan.json);
    if (auto) {
      p.tones = levels[sessionLevel];
      p.length = 3 + sessionLevel;
      if (sessionLevel == 4) p.key = rng.nextInt(12);
    }
    if (pairMode) p.tones = pair;
    return p;
  }

  void cancelVoice() {
    waiting = false;
    if (listening) {
      listening = recording = false;
      stopVoice().ignore();
    }
  }

  Future<void> record() async {
    final id = ++epoch;
    piano.allNotesOff();
    setState(() {
      listening = true;
      message = '正在准备麦克风…';
    });
    try {
      await startVoice();
      if (!mounted || id != epoch) return;
      recording = true;
      for (int i = 3 + q.target.length; i > 0; i--) {
        setState(() {
          message = '请唱 · 剩 $i 秒 · 每个音保持半秒';
        });
        await Future.delayed(const Duration(seconds: 1));
        if (!mounted || id != epoch) return;
      }
      await finishVoice();
    } catch (_) {
      if (mounted && id == epoch) {
        cancelVoice();
        setState(() => message = '麦克风不可用，请检查权限或使用自评。');
      }
    }
  }

  Future<void> finishVoice() async {
    final id = ++epoch;
    setState(() => recording = false);
    try {
      final data = await stopVoice();
      if (!mounted || id != epoch) return;
      final result = gradeVoice(data, q.target.map((a) => a.first).toList());
      setState(() {
        listening = false;
        message = result.feedback;
      });
      if (result.stable) {
        micResult = true;
        answer(result.matched == q.target.length ? 1 : 0);
      }
    } catch (_) {
      if (mounted && id == epoch) {
        setState(() {
          listening = false;
          message = '采音失败，请改用自评。';
        });
      }
    }
  }

  Future<void> imagine() async {
    final id = ++epoch;
    piano.allNotesOff();
    waiting = true;
    for (int i = 4; i > 0; i--) {
      setState(() => message = '心里想，再唱出来 · $i 秒后听答案');
      await Future.delayed(const Duration(seconds: 1));
      if (!mounted || id != epoch) return;
    }
    setState(() {
      waiting = false;
      message = '听钢琴核对，再自评。';
    });
    play(q.target, hint: true);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      if (listening || waiting) {
        epoch++;
        cancelVoice();
        setState(() => message = '已中止，可重新开始');
      }
      if (page == 'quiz' && (daily || useClock) && !paused) pause();
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    init();
    clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted ||
          page != 'quiz' ||
          !useClock ||
          paused ||
          ModalRoute.of(context)?.isCurrent != true) {
        return;
      }
      if (left <= 1) {
        advance();
      } else {
        setState(() => left--);
      }
    });
  }

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    log = EarLog(prefs);
    final raw = prefs.getString('ear.plan.1');
    if (raw != null) plan.restore(jsonDecode(raw));
    if (widget.daily) {
      setup();
    } else {
      setState(() {});
    }
  }

  void save() {
    setState(() {});
    log!.prefs.setString('ear.plan.1', jsonEncode(plan.json));
  }

  @override
  void dispose() {
    epoch++;
    WidgetsBinding.instance.removeObserver(this);
    cancelVoice();
    clock?.cancel();
    scroll.dispose();
    piano.dispose();
    super.dispose();
  }

  void top() {
    if (scroll.hasClients) scroll.jumpTo(0);
  }

  void go(String next) {
    epoch++;
    cancelVoice();
    response.stop();
    piano.allNotesOff();
    top();
    setState(() {
      page = next;
      message = '';
    });
  }

  void start([Drill? d, bool retry = false, bool focus = false]) {
    daily = d == null && !retry;
    sessionLevel = log!.level;
    pairMode = focus;
    if (focus) pair = log!.confusedPair;
    review = retry;
    queue = retry ? log!.weak.take(10).toList() : [];
    if (retry && queue.isEmpty) return;
    current.clear();
    stage = 0;
    number = 0;
    final first = d ?? (retry ? queue.first.drill : course.first);
    left = plan.minutes[first.index] * 60;
    question(first);
  }

  void question(Drill d) {
    epoch++;
    cancelVoice();
    micResult = false;
    revealed = !plan.hidden;
    piano.allNotesOff();
    if (review) {
      q = queue[number];
    } else {
      final prev = page == 'quiz' ? q.key : '';
      final config = active;
      if (d.vocal) {
        config.tones =
            (!auto && plan.vocalTones != null ? plan.vocalTones! : config.tones)
                .where((i) => i != 0)
                .toList();
      }
      for (int i = 0; i < 8; i++) {
        q = DrillItem.next(d, config, rng);

        if (q.key != prev || d.vocal || d == Drill.note) break;
      }
    }
    response.stop();
    response.reset();
    answers.clear();
    paused = hinted = heard = false;
    right = null;
    message = '';
    page = 'quiz';
    top();
    setState(() {});
    play(q.sound, main: true);
  }

  void advance() {
    if (!daily || stage + 1 >= course.length) {
      go('report');
      return;
    }
    stage++;
    number = 0;
    left = plan.minutes[course[stage].index] * 60;
    question(course[stage]);
  }

  void next() {
    if (!useClock && number + 1 >= limit) {
      advance();
    } else {
      number++;
      question(q.drill);
    }
  }

  void pause() {
    setState(() {
      paused = !paused;
      if (paused) {
        epoch++;
        cancelVoice();
        message = "";
        piano.allNotesOff();
        response.stop();
      } else if (!heard) {
        play(q.sound, main: true);
      } else if (right == null) {
        response.start();
      }
    });
  }

  Future<void> play(
    List<List<int>> sound, {
    bool hint = false,
    bool main = false,
  }) async {
    final id = ++epoch;
    if (hint && right == null) {
      setState(() => hinted = true);
    }
    final duration = hint && q.drill == Drill.melody
        ? 950
        : sound.length > 4
        ? 580
        : 850;
    const gap = 160;
    try {
      await piano.playChordSequence(
        sound,
        Duration(milliseconds: duration),
        const Duration(milliseconds: gap),
      );
      if (!mounted || id != epoch) return;
      if (main && !heard) {
        await Future.delayed(
          Duration(milliseconds: (duration + gap) * sound.length - gap),
        );
        if (mounted && id == epoch && right == null) {
          response.start();
          setState(() {
            heard = true;
            message = '';
          });
        }
      }
    } catch (e) {
      if (mounted && id == epoch) setState(() => message = '播放未完成，请点重播。');
    }
  }

  void answer(int v) {
    if (!heard || right != null || paused) return;
    answers.add(v);
    if (answers.length < q.answer.length) {
      setState(() {});
      return;
    }
    response.stop();
    final result = q.drill.vocal
        ? v == 1
        : answers.join(',') == q.answer.join(',');
    setState(() => right = result);
    log!.add(
      q,
      result,
      hinted,
      response.elapsedMilliseconds,
      chosen: answers,
      mic: micResult,
      level: auto && q.drill == Drill.note ? sessionLevel : null,
    );
    if (auto && q.drill == Drill.note) log!.promote();
    current.add(log!.rows.last);
    if (!result && (q.drill == Drill.note || q.drill == Drill.melody)) {
      play([...DrillItem(q.drill, q.root, answers).target, [], ...q.target]);
    }
    if (!result && q.drill == Drill.quality) {
      play([triad(q.root, v), ...q.target]);
    }
  }

  Widget group(List<Widget> children) => Wrap(
    spacing: 8,
    runSpacing: 8,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: children,
  );
  Widget title(String text) => Padding(
    padding: const EdgeInsets.only(top: 14, bottom: 10),
    child: Text(
      text,
      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 19),
    ),
  );
  Widget primary(String text, VoidCallback? action) => FilledButton(
    onPressed: action,
    style: StageTheme.primaryButtonStyle(),
    child: Text(text),
  );
  Widget btn(String text, VoidCallback? action) =>
      OutlinedButton(onPressed: action, child: Text(text));
  Widget card(List<Widget> children) => Container(
    margin: const EdgeInsets.symmetric(vertical: 8),
    padding: const EdgeInsets.all(18),
    decoration: StageTheme.panelDecoration(),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    ),
  );
  static const order = [
    Drill.returning,
    Drill.sing,
    Drill.note,
    Drill.quality,
    Drill.melody,
    Drill.degree,
    Drill.progression,
  ];
  static const muted = TextStyle(color: StageTheme.textSecondary, fontSize: 13);
  static const icons = [
    Icons.mic_none,
    Icons.music_note,
    Icons.piano,
    Icons.stacked_bar_chart,
    Icons.graphic_eq,
    Icons.queue_music,
    Icons.repeat,
  ];
  bool get configuring => page == 'setup';
  bool get useClock =>
      !review && !pairMode && (daily ? plan.timed : plan.singleTimer);
  int amount(Drill d, bool timer) =>
      (timer ? plan.minutes : plan.counts)[d.index];
  String range(Drill d, {bool inDaily = false}) {
    final guided = inDaily && plan.adaptive;
    final key = guided && log!.level == 4 ? '随机调' : '${keys[plan.key]} 调';
    final tones = guided
        ? levels[log!.level]
        : d.vocal
        ? (plan.vocalTones ?? plan.tones)
        : plan.tones;
    final notes = tones
        .where((n) => !d.vocal || n != 0)
        .map((n) => n + 1)
        .join(' ');
    return switch (d) {
      Drill.quality =>
        '${plan.randomRoot ? "随机根音" : key} · ${plan.types.map((i) => qualities[i]).join(" / ")}',
      Drill.degree => '$key · ${plan.degrees.map((i) => i + 1).join(" ")} 级',
      Drill.progression => '$key · ${plan.songs.length} 组进行',
      Drill.melody =>
        '$key · $notes · ${guided ? 3 + log!.level : plan.length} 音',
      _ => '$key · $notes',
    };
  }

  void setup() {
    go('setup');
  }

  void changeSelection(Drill d) {
    if (plan.enabled.contains(d.index)) {
      plan.enabled.remove(d.index);
    } else {
      plan.enabled.add(d.index);
    }
    save();
  }

  Widget toggle(String label, bool value, ValueChanged<bool> change) =>
      SwitchListTile(
        title: Text(label),
        value: value,
        onChanged: change,
        contentPadding: EdgeInsets.zero,
        dense: true,
      );
  Widget stepper(Drill d, bool timer, VoidCallback update) {
    final list = timer ? plan.minutes : plan.counts;
    final value = list[d.index];
    Widget step(int delta) => IconButton(
      tooltip: '${d.label}${delta > 0 ? "增加" : "减少"}${timer ? "分钟" : "题数"}',
      visualDensity: VisualDensity.compact,
      onPressed: value + delta < 1 || value + delta > (timer ? 60 : 100)
          ? null
          : () {
              list[d.index] += delta;
              update();
            },
      icon: Icon(delta > 0 ? Icons.add : Icons.remove, size: 19),
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        step(-1),
        PopupMenuButton<int>(
          tooltip: '快速选择${d.label}${timer ? "时长" : "题数"}',
          onSelected: (v) {
            list[d.index] = v;
            update();
          },
          itemBuilder: (_) => [
            for (final v
                in timer
                    ? [1, 2, 3, 5, 10, 15, 20, 30]
                    : [1, 3, 5, 10, 15, 20, 30, 50])
              PopupMenuItem(value: v, child: Text('$v ${timer ? "分钟" : "题"}')),
          ],
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(
              '$value ${timer ? "分" : "题"}',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                color: StageTheme.accent,
              ),
            ),
          ),
        ),
        step(1),
      ],
    );
  }

  Future<void> configure(Drill d, {bool dailySettings = false}) async {
    final editing = page == 'quiz';
    final resume = editing && !paused;
    if (resume) pause();
    final before = jsonEncode(plan.json);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: StageTheme.panel,
      constraints: const BoxConstraints(maxWidth: 620),
      builder: (context) => StatefulBuilder(
        builder: (context, refresh) {
          void apply() {
            refresh(() {});
            save();
          }

          void manual() {
            if (dailySettings) plan.adaptive = false;
            apply();
          }

          final melodic = d.vocal || d == Drill.note || d == Drill.melody;
          final guided = dailySettings && plan.adaptive;
          final source = guided
              ? levels[log!.level]
              : d.vocal
              ? plan.vocalTones ?? plan.tones
              : plan.tones;
          Widget optionsFor(
            List<String> labels,
            List<int> selected, {
            bool notes = false,
          }) => group([
            for (int i = 0; i < labels.length; i++)
              if (!(d.vocal && i == 0))
                FilterChip(
                  label: Text(labels[i]),
                  selected: selected.contains(i),
                  onSelected:
                      selected.contains(i) &&
                          selected.where((v) => !d.vocal || v != 0).length <=
                              (d.vocal ? 1 : 2)
                      ? null
                      : (on) {
                          final copy = selected
                              .where((v) => !d.vocal || v != 0)
                              .toList();
                          if (on) {
                            copy.add(i);
                            copy.sort();
                          } else if (copy.length > (d.vocal ? 1 : 2)) {
                            copy.remove(i);
                          } else {
                            return;
                          }
                          if (notes) {
                            if (d.vocal) {
                              plan.vocalTones = copy;
                            } else {
                              plan.tones = copy;
                            }
                            manual();
                          } else {
                            selected
                              ..clear()
                              ..addAll(copy);
                            apply();
                          }
                        },
                ),
          ]);
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(child: title('${d.label}设置')),
                      IconButton(
                        tooltip: '关闭',
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                  Flexible(
                    child: ListView(
                      shrinkWrap: true,
                      children: [
                        if (!dailySettings)
                          Row(
                            children: [
                              Expanded(
                                child: toggle('计时', plan.singleTimer, (v) {
                                  plan.singleTimer = v;
                                  apply();
                                }),
                              ),
                              stepper(d, plan.singleTimer, apply),
                            ],
                          ),
                        if (melodic) ...[
                          title(d.vocal ? '回唱与视唱 · 可单练一个音' : '单音与听写 · 至少选两个音'),
                          if (guided)
                            const Text('当前自动进阶，手动选音或长度后切换为自选。', style: muted),
                          optionsFor(sol, source, notes: true),
                          if (d == Drill.melody) ...[
                            title('每题几个音'),
                            group([
                              for (int i = 3; i <= 8; i++)
                                ChoiceChip(
                                  label: Text('$i 音'),
                                  selected:
                                      (guided ? 3 + log!.level : plan.length) ==
                                      i,
                                  onSelected: (_) {
                                    plan.length = i;
                                    manual();
                                  },
                                ),
                            ]),
                          ],
                          if (d == Drill.returning)
                            toggle('回唱显示起音', plan.showStart, (v) {
                              plan.showStart = v;
                              apply();
                            }),
                          if (!d.vocal)
                            toggle('先隐藏选项', plan.hidden, (v) {
                              plan.hidden = v;
                              apply();
                            }),
                        ],
                        if (d == Drill.quality) ...[
                          title('和弦属性 · 至少选两种'),
                          optionsFor(qualities, plan.types),
                          toggle('随机根音', plan.randomRoot, (v) {
                            plan.randomRoot = v;
                            apply();
                          }),
                        ],
                        if (d == Drill.degree) ...[
                          title('和弦级数 · 至少选两项'),
                          optionsFor(
                            List.generate(7, (i) => '${i + 1} 级'),
                            plan.degrees,
                          ),
                        ],
                        if (d == Drill.progression) ...[
                          title('和弦进行 · 至少选两组'),
                          optionsFor(patterns, plan.songs),
                        ],
                        if (d != Drill.quality || !plan.randomRoot) ...[
                          title(d == Drill.quality ? '固定根音' : '主调 · 各项共用'),
                          group([
                            for (int i = 0; i < 12; i++)
                              ChoiceChip(
                                label: Text(keys[i]),
                                selected:
                                    plan.key == i &&
                                    !(guided && log!.level == 4),
                                onSelected: (_) {
                                  plan.key = i;
                                  if (guided && log!.level == 4) {
                                    plan.adaptive = false;
                                  }
                                  apply();
                                },
                              ),
                          ]),
                        ],
                        const SizedBox(height: 12),
                      ],
                    ),
                  ),
                  primary('完成', () => Navigator.pop(context)),
                ],
              ),
            ),
          );
        },
      ),
    );
    if (!mounted || !editing || page != 'quiz') return;
    if (before != jsonEncode(plan.json)) {
      if (!daily) left = plan.minutes[d.index] * 60;
      if (right != null) {
        next();
      } else {
        question(d);
      }
    } else if (resume && paused) {
      pause();
    }
  }

  Widget freeButton() => OutlinedButton.icon(
    onPressed: () => Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            FreeSetScreen(plan, log!.prefs, createEngine: widget.createEngine),
      ),
    ),
    icon: const Icon(Icons.fact_check_outlined),
    label: const Text('自选练测'),
  );
  List<Widget> setupPage() => [
    freeButton(),
    Row(
      children: [
        Expanded(
          child: Text(
            plan.timed ? '按时间练' : '按题数练',
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
          ),
        ),
        Text('计时', style: muted),
        Switch(
          value: plan.timed,
          onChanged: (v) {
            plan.timed = v;
            save();
          },
        ),
      ],
    ),
    const Text('点名称选范围，点数字改时长或题数。', style: muted),
    const SizedBox(height: 8),
    for (final d in order)
      Builder(
        builder: (_) {
          final enabled = plan.enabled.contains(d.index);
          return Container(
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: StageTheme.line)),
            ),
            child: Row(
              children: [
                Checkbox(
                  value: enabled,
                  semanticLabel: '练${d.label}',
                  onChanged: (_) => changeSelection(d),
                ),
                Expanded(
                  child: InkWell(
                    onTap: () => configure(d, dailySettings: true),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  d.label,
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                    color: enabled
                                        ? Colors.white
                                        : StageTheme.textMuted,
                                  ),
                                ),
                              ),
                              const Icon(
                                Icons.chevron_right,
                                size: 18,
                                color: StageTheme.textMuted,
                              ),
                            ],
                          ),
                          Text(range(d, inDaily: true), style: muted),
                        ],
                      ),
                    ),
                  ),
                ),
                if (enabled)
                  stepper(d, plan.timed, save)
                else
                  TextButton(
                    onPressed: () => changeSelection(d),
                    child: const Text('加入'),
                  ),
              ],
            ),
          );
        },
      ),
    toggle('每日自动进阶', plan.adaptive, (v) {
      plan.adaptive = v;
      save();
    }),
    if (plan.adaptive)
      const Text(
        '按等级选音和听写长度。连续三个训练日，每天至少 20 道独立单音，正确率达到 85% 后升级。',
        style: muted,
      ),
    group([
      TextButton(
        onPressed: () {
          plan.enabled = [6, 0, 1, 2, 4];
          plan.timed = true;
          plan.minutes = [5, 5, 3, 3, 4, 4, 3];
          save();
        },
        child: const Text('恢复 20 分钟安排'),
      ),
      TextButton(
        onPressed: () {
          plan.enabled = plan.enabled.isEmpty
              ? [for (final d in order) d.index]
              : [];
          save();
        },
        child: Text(plan.enabled.isEmpty ? '全选' : '清空选择'),
      ),
    ]),
  ];
  List<Widget> menu() => [
    primary('每日练耳', setup),
    freeButton(),
    title('单项练习'),
    for (final d in order)
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Icon(icons[d.index], color: StageTheme.accent),
        title: Text(d.label),
        subtitle: Text(range(d), style: muted),
        trailing: IconButton(
          tooltip: '${d.label}设置',
          icon: const Icon(Icons.tune),
          onPressed: () => configure(d),
        ),
        onTap: () => start(d),
      ),
    title('复习与记录'),
    group([
      btn('易混音专项', () => start(Drill.note, false, true)),
      btn(
        '错题强化 · ${log!.weak.length}',
        log!.weak.isEmpty ? null : () => start(null, true),
      ),
      btn('训练报告', () => go('history')),
    ]),
    Text(
      '易混音 · ${log!.confusedPair.map((i) => sol[i]).join(" / ")}',
      style: muted,
    ),
  ];
  List<int> get options {
    if (pairMode) return pair;
    if (auto && (q.drill == Drill.note || q.drill == Drill.melody)) {
      return levels[sessionLevel];
    }
    if (review) {
      return List.generate(switch (q.drill) {
        Drill.quality => 3,
        Drill.progression => patterns.length,
        _ => 7,
      }, (i) => i);
    }
    return switch (q.drill) {
      Drill.quality => plan.types,
      Drill.degree => plan.degrees,
      Drill.progression => plan.songs,
      _ => plan.tones,
    };
  }

  String option(int i) => switch (q.drill) {
    Drill.quality => qualities[i],
    Drill.degree => '${i + 1} 级',
    Drill.progression => patterns[i],
    _ => sol[i],
  };
  List<Widget> quiz() {
    final d = q.drill, done = right != null;
    final chord = d == Drill.degree || d == Drill.quality;
    final sing = d.vocal;
    final back = d == Drill.returning;
    final label = review
        ? '错题强化'
        : daily
        ? '第 ${stage + 1} / ${course.length} 段'
        : '专项';
    return [
      Row(
        children: [
          Expanded(
            child: Text(
              useClock
                  ? '$label · 第 ${number + 1} 题'
                  : '${pairMode ? "易混音" : label}   ·   ${number + 1} / $limit',
              style: const TextStyle(
                color: StageTheme.accent,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          if (useClock)
            Text('${left ~/ 60}:${(left % 60).toString().padLeft(2, "0")}'),
          if (useClock || daily)
            IconButton(
              tooltip: paused ? '继续' : '暂停',
              onPressed: pause,
              icon: Icon(paused ? Icons.play_arrow : Icons.pause),
            ),
        ],
      ),
      LinearProgressIndicator(
        value: useClock
            ? 1 - left / (plan.minutes[d.index] * 60)
            : (number + (done ? 1 : 0)) / limit,
        color: StageTheme.accent,
      ),
      if (paused) ...[
        title('练习已暂停'),
        primary('继续训练', pause),
      ] else ...[
        card([
          Text(
            '${d.label}   ·   ${d == Drill.quality ? "钢琴" : "${keys[q.root % 12]} 大调"}',
            style: const TextStyle(fontSize: 21, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text(d.tip),
          if (back) ...[
            if (plan.showStart || done)
              title(
                '起音 ${q.name} · ${[for (int i = q.answer.first; i >= 0; i--) sol[i].split(" ").last].join(" → ")}',
              )
            else
              const Text('先模唱第二个音，再逐级唱回 Do。'),
            if (!listening && !waiting && !done)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: () {
                    if (!plan.showStart) hinted = true;
                    plan.showStart = !plan.showStart;
                    save();
                  },
                  child: Text(plan.showStart ? "隐藏起音" : "显示起音"),
                ),
              ),
          ],
          if (d == Drill.sing) title('目标  ${q.name}  ·  允许跨八度'),
          if (d == Drill.note && auto)
            Text('第 ${sessionLevel + 1} 阶 · 每日独立听辨目标 20 题'),

          if (d == Drill.melody)
            title(
              List.generate(
                q.answer.length,
                (i) => i < answers.length ? '${answers[i] + 1}' : '—',
              ).join('    '),
            ),
          const SizedBox(height: 12),
          if (listening) ...[
            if (recording) btn('结束采音', finishVoice),
          ] else if (waiting)
            btn('取消留白', () {
              epoch++;
              setState(() {
                waiting = false;
                message = '';
              });
            })
          else
            group([
              if (sing && !done) btn('麦克风判分', heard ? record : null),
              if (d == Drill.sing && !done)
                btn('留白 4 秒后核对', heard ? imagine : null),
              btn(
                heard
                    ? '重播'
                    : message.isEmpty
                    ? '播放中…'
                    : '重播',
                heard || message.isNotEmpty
                    ? () => play(q.sound, main: true)
                    : null,
              ),
              if (sing)
                btn(
                  back ? '示范回唱' : '听目标音',
                  heard ? () => play(q.target, hint: true) : null,
                ),
              if (chord)
                btn(
                  '拆开听',
                  heard
                      ? () => play([
                          for (final n in q.target.first) [n],
                          ...q.target,
                        ], hint: true)
                      : null,
                ),
              if (d == Drill.progression)
                btn(
                  '只听低音',
                  heard
                      ? () => play([
                          for (final a in q.target) [a.first],
                        ], hint: true)
                      : null,
                ),
              if (d == Drill.melody)
                btn('慢速分音', heard ? () => play(q.target, hint: true) : null),
              if (d == Drill.sing && pitchAvailable)
                btn(
                  '打开音准表',
                  heard
                      ? () {
                          if (daily || useClock) pause();
                          openPitch(q.root, q.answer.first);
                        }
                      : null,
                ),
            ]),
          if (message.isNotEmpty) Text(message),
          if (hinted) const Text('已用提示，本题单独统计。'),
        ]),
        if (!done && !listening && !waiting) ...[
          if (sing) ...[
            const Text('自评', style: muted),
            group([
              btn('唱准了', heard ? () => answer(1) : null),
              btn('还需练', heard ? () => answer(0) : null),
            ]),
          ] else if (!revealed && (d == Drill.note || d == Drill.melody)) ...[
            primary(
              '显示选项',
              heard ? () => setState(() => revealed = true) : null,
            ),
          ] else ...[
            LayoutBuilder(
              builder: (_, box) {
                final n = min(
                  options.length,
                  max(
                    2,
                    (box.maxWidth / (d == Drill.progression ? 125 : 82))
                        .floor(),
                  ),
                );
                return Wrap(
                  spacing: 6,
                  runSpacing: 8,
                  children: [
                    for (final i in options)
                      SizedBox(
                        width: (box.maxWidth - 6 * (n - 1)) / n,
                        height: 64,
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            backgroundColor: const Color(0xfff4f1e8),
                            foregroundColor: StageTheme.accentText,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(9),
                            ),
                            textStyle: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          onPressed: heard ? () => answer(i) : null,
                          child: Text(option(i)),
                        ),
                      ),
                  ],
                );
              },
            ),
            if (answers.isNotEmpty)
              group([
                btn('撤回', () => setState(() => answers.removeLast())),
                btn('清空', () => setState(answers.clear)),
              ]),
          ],
        ] else if (done) ...[
          title(
            '${sing
                ? (micResult ? "麦克风判分" : "自评")
                : right!
                ? "正确"
                : "再听一次"}   ·   ${q.name}',
          ),
          if (!right! && (d == Drill.note || d == Drill.melody))
            const Text('自动对比 · 先听你的选择，再听正确答案。'),
          if (!sing && !right!)
            Text('你的选择   ${answers.map(option).join("  ")}'),
          if (chord) ...[
            if (!right! && d == Drill.quality)
              const Text('自动对比顺序：你的选择 → 正确和弦，根音相同。'),
            group([
              for (int i = 0; i < 3; i++)
                btn(qualities[i], () => play([triad(q.target.first.first, i)])),
            ]),
          ],
          if (!right! &&
              (d == Drill.note || d == Drill.melody || d == Drill.degree))
            btn(
              '听我的选择，再听答案',
              () => play([
                ...DrillItem(d, q.root, answers).target,
                [],
                ...q.target,
              ]),
            ),
          if (d == Drill.progression)
            btn(
              '对照我的选择与答案',
              () => play([
                for (final c in patterns[answers.first].split(''))
                  degreeNotes(q.root, int.parse(c) - 1),
                [],
                ...q.target,
              ]),
            ),
          const SizedBox(height: 12),
          primary(
            useClock || number + 1 < limit
                ? '下一题'
                : daily && stage + 1 < course.length
                ? '进入下一段'
                : '查看本次报告',
            next,
          ),
        ],
      ],
      const SizedBox(height: 16),
      group([
        if (daily && stage + 1 < course.length)
          TextButton(onPressed: advance, child: const Text('提前换段')),
        TextButton(onPressed: () => go('report'), child: const Text('结束并查看报告')),
      ]),
    ];
  }

  String stats(List<Map<String, dynamic>> rows) {
    final blind = rows
        .where((a) => !a['h'] && !DrillItem.parse(a['q']).drill.vocal)
        .toList();
    final hit = blind.where((a) => a['ok']).length;
    if (blind.isEmpty) return '暂无独立作答';
    final ms = blind.fold<int>(0, (v, a) => v + (a['ms'] as int));
    return '$hit / ${blind.length}   ·   ${(100 * hit / blind.length).round()}%   ·   平均 ${(ms / blind.length / 1000).toStringAsFixed(1)} 秒';
  }

  List<Widget> report() {
    final rows = page == 'report' ? current : log!.rows;
    final days = log!.rows
        .map((a) => a['day'])
        .toSet()
        .toList()
        .reversed
        .take(7);
    final confused = <String, int>{};
    for (final row in rows) {
      if (row['ok'] == true || row['h'] == true || row['picked'] == null) {
        continue;
      }
      final item = DrillItem.parse(row['q']);
      if (item.drill.vocal) continue;
      final wrong = DrillItem(
        item.drill,
        item.root,
        List<int>.from(row['picked']),
      );
      final pair = '${item.drill.label}    ${item.name}  听成  ${wrong.name}';
      confused[pair] = (confused[pair] ?? 0) + 1;
    }
    final sorted = confused.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final hints = rows.where((a) => a['h'] == true);
    return [
      title(page == 'report' ? '本次训练' : '训练报告 · 最近 3000 题'),
      card([
        const Text('独立听辨   /   首次作答'),
        title(stats(rows)),
        Text(
          '提示后答对 ${hints.where((a) => a["ok"]).length} / ${hints.length}   ·   回唱和视唱单独统计',
        ),
      ]),
      for (final d in Drill.values)
        if (rows.any((a) => DrillItem.parse(a['q']).drill == d))
          Builder(
            builder: (_) {
              final sub = rows
                  .where((a) => DrillItem.parse(a['q']).drill == d)
                  .toList();
              return ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(d.label),
                subtitle: Text(
                  d.vocal
                      ? [
                          for (final mic in [false, true])
                            '${mic ? "麦克风" : "自评"} ${sub.where((a) => (a["mic"] == true) == mic && a["ok"] == true).length} / ${sub.where((a) => (a["mic"] == true) == mic).length}',
                        ].join(" · ")
                      : stats(sub),
                ),
              );
            },
          ),
      if (sorted.isNotEmpty) title('容易听混的音与和弦'),
      for (final e in sorted.take(5)) Text('${e.key}    ·    ${e.value} 次'),
      title('近 7 个训练日 · 独立听辨'),
      for (final day in days)
        Text(
          '$day    ${stats(log!.rows.where((a) => a["day"] == day).toList())}',
        ),
      title('待强化 · ${log!.weak.length}'),
      const Text('按未纠正次数排序。独立答对一次抵消一次错误。'),
      for (final item in log!.weak.take(6))
        Text('${item.drill.label}    ${item.name}'),
      const SizedBox(height: 12),
      group([
        btn('练错题', log!.weak.isEmpty ? null : () => start(null, true)),
        btn('返回专项', () => go('menu')),
      ]),
    ];
  }

  bool get atRoot => page == 'menu' || (configuring && widget.daily);
  void back() {
    if (atRoot) {
      Navigator.pop(context);
      return;
    }
    go(page == 'quiz' && daily ? 'setup' : 'menu');
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: atRoot,
    onPopInvokedWithResult: (popped, result) {
      if (!popped) back();
    },
    child: Theme(
      data: Theme.of(context).copyWith(
        colorScheme: Theme.of(context).colorScheme.copyWith(
          primary: StageTheme.accent,
          onPrimary: StageTheme.accentText,
          secondary: StageTheme.accent,
          onSecondary: StageTheme.accentText,
          secondaryContainer: StageTheme.accent,
          onSecondaryContainer: StageTheme.accentText,
        ),
        progressIndicatorTheme: const ProgressIndicatorThemeData(
          linearTrackColor: StageTheme.line,
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
            foregroundColor: StageTheme.textSecondary,
          ),
        ),
      ),
      child: StageScaffold(
        appBar: StageAppBar(
          title: configuring || page == 'quiz' && daily ? '每日练耳' : '练耳工作室',
          actions: [
            if (page == 'quiz' &&
                !review &&
                !pairMode &&
                !listening &&
                !waiting &&
                !paused)
              IconButton(
                tooltip: '练习设置',
                onPressed: () => configure(q.drill, dailySettings: daily),
                icon: const Icon(Icons.tune),
              ),
          ],
          leading: IconButton(
            tooltip: '返回',
            icon: const Icon(Icons.arrow_back),
            onPressed: back,
          ),
        ),
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: log == null
                ? const Center(child: CircularProgressIndicator())
                : Column(
                    children: [
                      Expanded(
                        child: ListView(
                          controller: scroll,
                          padding: const EdgeInsets.fromLTRB(20, 14, 20, 36),
                          children: configuring
                              ? setupPage()
                              : page == 'menu'
                              ? menu()
                              : page == 'quiz'
                              ? quiz()
                              : report(),
                        ),
                      ),
                      if (configuring)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  course.isEmpty
                                      ? '至少选一项'
                                      : '${course.length} 项 · ${course.fold<int>(0, (total, d) => total + amount(d, plan.timed))} ${plan.timed ? "分钟" : "题"}',
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              Expanded(
                                child: primary(
                                  '开始练习',
                                  course.isEmpty ? null : () => start(),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
          ),
        ),
      ),
    ),
  );
}

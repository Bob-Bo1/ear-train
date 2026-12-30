import 'coach_store.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/audio/soundfont_engine.dart';
import '../../domain/models/daily_ear.dart';
import '../../domain/models/free_set.dart';
import '../../domain/models/voice_score.dart';
import '../theme/stage_theme.dart';
import 'voice_native.dart' if (dart.library.js_interop) 'voice_web.dart';

class FreeSetScreen extends StatefulWidget {
  final Plan plan;
  final Data? assignment;
  final SharedPreferences prefs;
  final SoundFontEngine Function()? createEngine;
  const FreeSetScreen(
    this.plan,
    this.prefs, {
    super.key,
    this.createEngine,
    this.assignment,
  });
  @override
  State<FreeSetScreen> createState() => _FreeSetState();
}

class _FreeSetState extends State<FreeSetScreen> with WidgetsBindingObserver {
  bool get assigned => widget.assignment != null;
  String get draft => assigned ? draftKey(widget.assignment!) : 'free.draft.1';
  String syncStatus = '';
  static const config = 'free.settings.1', history = 'free.log.1';
  late final piano = widget.createEngine?.call() ?? SoundFontEngine();
  late final prefs = widget.prefs;
  late Data c;
  Data session = {};
  List<Data> recent = [];
  String page = 'setup', msg = '';
  int epoch = 0;
  bool busy = false, mic = false;
  final scroll = ScrollController();
  Timer? timer;
  Map get tasks => c['tasks'];
  bool get exam => c['exam'];
  bool has(Task t) => tasks.containsKey(t.name);
  int get total => tasks.values.fold<int>(0, (a, b) => a + (b as int));
  List get items => session['items'];
  int get index => session['index'];
  Data get q => items[index];
  Task get t => kind(q);
  bool get done => q.containsKey('ok');
  bool get playing => page == 'run';
  bool get canHear => !exam || q['plays'] < c['plays'];
  bool get ready => !busy && q['plays'] > 0 && !done;
  bool foreground = true;
  bool get hasDraft => prefs.containsKey(draft);
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    c = prefs.containsKey(config)
        ? jsonDecode(prefs.getString(config)!)
        : clone(settings(widget.plan));
    recent = List<Data>.from(jsonDecode(prefs.getString(history) ?? '[]'));
    if (assigned) {
      final job = widget.assignment!;
      c = clone(settings(Plan()))..addAll(clone(job['cfg']));
      if (hasDraft) {
        session = jsonDecode(prefs.getString(draft)!);
        c = session['cfg'];
      } else {
        session = {
          'cfg': clone(c),
          'items': generate(c, Random()),
          'index': 0,
          'date': DateTime.now().toString().substring(0, 16),
          'job': job['id'],
          'goal': job['goal'] ?? {},
          'title': job['title'],
          'run': DateTime.now().microsecondsSinceEpoch.toString(),
        };
        save();
      }
      page = 'run';
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && playing && !done && q['plays'] == 0) listen();
      });
    }
    timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (playing &&
          foreground &&
          c['timer'] &&
          !done &&
          q['plays'] > 0 &&
          !busy &&
          ModalRoute.of(context)?.isCurrent == true) {
        setState(() => q['time']++);
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    foreground = s == AppLifecycleState.resumed;
    if (playing &&
        (s == AppLifecycleState.hidden || s == AppLifecycleState.paused)) {
      halt();
      save();
      setState(() => msg = '已暂停，点播放或继续作答');
    }
  }

  void halt() {
    epoch++;
    piano.allNotesOff();
    if (mic) stopVoice().ignore();
    busy = mic = false;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    timer?.cancel();
    halt();
    piano.dispose();
    scroll.dispose();
    super.dispose();
  }

  void show(String p) {
    halt();
    if (scroll.hasClients) scroll.jumpTo(0);
    setState(() {
      page = p;
      msg = '';
    });
  }

  void change(VoidCallback update) {
    setState(update);
    prefs.setString(config, jsonEncode(c));
  }

  void save() {
    prefs.setString(draft, jsonEncode(session));
  }

  void open({bool resume = false}) {
    if (resume) {
      session = jsonDecode(prefs.getString(draft)!);
      c = session['cfg'];
    } else {
      session = {
        'cfg': clone(c),
        'items': generate(c, Random()),
        'index': 0,
        'date': DateTime.now().toString().substring(0, 16),
      };
    }
    show('run');
    save();
    if (!done && q['plays'] == 0) listen();
  }

  void back() {
    if (assigned || page == 'setup') {
      if (assigned && playing) {
        save();
      }
      Navigator.pop(context);
      return;
    }
    if (playing) save();
    c = prefs.containsKey(config)
        ? jsonDecode(prefs.getString(config)!)
        : clone(settings(widget.plan));
    show('setup');
  }

  Future<void> discard() async {
    if (await showDialog<bool>(
              context: context,
              builder: (ctx) => AlertDialog(
                title: const Text('放弃本组进度？'),
                content: const Text('已完成的报告和原有练习记录会保留。'),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('取消'),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(ctx, true),
                    child: const Text('放弃本组'),
                  ),
                ],
              ),
            ) ==
            true &&
        mounted) {
      await prefs.remove(draft);
      if (mounted) setState(() {});
    }
  }

  Future<void> listen({
    List<List<int>>? extra,
    bool hint = false,
    Data? replay,
  }) async {
    if (busy) return;
    final main = extra == null && replay == null;
    if (main && !canHear) return;
    final sound = extra ?? [for (final a in (replay ?? q)['sound']) nums(a)];
    final id = ++epoch;
    setState(() {
      busy = true;
      msg = '播放中…';
    });
    try {
      await piano.playChordSequence(
        sound,
        const Duration(milliseconds: 680),
        const Duration(milliseconds: 120),
      );
      await Future.delayed(Duration(milliseconds: 800 * sound.length - 120));
      if (!mounted || epoch != id) return;
      setState(() {
        if (main) q['plays']++;
        if (hint) q['hint'] = true;
        busy = false;
        msg = '';
      });
      if (playing) save();
    } catch (_) {
      if (mounted && epoch == id) {
        setState(() {
          busy = false;
          msg = '播放未完成，可重试';
        });
      }
    }
  }

  Future<void> record() async {
    final id = ++epoch;
    setState(() {
      busy = mic = true;
      msg = '正在准备麦克风…';
    });
    try {
      await startVoice();
      if (!mounted || id != epoch) {
        stopVoice().ignore();
        return;
      }
      for (int i = 3 + nums(q['targets']).length; i > 0 && mic; i--) {
        setState(() => msg = '请唱 · 每音至少半秒 · 剩 $i 秒');
        await Future.delayed(const Duration(seconds: 1));
        if (!mounted || id != epoch) return;
      }
      final data = await stopVoice();
      if (!mounted || id != epoch) return;
      final score = gradeVoice(data, nums(q['targets']), strict: true);
      mic = busy = false;
      if (!score.stable) {
        setState(() => msg = '没有持续半秒的稳定音，可重新唱');
        return;
      }
      q['matched'] = score.matched == nums(q['targets']).length;
      q['feedback'] = score.feedback;
      submit();
    } catch (_) {
      if (mounted && id == epoch) {
        halt();
        setState(() => msg = '麦克风不可用，请检查权限。可退出保留进度，或标记未答。');
      }
    }
  }

  void submit({bool skip = false}) {
    if (done || busy) return;
    if (skip) q['skipped'] = true;
    q['ok'] = hit(q, c);
    msg = '';
    if (exam) {
      next();
    } else {
      setState(() {});
      save();
    }
  }

  Future<void> sync() async {
    final origin = session;
    setState(() => syncStatus = '正在保存本机记录…');
    final ok = await queueReport(prefs, origin);
    if (mounted && identical(origin, session)) {
      setState(() => syncStatus = ok ? '已记到本机，教练可查看逐题结果' : '未写入本机档案，保留报告并等待重试');
    }
  }

  void next() {
    if (index + 1 == items.length) {
      recent.insert(0, session);
      while (recent.length > 16 ||
          (recent.length > 1 && jsonEncode(recent).length > 900000)) {
        recent.removeLast();
      }
      prefs.setString(history, jsonEncode(recent));
      prefs.remove(draft);
      show('report');
      if (session.containsKey('job')) {
        sync();
      }
    } else {
      session['index']++;
      show('run');
      save();
      listen();
    }
  }

  Widget wrap(List<Widget> children) => Wrap(
    spacing: 8,
    runSpacing: 6,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: children,
  );
  Widget title(String s) => Padding(
    padding: const EdgeInsets.only(top: 14, bottom: 7),
    child: Text(
      s,
      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
    ),
  );
  Widget help(String s) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Text(
      s,
      style: const TextStyle(color: StageTheme.textSecondary, height: 1.45),
    ),
  );
  Widget action(String s, VoidCallback? cb) => FilledButton(
    onPressed: cb,
    style: StageTheme.primaryButtonStyle(),
    child: Text(s),
  );
  Widget button(String s, VoidCallback? cb) =>
      OutlinedButton(onPressed: cb, child: Text(s));
  Widget pick(String k, List<String> labels, {int offset = 0}) => wrap([
    for (int i = 0; i < labels.length; i++)
      ChoiceChip(
        showCheckmark: false,
        label: Text(labels[i]),
        selected: c[k] == i + offset,
        onSelected: (_) => change(() => c[k] = i + offset),
      ),
  ]);
  Widget multi(
    String k,
    List<String> labels, {
    int minimum = 2,
    int start = 0,
  }) => wrap([
    for (int i = start; i < labels.length; i++)
      FilterChip(
        label: Text(labels[i]),
        selected: c[k].contains(i),
        onSelected: c[k].contains(i) && c[k].length <= minimum
            ? null
            : (v) => change(() {
                if (v) {
                  c[k].add(i);
                  c[k].sort();
                } else {
                  c[k].remove(i);
                }
              }),
      ),
  ]);
  Widget toggle(String k, String s) => SwitchListTile(
    contentPadding: EdgeInsets.zero,
    dense: true,
    title: Text(s),
    value: c[k],
    onChanged: (v) => change(() => c[k] = v),
  );
  Widget count(Task task) {
    final k = task.name;
    return Row(
      children: [
        Expanded(child: Text(task.label)),
        IconButton(
          tooltip: '减少${task.label}',
          onPressed: tasks[k] > 1 ? () => change(() => tasks[k]--) : null,
          icon: const Icon(Icons.remove),
        ),
        PopupMenuButton<int>(
          onSelected: (v) => change(() => tasks[k] = v),
          itemBuilder: (_) => [
            for (int n in [1, 2, 3, 4, 5, 6, 8, 10, 12, 15, 20, 30, 40, 50])
              PopupMenuItem(value: n, child: Text('$n 题')),
          ],
          child: Padding(
            padding: const EdgeInsets.all(9),
            child: Text(
              '${tasks[k]} 题',
              style: const TextStyle(color: StageTheme.accent),
            ),
          ),
        ),
        IconButton(
          tooltip: '增加${task.label}',
          onPressed: tasks[k] < 50 ? () => change(() => tasks[k]++) : null,
          icon: const Icon(Icons.add),
        ),
      ],
    );
  }

  List<Widget> setup() {
    final line = has(Task.flow) || has(Task.bass);
    final notes = has(Task.note) || has(Task.melody);
    final singing = has(Task.sing) || has(Task.back);
    final keyed =
        notes ||
        singing ||
        line ||
        has(Task.degree) ||
        has(Task.quality) && c['fixed'];
    return [
      if (hasDraft) ...[
        title('有一组尚未完成'),
        help('进度保存在本机。继续原题，或放弃后重新配置。'),
        action('继续上次', () => open(resume: true)),
        TextButton(onPressed: discard, child: const Text('放弃本组，重新配置')),
      ] else ...[
        SegmentedButton<bool>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(value: false, label: Text('练习')),
            ButtonSegment(value: true, label: Text('测试')),
          ],
          selected: {exam},
          onSelectionChanged: (s) => change(() => c['exam'] = s.first),
        ),
        help(exam ? '先独立作答，交卷后统一看答案。退出自动保留进度。' : '每题立即核对，可重听、看提示。设置自动保留。'),
        Row(
          children: [
            Expanded(child: title('练什么')),
            TextButton(
              onPressed: () => change(() {
                final mode = exam;
                final keep = {
                  for (final k in ['hide', 'timer', 'plays']) k: c[k],
                };
                c = clone(
                  fromDaily(widget.plan, level: prefs.getInt('ear.level') ?? 0),
                )..addAll(keep);
                c['exam'] = mode;
              }),
              child: const Text('沿用每日范围'),
            ),
          ],
        ),
        wrap([
          for (final task in Task.values)
            FilterChip(
              label: Text(task.label),
              selected: has(task),
              onSelected: (v) => change(() {
                if (v) {
                  tasks[task.name] = 5;
                } else {
                  tasks.remove(task.name);
                }
              }),
            ),
        ]),
        if (tasks.isEmpty)
          help('请至少选择一项。')
        else ...[
          const SizedBox(height: 10),
          for (final k in tasks.keys) count(Task.values.byName(k)),
          const Divider(),
          if (has(Task.fret)) ...[
            title('两音找位 · 标准调弦'),
            pick('string', ['随机弦', '1 弦', '2 弦', '3 弦', '4 弦', '5 弦', '6 弦']),
            wrap([
              const Text('起音'),
              DropdownButton<int>(
                value: c['start'],
                items: [
                  for (int i = -1; i <= 12; i++)
                    DropdownMenuItem(
                      value: i,
                      child: Text(i < 0 ? '随机品位' : '$i 品'),
                    ),
                ],
                onChanged: (v) => change(() => c['start'] = v),
              ),
              const Text('最远'),
              DropdownButton<int>(
                value: c['reach'],
                items: [
                  for (int i = 1; i <= 12; i++)
                    DropdownMenuItem(value: i, child: Text('$i 品')),
                ],
                onChanged: (v) => change(() => c['reach'] = v),
              ),
            ]),
            title('几次内找到算对'),
            pick('tries', ['1 次', '2 次', '3 次', '4 次', '5 次'], offset: 1),
            toggle('real', '用实琴试音，自己选尝试次数'),
          ],
          if (keyed) ...[
            toggle('randomKey', '随机换调'),
            if (!c['randomKey']) ...[title('主调'), pick('key', keys)],
          ],
          if (notes) ...[
            title('单音与旋律 · 至少两个音'),
            multi('tones', [...sol, '高 1']),
          ],
          if (has(Task.melody)) ...[
            title('旋律长度'),
            pick('length', [for (int n = 2; n <= 8; n++) '$n 音'], offset: 2),
          ],
          if (singing) ...[
            title('视唱与回唱 · 目标音'),
            multi('voice', sol, start: 1, minimum: 1),
            help('需要麦克风，每音唱约 0.6 秒。戴耳机，只在点采音后开启。'),
          ],
          if (has(Task.quality)) ...[
            title('和弦属性 · 至少两种'),
            multi('types', colors),
            toggle('fixed', '以主调的 Do 作固定根音'),
          ],
          if (line) ...[
            title('进行与低音线'),
            pick('source', ['指定进行', '随机四个']),
            if (c['source'] == 0) multi('patterns', patterns, minimum: 1),
          ],
          if (has(Task.degree) || line && c['source'] == 1) ...[
            title('级数范围 · 至少两项'),
            multi('degrees', [for (int i = 1; i <= 7; i++) '$i 级']),
          ],
          if (has(Task.degree) || has(Task.flow))
            toggle('invert', '混入和弦转位，按根音级数答题'),
          if (exam) ...[
            title('每题最多播放（含首播）'),
            pick('plays', ['1 遍', '2 遍', '3 遍', '4 遍'], offset: 1),
          ],
          if (notes || line || has(Task.quality) || has(Task.degree))
            toggle('hide', '先听再显示答题键'),
          toggle('timer', '显示答题用时，不自动交卷'),
        ],
      ],
      if (recent.isNotEmpty) ...[
        const Divider(),
        title('最近记录 · 本机最多 16 组'),
        for (final s in recent)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(
              '${s["date"]}  ·  ${s["retry"] == true
                  ? "错题重练"
                  : s["cfg"]["exam"]
                  ? "测试"
                  : "练习"}',
            ),
            subtitle: Text(
              (s['cfg']['tasks'] as Map).keys
                  .map((k) => Task.values.byName(k).label)
                  .join(' / '),
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              session = s;
              show('report');
            },
          ),
      ],
    ];
  }

  void choose(int v) {
    final a = q['given'] as List;
    msg = '';
    if (t == Task.fret) {
      a.clear();
      if (!c['real']) {
        final row = q;
        q['attempts']++;
        (q['tested'] ??= <int>[]).add(v);
        piano
            .playNote(
              strings[q['string'] - 1] + v,
              const Duration(milliseconds: 480),
            )
            .catchError((Object e) {
              if (mounted && playing && !done && identical(row, q)) {
                setState(() {
                  msg = '试音播放失败，请再试一次';
                  row['attempts']--;
                  (row['tested'] as List).remove(v);
                  if (row['attempts'] == 0) (row['given'] as List).clear();
                });
                save();
              }
            });
      }
    } else if (a.length == q['correct'].length) {
      a.removeLast();
    }
    a.add(v);
    setState(() {});
    save();
  }

  String detail(Data row) {
    final task = kind(row);
    final expected = formatAnswer(task, nums(row['correct']));
    final got = row['skipped'] == true
        ? '未答'
        : task.vocal
        ? row['feedback']
        : formatAnswer(task, nums(row['given']));
    final over =
        task == Task.fret &&
        row['skipped'] != true &&
        row['attempts'] > session['cfg']['tries'];
    final keyLabel =
        session['cfg']['randomKey'] == true &&
            task != Task.fret &&
            task != Task.quality
        ? '${keys[row['key']]} 调 · '
        : '';
    return '$keyLabel${over ? "超过次数限制 · " : ""}作答  $got　·　答案  $expected${task == Task.fret ? "　·　试音 ${row['attempts']} 次" : ""}';
  }

  List<Widget> question() {
    final a = nums(q['given']);
    final fret = t == Task.fret;
    final covered = !fret && c['hide'] == true && q['shown'] != true;
    final options = fret
        ? [for (int i = 0; i <= 12; i++) i]
        : t == Task.quality
        ? nums(c['types'])
        : exam
        ? [
            for (
              int i = 0;
              i < (t == Task.note || t == Task.melody ? 8 : 7);
              i++
            )
              i,
          ]
        : t == Task.degree
        ? nums(c['degrees'])
        : t.line
        ? [0, 1, 2, 3, 4, 5, 6]
        : nums(c['tones']);
    return [
      Row(
        children: [
          Expanded(
            child: Text('${t.label}   ·   ${index + 1} / ${items.length}'),
          ),
          if (c['timer']) Text('${q['time']} 秒'),
        ],
      ),
      const SizedBox(height: 10),
      LinearProgressIndicator(value: (index + (done ? 1 : 0)) / items.length),
      title(q['prompt']),
      if (!fret && t != Task.quality) help('${keys[q['key'] ?? c['key']]} 大调'),
      if (msg.isNotEmpty) help(msg),
      if (done) ...[
        title(
          q['ok']
              ? '答对了'
              : q['skipped'] == true
              ? '已跳过'
              : '再听一次',
        ),
        Text(detail(q)),
        button('回听题目', busy ? null : () => listen(replay: q)),
      ] else ...[
        if (!mic)
          wrap([
            button(
              q['plays'] == 0
                  ? '播放题目'
                  : exam
                  ? '重听 · 剩 ${c["plays"] - q["plays"]} 次'
                  : '重听',
              busy || !canHear ? null : () => listen(),
            ),
            if (!exam && !fret)
              button(
                t.vocal
                    ? '示范'
                    : t == Task.flow || t == Task.degree
                    ? '只听低音'
                    : '慢速分音',
                ready
                    ? () {
                        final groups = [for (final s in q['sound']) nums(s)];
                        listen(
                          hint: true,
                          extra: t.vocal
                              ? [
                                  for (final n in nums(q['targets'])) [n],
                                ]
                              : t == Task.flow || t == Task.degree
                              ? [
                                  for (final g in groups)
                                    if (g.isNotEmpty) [g.first],
                                ]
                              : [
                                  for (final g in groups)
                                    for (final n in g) ...[
                                      [n],
                                      <int>[],
                                    ],
                                ],
                        );
                      }
                    : null,
              ),
          ]),
        if (t.vocal) ...[
          help('准备好后点采音，每个音保持约 0.6 秒。允许跨八度。'),
          if (!mic) action('开始采音', ready ? record : null),
        ] else ...[
          if (fret) ...[
            help(
              c['real'] ? '在实琴上找音，点最后选的品位，再报次数。' : '点品位即试音，最后点选的品位为答案。起音不计次数。',
            ),
            title(
              '${q["string"]} 弦　·　${a.isEmpty ? "待选择" : formatAnswer(t, a)}　·　${q['attempts']} 次',
            ),
          ] else if (a.isNotEmpty) ...[
            wrap([
              Text('已选　${formatAnswer(t, a)}'),
              TextButton(
                onPressed: ready
                    ? () {
                        setState(() => (q['given'] as List).removeLast());
                        save();
                      }
                    : null,
                child: const Text('撤销'),
              ),
            ]),
          ] else
            help('点选后提交，可在提交前修改。'),
          if (covered)
            button(
              '显示答题键',
              ready
                  ? () {
                      setState(() => q['shown'] = true);
                      save();
                    }
                  : null,
            )
          else
            wrap([
              for (final n in options)
                ChoiceChip(
                  showCheckmark: false,
                  selected: a.lastOrNull == n,
                  label: Text(
                    fret
                        ? '$n品'
                        : t == Task.quality
                        ? colors[n]
                        : t == Task.note || t == Task.melody
                        ? (n == 7 ? '高 1' : sol[n])
                        : '${n + 1} 级',
                  ),
                  onSelected: ready ? (_) => choose(n) : null,
                ),
            ]),
          if (fret && c['real']) ...[
            title('实琴尝试次数'),
            wrap([
              for (int n = 1; n <= 6; n++)
                ChoiceChip(
                  label: Text(n == 6 ? '6 次以上' : '$n 次'),
                  selected: q['attempts'] == n,
                  onSelected: ready
                      ? (_) {
                          setState(() => q['attempts'] = n);
                          save();
                        }
                      : null,
                ),
            ]),
          ],
          if (fret) help('在 ${c["tries"]} 次内找到才计对。'),
        ],
        if (!busy && q['plays'] > 0)
          TextButton(
            onPressed: () => submit(skip: true),
            child: const Text('不会，记为未答'),
          ),
      ],
    ];
  }

  Widget footer() {
    if (page == 'setup') {
      return hasDraft
          ? const SizedBox.shrink()
          : action(
              '开始${exam ? "测试" : "练习"} · $total 题',
              total == 0 ? null : () => open(),
            );
    }
    if (page == 'report') return action(assigned ? '返回主页' : '返回设置', back);
    final last = index + 1 == items.length;
    if (done) return action(last ? '查看报告' : '下一题', next);
    if (t.vocal) return const SizedBox.shrink();
    return action(
      exam ? (last ? '提交并交卷' : '确认并继续') : '核对答案',
      ready &&
              q['given'].length == q['correct'].length &&
              (t != Task.fret || q['attempts'] > 0)
          ? () => submit()
          : null,
    );
  }

  List<Widget> report() {
    final rows = List<Data>.from(items);
    final cfg = session['cfg'];
    final older = recent
        .skip(recent.indexOf(session) + 1)
        .where(
          (s) => s['retry'] != true && jsonEncode(s['cfg']) == jsonEncode(cfg),
        )
        .firstOrNull;
    final wrong = rows.where((r) => r['ok'] != true).toList();
    final text = brief(session);
    return [
      title('本组结果'),
      if (session['goal'] != null)
        for (final k in (session['goal'] as Map).keys)
          help(
            '${Task.values.byName(k).label} · 目标答对 ${session['goal'][k]} 题 · ${rows.where((r) => r['type'] == k && r['ok'] == true).length >= session['goal'][k] ? "达标" : "待复测"}',
          ),
      if (syncStatus.isNotEmpty) help(syncStatus),
      if (syncStatus.startsWith('未写入')) button('重试保存', sync),
      SelectableText(text, style: const TextStyle(height: 1.7)),
      const SizedBox(height: 12),
      wrap([
        button('复制报告', () async {
          try {
            await Clipboard.setData(
              ClipboardData(
                text: [
                  text,
                  for (final (i, r) in rows.indexed)
                    '${i + 1}. ${kind(r).label} ${r['prompt']} ${r['ok'] ? "✓" : "×"} ${detail(r)} · 播放 ${r["plays"]} 次${r["hint"] ? " · 提示" : ""}',
                ].join('\n'),
              ),
            );
            if (mounted) setState(() => msg = '报告已复制，可直接粘贴给教练。');
          } catch (_) {
            if (mounted) setState(() => msg = '复制失败，可长按选择报告内容。');
          }
        }),
        if (!assigned && !hasDraft && !session.containsKey('job'))
          button('复用设置', () {
            change(() => c = clone(cfg));
            show('setup');
          }),
      ]),
      if (msg.isNotEmpty) help(msg),
      if (!assigned && !hasDraft && wrong.isNotEmpty)
        button('重练错题 · ${wrong.length}', () {
          final review = clone(cfg)..['exam'] = false;
          final retry = <Data>[];
          for (final row in wrong) {
            final fresh = clone(row)
              ..removeWhere(
                (k, _) => [
                  'ok',
                  'skipped',
                  'feedback',
                  'matched',
                  'shown',
                  'tested',
                ].contains(k),
              );
            fresh.addAll({
              'given': <int>[],
              'plays': 0,
              'attempts': 0,
              'hint': false,
              'time': 0,
            });
            retry.add(fresh);
          }
          c = review;
          session = {
            'cfg': review,
            'items': retry,
            'index': 0,
            'retry': true,
            'date': DateTime.now().toString().substring(0, 16),
          };
          show('run');
          save();
          listen();
        }),
      if (older != null && session['retry'] != true)
        ExpansionTile(
          title: const Text('上次同设置结果'),
          children: [help(brief(older))],
        ),
      title('逐题回看'),
      for (final (i, row) in rows.indexed)
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(
            row['ok'] ? Icons.check_circle : Icons.cancel,
            color: row['ok'] ? StageTheme.correct : StageTheme.wrong,
          ),
          title: Text(
            '${i + 1} · ${kind(row).label}　${row["plays"]} 遍${row["hint"] ? " · 用过提示" : ""}${cfg["timer"] ? " · ${row["time"]} 秒" : ""}',
          ),
          subtitle: Text('${row["prompt"]}\n${detail(row)}'),
          trailing: IconButton(
            tooltip: '回听第 ${i + 1} 题',
            onPressed: busy ? null : () => listen(replay: row),
            icon: const Icon(Icons.volume_up),
          ),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: assigned || page == 'setup',
    onPopInvokedWithResult: (popped, _) {
      if (!popped) back();
    },
    child: Theme(
      data: Theme.of(context).copyWith(
        colorScheme: Theme.of(context).colorScheme.copyWith(
          primary: StageTheme.accent,
          onPrimary: StageTheme.accentText,
          secondaryContainer: StageTheme.accent,
          onSecondaryContainer: StageTheme.accentText,
        ),
      ),
      child: StageScaffold(
        appBar: StageAppBar(
          title: page == 'setup'
              ? '自选练测'
              : page == 'report'
              ? '练测报告'
              : exam
              ? '独立测试'
              : '自选练习',
          leading: IconButton(
            tooltip: '返回',
            onPressed: back,
            icon: const Icon(Icons.arrow_back),
          ),
        ),
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 740),
            child: Column(
              children: [
                Expanded(
                  child: ListView(
                    controller: scroll,
                    padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
                    children: page == 'setup'
                        ? setup()
                        : playing
                        ? question()
                        : report(),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 6, 18, 12),
                  child: footer(),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

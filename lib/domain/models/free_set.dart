import 'dart:convert';
import 'dart:math';
import 'daily_ear.dart';

enum Task {
  fret('两音找位'),
  note('单音'),
  sing('视唱'),
  back('回唱'),
  melody('旋律听写'),
  quality('和弦属性'),
  degree('和弦级数'),
  flow('和弦进行'),
  bass('低音线');

  final String label;
  const Task(this.label);
  bool get vocal => this == sing || this == back;
  bool get line => this == flow || this == bass;
}

const strings = [64, 59, 55, 50, 45, 40];
const colors = ['大三', '小三', '减三', '大七', '小七', '属七', 'sus2', 'sus4', 'add9'];
const stacks = [
  [0, 4, 7],
  [0, 3, 7],
  [0, 3, 6],
  [0, 4, 7, 11],
  [0, 3, 7, 10],
  [0, 4, 7, 10],
  [0, 2, 7],
  [0, 5, 7],
  [0, 4, 7, 14],
];
typedef Data = Map<String, dynamic>;
Data clone(Data d) => jsonDecode(jsonEncode(d));
Data settings(Plan p) => {
  'exam': false,
  'key': p.key,
  'plays': 2,
  'tries': 3,
  'string': 2,
  'reach': 5,
  'real': false,
  'timer': false,
  'hide': false,
  'randomKey': false,
  'length': p.length,
  'source': 1,
  'invert': false,
  'fixed': false,
  'tasks': {'fret': 5},
  'tones': p.tones,
  'voice': (p.vocalTones ?? p.tones).where((i) => i != 0).toList(),
  'degrees': p.degrees,
  'types': p.types,
  'patterns': p.songs,
  'start': -1,
};
Data fromDaily(Plan p, {int level = 0}) {
  final cfg = settings(p);
  if (p.adaptive) {
    final rank = level.clamp(0, levels.length - 1);
    cfg['tones'] = levels[rank];
    cfg['voice'] = levels[rank].where((n) => n != 0).toList();
    cfg['length'] = 3 + rank;
    cfg['randomKey'] = rank == 4;
  }
  cfg['tasks'] = {
    for (final i in p.enabled)
      [
        Task.sing,
        Task.note,
        Task.quality,
        Task.degree,
        Task.melody,
        Task.flow,
        Task.back,
      ][i].name: p.counts[i],
  };
  if (p.enabled.isEmpty) cfg['tasks'] = {'note': 5};
  cfg['source'] = 0;
  cfg['fixed'] = !p.randomRoot;
  return cfg;
}

List<int> nums(dynamic a) => List<int>.from(a);
Task kind(Data q) => Task.values.byName(q['type']);
String formatAnswer(Task t, List<int> a) {
  if (a.isEmpty) return '未答';
  if (t == Task.fret) return '${a.first} 品';
  if (t == Task.quality) return colors[a.first];
  return a.map((i) => i == 7 ? '高1' : '${i + 1}').join(' ');
}

Data makeQuestion(Task t, Data c, Random r) {
  int pick(String k) {
    final xs = nums(c[k]);
    return xs[r.nextInt(xs.length)];
  }

  final key = c['randomKey'] == true ? r.nextInt(12) : c['key'] as int;
  final base = 48 + key;
  int tone(int n) => base + 12 + (n == 7 ? 12 : scale[n]);
  final out = <String, dynamic>{
    'type': t.name,
    'key': key,
    'plays': 0,
    'attempts': 0,
    'given': <int>[],
    'hint': false,
    'time': 0,
  };
  List<int> correct = [];
  List<List<int>> sound = [];
  String prompt = '';
  List<int> chord(int degree) {
    final a = degreeNotes(base, degree);
    if (c['invert'] == true) {
      final shift = r.nextInt(3);
      for (int i = 0; i < shift; i++) {
        a.add(a.removeAt(0) + 12);
      }
    }
    return a;
  }

  switch (t) {
    case Task.fret:
      final s = c['string'] == 0 ? r.nextInt(6) + 1 : c['string'] as int;
      final open = strings[s - 1];
      final first = c['starts'] != null
          ? pick('starts')
          : c['start'] == -1
          ? r.nextInt(13)
          : c['start'] as int;
      final choices = [
        for (int i = 0; i <= 12; i++)
          if (i != first &&
              (i - first).abs() <= c['reach'] &&
              (c['frets'] == null || c['frets'].contains(i)))
            i,
      ];
      final end = choices[r.nextInt(choices.length)];
      out['string'] = s;
      out['first'] = first;
      correct = [end];
      sound = [
        [open + first],
        [open + end],
      ];
      prompt = '起音  $s 弦 $first 品　·　同弦找第二音';
    case Task.note:
    case Task.melody:
      correct = List.generate(
        t == Task.note ? 1 : c['length'],
        (_) => pick('tones'),
      );
      sound = [
        [tone(0)],
        for (final n in correct) [tone(n)],
      ];
      prompt = t == Task.note
          ? '听 Do 后的音，先哼再答'
          : '听 Do 后的 ${correct.length} 个音，按顺序作答';
    case Task.sing:
    case Task.back:
      final n = pick('voice');
      correct = t == Task.sing ? [n] : [for (int i = n; i >= 0; i--) i];
      sound = [
        [tone(0)],
        if (t == Task.back) [tone(n)],
      ];
      out['targets'] = correct.map(tone).toList();
      prompt = t == Task.sing
          ? '听 Do，唱 ${sol[n]}'
          : '听 Do 和起音，从 ${sol[n]} 逐级唱回 Do';
    case Task.quality:
      final n = pick('types');
      final root = c['fixed'] ? base : 43 + r.nextInt(24);
      correct = [n];
      sound = [
        [for (final x in stacks[n]) root + x],
      ];
      prompt = '判断这个和弦的性质';
    case Task.degree:
      correct = [pick('degrees')];
      sound = [degreeNotes(base, 0), chord(correct.first)];
      prompt = '先听主和弦，再判断第二个和弦的级数';
    case Task.flow:
    case Task.bass:
      if (c['source'] == 0) {
        correct = patterns[pick('patterns')]
            .split('')
            .map((v) => int.parse(v) - 1)
            .toList();
      } else {
        for (int i = 0; i < 4; i++) {
          final pool = nums(c['degrees'])..remove(correct.lastOrNull);
          correct.add(pool[r.nextInt(pool.length)]);
        }
      }
      sound = [
        [base + 12],
        [],
        for (final d in correct) t == Task.bass ? [base + scale[d]] : chord(d),
      ];
      prompt =
          '听 Do 后的 ${correct.length} 个${t == Task.flow ? "和弦" : "低音"}，依次选级数';
  }
  return out..addAll({'correct': correct, 'sound': sound, 'prompt': prompt});
}

List<Data> generate(Data cfg, Random rng) {
  final items = <Data>[];
  for (final e in (cfg['tasks'] as Map).entries) {
    final seen = <String>{};
    for (int i = 0; i < e.value; i++) {
      late Data q;
      for (int j = 0; j < 24; j++) {
        q = makeQuestion(Task.values.byName(e.key), cfg, rng);
        if (seen.add(q['sound'].toString())) break;
      }
      items.add(q);
    }
  }
  return items;
}

bool hit(Data q, Data c) =>
    q['skipped'] != true &&
    (kind(q).vocal
        ? q['matched'] == true
        : nums(q['given']).join(',') == nums(q['correct']).join(',') &&
              (kind(q) != Task.fret || q['attempts'] <= c['tries']));
int positions(Data q) {
  final a = nums(q['given']), b = nums(q['correct']);
  return q['skipped'] == true
      ? 0
      : [
          for (int i = 0; i < min(a.length, b.length); i++)
            if (a[i] == b[i]) i,
        ].length;
}

String brief(Data set) {
  final c = set['cfg'];
  final rows = List<Data>.from(set['items']);
  final parts = <String>[
    '${set['date']}  ·  ${set['retry'] == true
        ? '错题重练'
        : c['exam']
        ? '测试'
        : '练习'}  ·  ${c['randomKey'] == true ? '随机' : keys[c['key']]} 调（找位、随机根音除外）',
  ];
  for (final t in Task.values) {
    final group = rows.where((q) => kind(q) == t).toList();
    if (group.isEmpty) continue;
    final a = group.where((q) => q['ok'] == true).length;
    final assisted = group.where((q) => q['hint'] == true).length;
    final repeat = group.where((q) => q['plays'] > 1).length;
    final info = <String>['${t.label}  $a/${group.length}'];
    if (t.line || t == Task.melody) {
      final p = group.fold<int>(0, (n, q) => n + positions(q)),
          total = group.fold<int>(
            0,
            (n, q) => n + (q['correct'] as List).length,
          );
      info.add(t == Task.flow ? '和弦位置 $p/$total' : '单个音 $p/$total');
    }
    if (t == Task.fret) {
      final over = group
          .where(
            (q) =>
                q['skipped'] != true &&
                q['attempts'] > c['tries'] &&
                nums(q['given']).first == nums(q['correct']).first,
          )
          .length;
      if (over > 0) info.add('找对但超次 $over 题');
      info.add(
        '${c["tries"]} 次内 · ${c["real"] ? "自报" : "屏幕"}试音 ${group.map((q) => q["attempts"]).join("/")}',
      );
    }
    if (t == Task.note || t == Task.degree || t == Task.quality) {
      final errors = <String, int>{};
      for (final row in group.where(
        (r) => r['skipped'] != true && !r['ok'] && !r['hint'],
      )) {
        final label =
            '${formatAnswer(t, nums(row['correct']))} 听成 ${formatAnswer(t, nums(row['given']))}';
        errors[label] = (errors[label] ?? 0) + 1;
      }
      if (errors.isNotEmpty) {
        final frequent = errors.keys.reduce(
          (a, b) => errors[a]! >= errors[b]! ? a : b,
        );
        info.add('$frequent ×${errors[frequent]}');
      }
    }
    if (assisted == group.length) {
      info.add('全部使用提示');
    } else if (assisted > 0) {
      info.add(
        '未提示 ${group.where((q) => q["hint"] != true && q["ok"] == true).length}/${group.length - assisted}，提示 $assisted 题',
      );
    }
    if (c['timer'] == true) {
      info.add(
        '答题 ${group.fold<int>(0, (sum, q) => sum + (q['time'] as int))} 秒',
      );
    }
    if (repeat > 0) info.add('重听 $repeat 题');
    if (c['exam'] == true && repeat > 0) {
      info.add(
        '一遍答对 ${group.where((r) => r['plays'] == 1 && r['ok'] == true).length} 题',
      );
    }
    parts.add(info.join('  ·  '));
  }
  final skip = rows.where((q) => q['skipped'] == true).length;
  if (skip > 0) parts.add('未答 $skip 题，计入总题数');
  return parts.join('\n');
}

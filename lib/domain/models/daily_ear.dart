import 'dart:math';
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../enums/chord_degree.dart';
import '../enums/chord_quality.dart';

enum Drill {
  sing('视唱', '先听 Do，再唱目标。唱完再核对。', 5),
  note('单音', '先响 Do，再响目标音。哼出来，再选唱名。', 10),
  quality('和弦属性', '听一个和弦，判断它的性质。', 10),
  degree('和弦级数', '先听主和弦，再判断第二个和弦的级数。', 5),
  melody('旋律听写', '先听 Do，再哼旋律。依次点选，最后一个音自动提交。', 3),
  progression('和弦进行', '先听主音定位，短暂停顿后听整组和弦。', 3),
  returning('回唱', '先听 Do 和起音。从起音逐级往下唱到 Do。', 5);

  bool get vocal => this == Drill.sing || this == Drill.returning;
  final String label, tip;
  final int count;
  const Drill(this.label, this.tip, this.count);
}

const scale = [0, 2, 4, 5, 7, 9, 11];
const sol = ['1 Do', '2 Re', '3 Mi', '4 Fa', '5 Sol', '6 La', '7 Si'];
const keys = ['C', 'C#', 'D', 'Eb', 'E', 'F', 'F#', 'G', 'Ab', 'A', 'Bb', 'B'];
const patterns = [
  '1564',
  '1645',
  '1451',
  '4536',
  '6251',
  '2515',
  '4536251',
  '15634145',
];
const qualities = ['大三', '小三', '减三'];
List<int> triad(int root, int quality) => [
  for (final x in ChordQuality.values[quality].offsets) root + x,
];
List<int> degreeNotes(int root, int d) => [
  for (final x in ChordDegree.values[d].majorKeyOffsets) root + x,
];

const dailyMinutes = [3, 5, 5, 3, 4];
const levels = [
  [0, 1, 2],
  [0, 1, 2, 4],
  [0, 1, 2, 3, 4],
  [0, 1, 2, 3, 4, 5, 6],
  [0, 1, 2, 3, 4, 5, 6],
];

class Plan {
  bool adaptive = false, hidden = false, showStart = true;
  int length = 3;
  bool timed = true, singleTimer = false;
  List<int> enabled = [6, 0, 1, 2, 4];
  List<int> minutes = [5, 5, 3, 3, 4, 4, 3];
  List<int> counts = [for (final d in Drill.values) d.count];
  List<int>? vocalTones;

  List<int> tones = [0, 1, 2],
      types = [0, 1],
      degrees = [0, 3, 4, 5],
      songs = [0, 1, 2, 3];
  int key = 0;
  bool randomRoot = true, finishWithChords = false;
  Map<String, dynamic> get json => {
    'timed': timed,
    'singleTimer': singleTimer,
    'enabled': enabled,
    'minutes': minutes,
    'counts': counts,
    'vocals': ?vocalTones,
    'adaptive': adaptive,
    'hidden': hidden,
    'showStart': showStart,
    'length': length,
    'tones': tones,
    'types': types,
    'degrees': degrees,
    'songs': songs,
    'key': key,
    'random': randomRoot,
    'finish': finishWithChords,
  };
  void restore(Map m) {
    final updated = m.containsKey('timed');
    timed = m['timed'] ?? true;
    singleTimer = m['singleTimer'] ?? false;
    enabled = List<int>.from(m['enabled'] ?? [6, 0, 1, 2, 4]);
    minutes = List<int>.from(m['minutes'] ?? [5, 5, 3, 3, 4, 4, 3]);
    counts = List<int>.from(
      m['counts'] ?? [for (final d in Drill.values) d.count],
    );
    vocalTones = m['vocals'] == null ? null : List<int>.from(m['vocals']);
    adaptive = updated && m['adaptive'] == true;
    hidden = updated && m['hidden'] == true;
    showStart = m['showStart'] ?? true;
    length = m['length'] ?? 3;
    tones = List<int>.from(m['tones']);
    types = List<int>.from(m['types']);
    degrees = List<int>.from(m['degrees']);
    songs = List<int>.from(m['songs']);
    key = m['key'];
    randomRoot = m['random'];
    finishWithChords = m['finish'];
  }
}

class DrillItem {
  final Drill drill;
  final int root;
  final List<int> answer;
  DrillItem(this.drill, this.root, this.answer);
  String get key => '${drill.index}:$root:${answer.join(",")}';
  factory DrillItem.parse(String s) {
    final p = s.split(':');
    return DrillItem(
      Drill.values[int.parse(p[0])],
      int.parse(p[1]),
      p[2].split(',').map(int.parse).toList(),
    );
  }
  static DrillItem next(Drill d, Plan p, Random r) {
    int pick(List<int> options) => options[r.nextInt(options.length)];
    final root = d == Drill.quality && p.randomRoot
        ? 48 + r.nextInt(12)
        : 48 + p.key;
    return DrillItem(d, root, switch (d) {
      Drill.quality => [pick(p.types)],
      Drill.degree => [pick(p.degrees)],
      Drill.returning => [pick(p.tones.where((x) => x != 0).toList())],
      Drill.melody => List.generate(p.length, (_) => pick(p.tones)),
      Drill.progression => [pick(p.songs)],
      _ => [pick(p.tones)],
    });
  }

  List<List<int>> get target => switch (drill) {
    Drill.returning => [
      for (int i = answer.first; i >= 0; i--) [root + 12 + scale[i]],
    ],
    Drill.quality => [triad(root, answer.first)],
    Drill.degree => [degreeNotes(root, answer.first)],
    Drill.progression => [
      for (final c in patterns[answer.first].split(''))
        degreeNotes(root, int.parse(c) - 1),
    ],
    _ => [
      for (final a in answer) [root + 12 + scale[a]],
    ],
  };
  List<List<int>> get sound => switch (drill) {
    Drill.sing => [
      [root + 12],
    ],
    Drill.returning => [
      [root + 12],
      target.first,
    ],
    Drill.quality => target,
    Drill.degree => [degreeNotes(root, 0), ...target],
    _ => [
      [root + 12],
      ...target,
    ],
  };
  String get name => switch (drill) {
    Drill.quality => keys[root % 12] + qualities[answer.first],
    Drill.degree =>
      '${answer.first + 1} 级 · ${ChordDegree.values[answer.first].label}',
    Drill.progression => patterns[answer.first],
    _ => answer.map((i) => sol[i]).join('  '),
  };
}

class EarLog {
  static const slot = 'ear.history.1';
  final SharedPreferences prefs;
  final List<Map<String, dynamic>> rows;
  EarLog(this.prefs)
    : rows = (jsonDecode(prefs.getString(slot) ?? '[]') as List)
          .cast<Map<String, dynamic>>()
          .toList();
  Future<bool> add(
    DrillItem item,
    bool correct,
    bool hint,
    int ms, {
    List<int>? chosen,
    int? level,
    bool mic = false,
  }) {
    rows.add({
      'q': item.key,
      'level': ?level,
      if (mic) 'mic': true,
      if (chosen != null) 'picked': List<int>.of(chosen),
      'ok': correct,
      'h': hint,
      'ms': ms,
      'day': DateTime.now().toIso8601String().substring(0, 10),
    });
    if (rows.length > 3000) rows.removeRange(0, rows.length - 3000);
    return prefs.setString(slot, jsonEncode(rows));
  }

  int get level => prefs.getInt('ear.level') ?? 0;
  Map<String, List<bool>> get practiceDays {
    final days = <String, List<bool>>{};
    for (final row in rows) {
      if (row['level'] == level &&
          row['h'] == false &&
          DrillItem.parse(row['q']).drill == Drill.note) {
        (days[row['day']] ??= []).add(row['ok']);
      }
    }
    return days;
  }

  int get streak {
    int n = 0;
    for (final day in practiceDays.values.toList().reversed) {
      if (day.length < 20 ||
          day.where((x) => x).length * 100 < 85 * day.length) {
        break;
      }
      n++;
    }
    return n;
  }

  void promote() {
    if (level < levels.length - 1 && streak >= 3) {
      prefs.setInt('ear.level', level + 1);
    }
  }

  List<int> get confusedPair {
    final counts = <String, int>{};
    for (final row in rows.reversed.take(500)) {
      if (row['h'] == true || row['ok'] == true || row['picked'] == null) {
        continue;
      }
      final q = DrillItem.parse(row['q']);
      if (q.drill != Drill.note) continue;
      final pair = [q.answer.first, row['picked'][0] as int]..sort();
      counts.update(pair.join(','), (n) => n + 1, ifAbsent: () => 1);
    }
    if (counts.isEmpty) return [1, 2];
    return counts.entries
        .reduce((a, b) => a.value >= b.value ? a : b)
        .key
        .split(',')
        .map(int.parse)
        .toList();
  }

  List<DrillItem> get weak {
    final score = <String, int>{};
    for (final a in rows) {
      final k = a['q'] as String;
      if (a['h'] == true && a['ok'] == true) continue;
      score[k] = max(0, (score[k] ?? 0) + (a['ok'] == true ? -1 : 1));
    }
    final items = score.keys.where((k) => score[k]! > 0).toList()
      ..sort((a, b) => score[b]!.compareTo(score[a]!));
    return items.map(DrillItem.parse).toList();
  }
}

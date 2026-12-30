import 'dart:convert';
import 'dart:math';
import 'package:ear_train/domain/models/daily_ear.dart';
import 'package:ear_train/domain/models/free_set.dart';
import 'package:ear_train/ui/screens/free_set_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'qa8_acceptance_test.dart' show PianoSpy;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('daily settings carried into mixed generation and bass pitches', () {
    final p = Plan()
      ..key = 4
      ..tones = [1, 3, 5]
      ..vocalTones = [2, 4]
      ..degrees = [1, 4]
      ..songs = [0, 2]
      ..types = [0, 2]
      ..length = 6
      ..randomRoot = false
      ..enabled = [1, 3, 4, 5]
      ..counts = [1, 2, 3, 4, 5, 6, 7];
    final c = fromDaily(p);
    expect(c['tasks'], {'note': 2, 'degree': 4, 'melody': 5, 'flow': 6});
    expect(c['key'], 4);
    expect(c['tones'], [1, 3, 5]);
    expect(c['voice'], [2, 4]);
    expect(c['degrees'], [1, 4]);
    expect(c['patterns'], [0, 2]);
    expect(c['length'], 6);
    expect(c['fixed'], true);
    expect(c['source'], 0);
    final rng = Random(4);
    for (var i = 0; i < 30; i++) {
      final bass = makeQuestion(Task.bass, c, rng);
      final notes = nums(bass['correct']);
      final sound = (bass['sound'] as List).map(nums).toList();
      expect(sound.first, [64]);
      expect(sound[1], isEmpty);
      for (var j = 0; j < notes.length; j++) {
        expect(sound[j + 2], [52 + scale[notes[j]]]);
      }
      final melody = makeQuestion(Task.melody, c, rng);
      expect(nums(melody['correct']).length, 6);
      expect(nums(melody['correct']).every(p.tones.contains), true);
    }
  });

  test('adaptive daily levels transfer tones, length and random key', () {
    final p = Plan()..adaptive = true;
    for (var level = 0; level < levels.length; level++) {
      final c = fromDaily(p, level: level);
      expect(c['tones'], levels[level]);
      expect(c['voice'], levels[level].where((n) => n != 0).toList());
      expect(c['length'], 3 + level);
      expect(c['randomKey'], level == 4);
      if (level == 4) {
        final rng = Random(42);
        final seen = <int>{};
        for (var i = 0; i < 100; i++) {
          seen.add(makeQuestion(Task.note, c, rng)['key']);
        }
        expect(seen.length, greaterThan(1));
      }
    }
  });

  testWidgets('mixed degree, flow, bass and melody preserve each position in report', (w) async {
    w.view.physicalSize = const Size(390, 820);
    w.view.devicePixelRatio = 1;
    addTearDown(() { w.view.resetPhysicalSize(); w.view.resetDevicePixelRatio(); });
    final prefs = await SharedPreferences.getInstance();
    final cfg = fromDaily(Plan())
      ..['tasks'] = {'degree': 1, 'flow': 1, 'bass': 1, 'melody': 1}
      ..['patterns'] = [0]
      ..['length'] = 3
      ..['invert'] = true;
    await prefs.setString('free.settings.1', jsonEncode(cfg));
    final spy = PianoSpy();
    await w.pumpWidget(MaterialApp(home: FreeSetScreen(Plan(), prefs, createEngine: () => spy)));
    await w.pumpAndSettle();
    Future<void> tap(String s) async {
      final f = find.text(s).first;
      await w.ensureVisible(f);
      await w.pumpAndSettle();
      await w.tap(f);
      await w.pumpAndSettle();
    }
    Future<void> waitForAudio() async {
      await w.pump(const Duration(seconds: 12));
      await w.pumpAndSettle();
    }
    await tap('开始练习 · 4 题');
    await waitForAudio();
    for (var i = 0; i < 4; i++) {
      final draft = jsonDecode(prefs.getString('free.draft.1')!);
      final row = draft['items'][i];
      final answer = List<int>.from(row['correct']);
      if (row['type'] == 'flow') {
        await tap('只听低音');
        await waitForAudio();
        expect(spy.calls.last.every((g) => g.length == 1), true);
      }
      for (final n in answer) {
        await tap(row['type'] == 'melody' ? sol[n] : '${n + 1} 级');
      }
      await tap('核对答案');
      expect(find.text('答对了'), findsOneWidget);
      await tap(i == 3 ? '查看报告' : '下一题');
      if (i < 3) await waitForAudio();
    }
    final rows = jsonDecode(prefs.getString('free.log.1')!)[0]['items'];
    expect(rows.map((r) => r['type']).toList(), ['degree', 'flow', 'bass', 'melody']);
    expect(rows.every((r) => r['ok'] == true), true);
    for (final row in rows) {
      expect(row['given'], row['correct']);
    }
    expect(rows[1]['hint'], true);
    expect(w.takeException(), isNull);
    await w.pumpWidget(const SizedBox());
  });

  testWidgets('one wrong chord position reports three of four', (w) async {
    final prefs = await SharedPreferences.getInstance();
    final cfg = settings(Plan())
      ..['tasks'] = {'flow': 1}
      ..['source'] = 0
      ..['patterns'] = [0];
    await prefs.setString('free.settings.1', jsonEncode(cfg));
    await w.pumpWidget(MaterialApp(home: FreeSetScreen(Plan(), prefs, createEngine: PianoSpy.new)));
    await w.pumpAndSettle();
    await w.tap(find.text('开始练习 · 1 题'));
    await w.pump();
    await w.pump(const Duration(seconds: 12));
    await w.pumpAndSettle();
    for (final n in [2, 5, 6, 4]) {
      await w.tap(find.text('$n 级'));
      await w.pump();
    }
    await w.tap(find.text('核对答案'));
    await w.pump();
    expect(find.text('再听一次'), findsOneWidget);
    await w.tap(find.text('查看报告'));
    await w.pump();
    final report = w.widget<SelectableText>(find.byType(SelectableText).first).data!;
    expect(report, contains('和弦位置 3/4'));
    await w.pumpWidget(const SizedBox());
  });
}

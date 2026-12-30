import 'dart:convert';
import 'dart:math';
import 'package:ear_train/domain/models/daily_ear.dart';
import 'package:ear_train/domain/models/free_set.dart';
import 'package:ear_train/domain/models/voice_score.dart';
import 'package:ear_train/ui/screens/free_set_screen.dart';
import 'package:ear_train/ui/screens/ear_studio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'qa8_acceptance_test.dart' show tone, PianoSpy;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));
  test('three of five within limit, an over-limit hit and a skipped item', () {
    final cfg = settings(Plan())..['exam'] = true;
    final session = <String, dynamic>{
      'cfg': cfg,
      'items': generate(cfg, Random(15)),
      'date': 'demo',
    };
    final rows = session['items'] as List<Data>;
    for (final (i, q) in rows.indexed) {
      q['attempts'] = [1, 3, 4, 0, 2][i];
      q['given'] = i == 3 ? <int>[] : q['correct'];
      q['skipped'] = i == 3;
      q['ok'] = hit(q, cfg);
    }
    expect(brief(session), contains('3/5'));
    expect(brief(session), contains('找对但超次 1 题'));
    expect(brief(session), contains('未答 1 题'));
  });
  test('strict singing, noise and wrong notes', () {
    for (final ms in [0, 100, 160, 200, 420, 500, 600, 900]) {
      final result = gradeVoice(
        [...tone(69, ms / 1000), ...List.filled(16000, 0.0)],
        [69],
        strict: true,
      );
      expect(result.matched, ms >= 500 ? 1 : 0);
    }
    expect(gradeVoice(tone(65, .65), [69], strict: true).matched, 0);
    expect(
      gradeVoice(
        [...tone(64, .7), ...tone(62, .7), ...tone(60, .7)],
        [64, 62, 60],
        strict: true,
      ).matched,
      3,
    );
  });
  test('all types and voicings, frets and partial credit', () {
    final c = clone(settings(Plan()))
      ..['tasks'] = {for (final t in Task.values) t.name: 10}
      ..['invert'] = true
      ..['string'] = 0;
    final rng = Random(12);
    for (int k = 0; k < 12; k++) {
      c['key'] = k;
      c['source'] = k % 2;
      final rows = generate(c, rng);
      expect(rows.length, 90);
      for (final row in rows) {
        final a = nums(row['correct']);
        row['given'] = a;
        row['matched'] = true;
        expect(hit(row, c), true);
        if (kind(row) == Task.fret) {
          expect((a.first - row['first']).abs(), inInclusiveRange(1, 5));
          expect(row['sound'].last.first, strings[row['string'] - 1] + a.first);
          row['attempts'] = 4;
          expect(hit(row, c), false);
        }
        if (kind(row).line) {
          row['given'] = a.sublist(1)..insert(0, -1);
          expect(positions(row), a.length - 1);
          expect(hit(row, c), false);
        }
      }
    }
  });
  testWidgets(
    'mobile daily entry, test resume, limit, no leakage, report and retry',
    (w) async {
      w.view.physicalSize = const Size(360, 740);
      w.view.devicePixelRatio = 1;
      addTearDown(() {
        w.view.resetPhysicalSize();
        w.view.resetDevicePixelRatio();
      });
      final prefs = await SharedPreferences.getInstance();
      final spy = PianoSpy();
      final cfg = settings(Plan())..['tasks'] = {'fret': 1, 'note': 1};
      await prefs.setString('free.settings.1', jsonEncode(cfg));
      await w.pumpWidget(
        MaterialApp(home: EarStudio(daily: true, createEngine: () => spy)),
      );
      await w.pumpAndSettle();
      Future<void> tap(String label) async {
        final f = find.text(label).first;
        await w.ensureVisible(f);
        await w.pumpAndSettle();
        await w.tap(f);
        await w.pumpAndSettle();
      }

      Future<void> wait() async {
        await w.pump(const Duration(seconds: 4));
        await w.pumpAndSettle();
      }

      await tap('自选练测');
      await tap('测试');
      await tap('开始测试 · 2 题');
      await wait();
      await tap('重听 · 剩 1 次');
      await wait();
      await tap('2品');
      await w.tap(find.byTooltip('返回'));
      await w.pumpAndSettle();
      await tap('继续上次');
      expect(find.text('重听 · 剩 0 次'), findsOneWidget);
      expect(find.text('核对答案'), findsNothing);
      await tap('确认并继续');
      await wait();
      expect(find.textContaining('答案  '), findsNothing);
      await tap('高 1');
      await tap('提交并交卷');
      expect(find.text('本组结果'), findsOneWidget);
      expect(prefs.containsKey('free.draft.1'), false);
      final rows = jsonDecode(prefs.getString('free.log.1')!)[0]['items'];
      expect(rows[0]['attempts'], 1);
      expect(rows[0]['plays'], 2);
      expect(rows[1]['ok'], false);
      await w.ensureVisible(find.textContaining('重练错题').first);
      await w.pumpAndSettle();
      await w.tap(find.textContaining('重练错题').first);
      await w.pumpAndSettle();
      await wait();
      expect(find.text('自选练习'), findsOneWidget);
      expect(w.takeException(), isNull);
      await w.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'single submission, real guitar, replay after grading and settings reuse',
    (w) async {
      final prefs = await SharedPreferences.getInstance();
      final cfg = settings(Plan())
        ..['tasks'] = {'fret': 1}
        ..['real'] = true;
      await prefs.setString('free.settings.1', jsonEncode(cfg));
      final spy = PianoSpy();
      await w.pumpWidget(
        MaterialApp(
          home: FreeSetScreen(Plan(), prefs, createEngine: () => spy),
        ),
      );
      await w.pumpAndSettle();
      Future<void> tap(String s) async {
        await w.ensureVisible(find.text(s).first);
        await w.pumpAndSettle();
        await w.tap(find.text(s).first);
        await w.pumpAndSettle();
      }

      await tap('开始练习 · 1 题');
      await w.pump(const Duration(seconds: 3));
      await w.pumpAndSettle();
      final f = spy.calls.first.last.first - 59;
      await tap('$f品');
      await tap('3 次');
      await tap('核对答案');
      expect(find.text('答对了'), findsOneWidget);
      await tap('查看报告');
      await tap('复用设置');
      expect(find.text('开始练习 · 1 题'), findsOneWidget);
      await w.pumpWidget(const SizedBox());
    },
  );
}

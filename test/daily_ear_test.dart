import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ear_train/app.dart';
import 'package:ear_train/domain/models/daily_ear.dart';
import 'package:ear_train/core/audio/soundfont_engine.dart';
import 'package:ear_train/ui/screens/ear_studio.dart';
import 'package:ear_train/ui/screens/groove.dart';
import 'package:ear_train/domain/models/key.dart';

class Spy extends SoundFontEngine {
  final calls = <List<List<int>>>[];
  @override
  Future<void> playChordSequence(
    List<List<int>> c,
    Duration d,
    Duration g,
  ) async {
    calls.add(c);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));
  test('piano 88 keys, sequences, rests and pulse', () async {
    final bank = await SoundFontEngine.bank();
    expect(bank.length, 88 * 48000);
    for (int i = 21; i <= 108; i++) {
      final x = SoundFontEngine.render(
        bank,
        [
          [i],
        ],
        const Duration(milliseconds: 400),
        Duration.zero,
      );
      expect(x.any((s) => s.abs() > 1000), true);
      expect(x.last, 0);
    }
    final x = SoundFontEngine.render(
      bank,
      [
        [48, 52, 55],
        [],
        [60],
      ],
      const Duration(milliseconds: 500),
      Duration.zero,
    );
    expect(x.sublist(12000, 24000).every((s) => s == 0), true);
    expect(
      pianoPulse(bank, 120, grooves.first.sublist(1), [
        true,
        true,
        true,
      ]).length,
      44 + 8 * 48000,
    );
  });
  test(
    'custom groups, keys, different roots, chord types, progression order',
    () {
      final p = Plan()
        ..tones = [1, 3]
        ..types = [0, 1]
        ..songs = [4, 6]
        ..degrees = [1, 4];
      final r = Random(4);
      final roots = <int>{};
      for (int i = 0; i < 200; i++) {
        p.key = i % 12;
        for (final d in Drill.values) {
          final q = DrillItem.next(d, p, r);
          expect(DrillItem.parse(q.key).name, q.name);
          expect(
            q.sound.expand((x) => x).every((n) => n >= 21 && n <= 108),
            true,
          );
          if (d == Drill.quality) {
            roots.add(q.root);
            expect(q.answer.first, lessThan(2));
          }
          if (d == Drill.degree) expect(p.degrees, contains(q.answer.first));
          if (d == Drill.progression) {
            expect(p.songs, contains(q.answer.first));
            expect(q.target.length, patterns[q.answer.first].length);
          }
          if (d == Drill.melody) expect(q.answer.every(p.tones.contains), true);
        }
      }
      expect(roots.length, 12);
    },
  );
  test('mistakes persist, hints cannot clear them', () async {
    final p = await SharedPreferences.getInstance();
    final log = EarLog(p);
    final q = DrillItem(Drill.quality, 54, [1]);
    await log.add(q, false, false, 1200);
    await log.add(q, true, true, 1440);
    expect(EarLog(p).weak.single.key, q.key);
    await log.add(q, true, false, 800);
    expect(EarLog(p).weak, isEmpty);
  });
  Future<void> tap(WidgetTester t, String label) async {
    final target = find.text(label).first;
    await t.ensureVisible(target);
    await t.pumpAndSettle();
    await t.tap(target);
    await t.pumpAndSettle();
  }

  testWidgets('daily 5 stages, pause, feedback, hints, summary', (t) async {
    final spy = Spy();
    await t.pumpWidget(
      MaterialApp(home: EarStudio(daily: true, createEngine: () => spy)),
    );
    await t.pumpAndSettle();
    await tap(t, '开始练习');
    await t.pump(const Duration(seconds: 2));
    await t.tap(find.byTooltip('暂停'));
    await t.pump();
    await t.pump(const Duration(minutes: 4));
    expect(find.text('继续训练'), findsOneWidget);
    await tap(t, '继续训练');
    await t.pump(const Duration(seconds: 3));
    await tap(t, '示范回唱');
    await tap(t, '唱准了');
    await tap(t, '提前换段');
    await t.pump(const Duration(seconds: 2));
    await tap(t, '留白 4 秒后核对');
    await t.pump(const Duration(seconds: 4));
    await tap(t, '唱准了');
    await tap(t, '提前换段');
    await t.pump(const Duration(seconds: 3));
    await tap(t, '1 Do');
    await tap(t, '提前换段');
    await t.pump(const Duration(seconds: 2));
    final target = spy.calls.last.single;
    await tap(t, '拆开听');
    expect(spy.calls.last.length, 4);
    await tap(t, target[1] - target[0] == 3 ? '大三' : '小三');
    expect(spy.calls.last.length, 2);
    expect(spy.calls.last.first.first, target.first);
    expect(spy.calls.last.last, target);
    await tap(t, '提前换段');
    await t.pump(const Duration(seconds: 6));
    for (int i = 0; i < 3; i++) {
      await tap(t, '1 Do');
    }
    await tap(t, '结束并查看报告');
    expect(find.text('本次训练'), findsOneWidget);
    expect(EarLog(await SharedPreferences.getInstance()).rows.length, 5);
    await t.scrollUntilVisible(
      find.text('练错题'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tap(t, '练错题');
    expect(find.textContaining('错题强化'), findsOneWidget);
    await t.pump(const Duration(seconds: 8));
    await t.pumpWidget(const SizedBox());
  });
  testWidgets('studio progression, settings and report', (t) async {
    final spy = Spy();
    await t.pumpWidget(MaterialApp(home: EarStudio(createEngine: () => spy)));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.text('和弦进行'), 200,
        scrollable: find.byType(Scrollable).first);
    await tap(t, '和弦进行');
    await t.pump(const Duration(seconds: 7));
    await tap(t, '只听低音');
    expect(spy.calls.last.every((c) => c.length == 1), true);
    await tap(t, '1564');
    await tap(t, '对照我的选择与答案');
    await tap(t, '结束并查看报告');
    await tap(t, '返回专项');
    await t.scrollUntilVisible(find.text('训练报告'), 200,
        scrollable: find.byType(Scrollable).first);
    await tap(t, '训练报告');
    expect(find.textContaining('最近 3000'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });
  testWidgets('desktop all keys, rotate, nested exit, home', (t) async {
    t.view.physicalSize = const Size(980, 640);
    t.view.devicePixelRatio = 1;
    await t.pumpWidget(const ProviderScope(child: EarTrainApp()));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(
      find.text('指板音阶'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tap(t, '指板音阶');
    for (final k in MusicalKey.allMajorKeys) {
      final chip = find.widgetWithText(ChoiceChip, k.shortName);
      await t.ensureVisible(chip);
      await t.pumpAndSettle();
      await t.tap(chip);
      await t.pumpAndSettle();
      expect(find.text('${k.shortName} Major'), findsOneWidget);
    }
    await tap(t, '找音训练');
    expect(find.textContaining('B Major · 0-12 品'), findsOneWidget);
    await tap(t, '开始训练');
    expect(find.text('找出所有 B'), findsOneWidget);
    await t.tap(find.byTooltip('返回指板').first);
    await t.pumpAndSettle();
    expect(find.text('B Major'), findsOneWidget);
    await t.tap(find.byTooltip('恢复竖屏'));
    await t.pumpAndSettle();
    expect(find.byTooltip('横屏查看'), findsOneWidget);
    await t.tap(find.byTooltip('返回首页'));
    await t.pumpAndSettle();
    expect(find.text('主页'), findsOneWidget);
  });

  testWidgets('daily manual stage switch and timeout without scoring', (
    t,
  ) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(
      'ear.plan.1',
      '{"tones":[0,2],"types":[0,1],"degrees":[0,4],"songs":[0,6],"key":11,"random":false,"finish":true}',
    );
    t.view.physicalSize = const Size(375, 740);
    t.view.devicePixelRatio = 1;
    final spy = Spy();
    await t.pumpWidget(
      MaterialApp(home: EarStudio(daily: true, createEngine: () => spy)),
    );
    await t.pumpAndSettle();
    await tap(t, '开始练习');
    for (int i = 0; i < 4; i++) {
      await tap(t, '提前换段');
    }
    expect(find.textContaining('旋律听写'), findsWidgets);
    await t.pump(const Duration(minutes: 4));
    await t.pumpAndSettle();
    expect(find.text('本次训练'), findsOneWidget);
    expect(EarLog(p).rows, isEmpty);
    await t.pumpWidget(const SizedBox());
  });
  testWidgets('phone home, training config, change mode, exit and restore', (
    t,
  ) async {
    t.view.physicalSize = const Size(390, 820);
    t.view.devicePixelRatio = 1;
    await t.pumpWidget(const ProviderScope(child: EarTrainApp()));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(
      find.text('听音训练'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tap(t, '听音训练');
    await tap(t, '和弦练习');
    await tap(t, '和弦属性');
    await tap(t, '开始练习');
    await t.tap(find.byTooltip('退出训练'));
    await t.pumpAndSettle();
    expect(find.text('听音训练'), findsWidgets);
    await t.tap(find.byTooltip('返回首页'));
    await t.pumpAndSettle();
    expect(find.text('主页'), findsOneWidget);
  });
}

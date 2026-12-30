import 'dart:convert';
import 'package:ear_train/domain/models/daily_ear.dart';
import 'package:ear_train/ui/screens/ear_studio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'qa8_acceptance_test.dart' show PianoSpy;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('legacy configuration migration preserves practice ranges and turns off new defaults', () {
    final p = Plan()..restore({
      'tones': [1, 3], 'types': [0, 2], 'degrees': [1, 4],
      'songs': [2, 5], 'key': 7, 'random': false, 'finish': true,
      'adaptive': true, 'hidden': true, 'showStart': false, 'length': 8,
    });
    expect(p.tones, [1, 3]);
    expect(p.types, [0, 2]);
    expect(p.degrees, [1, 4]);
    expect(p.songs, [2, 5]);
    expect(p.key, 7);
    expect(p.randomRoot, false);
    expect(p.length, 8);
    expect(p.showStart, false);
    expect(p.hidden, false);
    expect(p.adaptive, false);
    expect(p.timed, true);
    expect(p.counts, Drill.values.map((d) => d.count).toList());
    final saved = Plan()..restore(p.json);
    expect(saved.tones, [1, 3]);
    expect(saved.key, 7);
  });

  testWidgets('selection, untimed one question, saved settings and back to setup on narrow screen', (t) async {
    t.view.physicalSize = const Size(375, 740);
    t.view.devicePixelRatio = 1;
    final prefs = await SharedPreferences.getInstance();
    final plan = Plan()..counts[Drill.note.index] = 1;
    await prefs.setString('ear.plan.1', jsonEncode(plan.json));
    final spy = PianoSpy();
    await t.pumpWidget(MaterialApp(home: EarStudio(daily: true, createEngine: () => spy)));
    await t.pumpAndSettle();
    expect(find.text('开始练习'), findsOneWidget);
    expect(spy.calls, isEmpty);
    await t.tap(find.byType(Switch).first);
    await t.pump();
    expect(find.text('按题数练'), findsOneWidget);
    await t.scrollUntilVisible(find.text('清空选择'), 250, scrollable: find.byType(Scrollable).first);
    await t.tap(find.text('清空选择'));
    await t.pump();
    final button = t.widget<FilledButton>(find.widgetWithText(FilledButton, '开始练习'));
    expect(button.onPressed, isNull);
    final checkbox = find.byWidgetPredicate((w) => w is Checkbox && w.semanticLabel == '练单音');
    await t.ensureVisible(checkbox);
    await t.tap(checkbox);
    await t.pump();
    expect(find.textContaining('1 项'), findsOneWidget);
    final persisted = jsonDecode(prefs.getString('ear.plan.1')!);
    expect(persisted['timed'], false);
    expect(persisted['enabled'], [Drill.note.index]);
    await t.tap(find.text('开始练习'));
    await t.pump();
    await t.pump(const Duration(seconds: 3));
    expect(find.textContaining('单音   ·'), findsOneWidget);
    await t.pump(const Duration(minutes: 10));
    expect(find.textContaining('单音   ·'), findsOneWidget);
    await t.tap(find.byTooltip('返回'));
    await t.pump();
    expect(find.text('按题数练'), findsOneWidget);
    await t.tap(find.text('开始练习'));
    await t.pump();
    await t.pump(const Duration(seconds: 3));
    await t.tap(find.text('1 Do'));
    await t.pump();
    expect(find.text('查看本次报告'), findsOneWidget);
    await t.tap(find.text('查看本次报告'));
    await t.pump();
    expect(find.text('本次训练'), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    t.view.resetPhysicalSize();
    t.view.resetDevicePixelRatio();
  });

  testWidgets('daily edit note, key, melody length and chord types persist', (t) async {
    t.view.physicalSize = const Size(390, 820);
    t.view.devicePixelRatio = 1;
    final spy = PianoSpy();
    await t.pumpWidget(MaterialApp(home: EarStudio(daily: true, createEngine: () => spy)));
    await t.pumpAndSettle();
    Future<void> choose(String text) async {
      final f = find.text(text).first;
      await t.ensureVisible(f);
      await t.pumpAndSettle();
      await t.tap(f);
      await t.pumpAndSettle();
    }
    await choose('单音');
    await choose('4 Fa');
    await choose('E');
    await choose('完成');
    await choose('旋律听写');
    await choose('6 音');
    await choose('完成');
    await choose('和弦属性');
    await choose('减三');
    await choose('完成');
    final prefs = await SharedPreferences.getInstance();
    final saved = jsonDecode(prefs.getString('ear.plan.1')!);
    expect(saved['tones'], contains(3));
    expect(saved['key'], 4);
    expect(saved['length'], 6);
    expect(saved['types'], contains(2));
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(MaterialApp(home: EarStudio(daily: true, createEngine: () => spy)));
    await t.pumpAndSettle();
    expect(find.textContaining('E 调'), findsWidgets);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    t.view.resetPhysicalSize();
    t.view.resetDevicePixelRatio();
  });
}

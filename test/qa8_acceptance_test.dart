import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:ear_train/core/audio/soundfont_engine.dart';
import 'package:ear_train/domain/models/daily_ear.dart';
import 'package:ear_train/domain/models/voice_score.dart';
import 'package:ear_train/ui/screens/ear_studio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class PianoSpy extends SoundFontEngine {
  final calls = <List<List<int>>>[];
  @override
  Future<void> playChordSequence(List<List<int>> notes, Duration duration, Duration gap) async {
    calls.add(notes.map((n) => List<int>.of(n)).toList());
  }
}

List<double> tone(int midi, double seconds) {
  final hz = 440 * pow(2, (midi - 69) / 12);
  return List.generate((16000 * seconds).round(), (i) => .3 * sin(2 * pi * hz * i / 16000));
}

Map<String, dynamic> row(String day, bool ok, {bool hint = false, bool daily = true}) => {
  'q': DrillItem(Drill.note, 48, [1]).key,
  'day': day, 'ok': ok, 'h': hint, 'ms': 1000,
  if (daily) 'level': 0,
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('three to eight notes and returning sequence', () {
    final random = Random(7);
    for (var length = 3; length <= 8; length++) {
      final plan = Plan()..length = length;
      for (var i = 0; i < 30; i++) {
        final melody = DrillItem.next(Drill.melody, plan, random);
        expect(melody.answer.length, length);
        expect(melody.target.length, length);
        expect(melody.answer.every(plan.tones.contains), isTrue);
      }
      final back = DrillItem.next(Drill.returning, plan, random);
      expect(back.answer.single, greaterThan(0));
      expect(back.target.last.single, back.root + 12);
      expect(back.sound.length, 2);
    }
  });

  test('promotion requires three qualifying training days at current level', () async {
    final prefs = await SharedPreferences.getInstance();
    Future<EarLog> logFor(List<Map<String, dynamic>> rows) async {
      await prefs.setString(EarLog.slot, jsonEncode(rows));
      await prefs.setInt('ear.level', 0);
      return EarLog(prefs);
    }
    List<Map<String, dynamic>> day(String date, int good, int total, {bool hint = false, bool daily = true}) =>
      List.generate(total, (i) => row(date, i < good, hint: hint, daily: daily));
    final a = day('2026-12-20', 17, 20);
    final b = day('2026-12-21', 17, 20);
    var log = await logFor([...a, ...b, ...day('2026-12-22', 16, 20)]);
    expect(log.streak, 0);
    log.promote();
    expect(log.level, 0);
    log = await logFor([...a, ...b, ...day('2026-12-22', 17, 19)]);
    log.promote();
    expect(log.level, 0);
    log = await logFor([...a, ...b, ...day('2026-12-22', 17, 20, hint: true)]);
    log.promote();
    expect(log.level, 0);
    log = await logFor([...a, ...b, ...day('2026-12-22', 17, 20, daily: false)]);
    log.promote();
    expect(log.level, 0);
    log = await logFor([...a, ...b, ...day('2026-12-22', 17, 20)]);
    expect(log.streak, 3);
    log.promote();
    expect(log.level, 1);
  });

  test('voice scorer handles generated 16 kHz signals and silence', () {
    expect(gradeVoice(List.filled(16000, 0), [60]).stable, isFalse);
    final correct = gradeVoice(tone(60, .7), [60]);
    expect(correct.stable, isTrue);
    expect(correct.matched, 1);
    expect(gradeVoice(tone(72, .7), [60]).matched, 1);
    expect(gradeVoice(tone(62, .7), [60]).matched, 0);
    final sequence = [...tone(64, .7), ...tone(62, .7), ...tone(60, .7)];
    expect(gradeVoice(sequence, [64, 62, 60]).matched, 3);
    expect(gradeVoice(sequence, [60, 62, 64]).matched, lessThan(3));
  });

  testWidgets('twenty minutes timed stages, pause, resume and no answer scoring', (t) async {
    final spy = PianoSpy();
    await t.pumpWidget(MaterialApp(home: EarStudio(daily: true, createEngine: () => spy)));
    await t.pumpAndSettle();
    expect(find.text('开始练习'), findsOneWidget);
    expect(spy.calls, isEmpty);
    await t.tap(find.text('开始练习'));
    await t.pump();
    expect(find.textContaining('回唱   ·'), findsOneWidget);
    expect(find.text('3:00'), findsOneWidget);
    await t.pump(const Duration(seconds: 2));
    await t.tap(find.byTooltip('暂停'));
    await t.pump();
    await t.pump(const Duration(minutes: 6));
    expect(find.text('继续训练'), findsOneWidget);
    await t.tap(find.text('继续训练'));
    await t.pump();
    await t.pump(const Duration(seconds: 178));
    expect(find.textContaining('视唱   ·'), findsOneWidget);
    expect(find.text('5:00'), findsOneWidget);
    await t.pump(const Duration(minutes: 5));
    expect(find.textContaining('单音   ·'), findsOneWidget);
    expect(find.text('5:00'), findsOneWidget);
    await t.pump(const Duration(minutes: 5));
    expect(find.textContaining('和弦属性   ·'), findsOneWidget);
    expect(find.text('3:00'), findsOneWidget);
    await t.pump(const Duration(minutes: 3));
    expect(find.textContaining('旋律听写   ·'), findsOneWidget);
    expect(find.text('4:00'), findsOneWidget);
    await t.pump(const Duration(minutes: 4));
    expect(find.text('本次训练'), findsOneWidget);
    expect(EarLog(await SharedPreferences.getInstance()).rows, isEmpty);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('options are visible by default, hidden only when configured', (t) async {
    final spy = PianoSpy();
    await t.pumpWidget(MaterialApp(home: EarStudio(createEngine: () => spy)));
    await t.pumpAndSettle();
    await t.tap(find.text('单音').first);
    await t.pump();
    await t.pump(const Duration(seconds: 3));
    expect(find.text('1 Do'), findsOneWidget);
    expect(find.text('显示选项'), findsNothing);
    expect(find.byType(TextField), findsNothing);
    await t.tap(find.byTooltip('返回'));
    await t.pump();
    await t.tap(find.byTooltip('单音设置'));
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('先隐藏选项'));
    await t.tap(find.text('先隐藏选项'));
    await t.pump();
    await t.tap(find.text('完成'));
    await t.pumpAndSettle();
    await t.tap(find.text('单音').first);
    await t.pump();
    await t.pump(const Duration(seconds: 3));
    expect(find.text('显示选项'), findsOneWidget);
    expect(find.text('1 Do'), findsNothing);
    expect(find.byType(TextField), findsNothing);
    await t.tap(find.text('显示选项'));
    await t.pump();
    expect(find.text('1 Do'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('microphone grading uses simulated PCM and stores result', (t) async {
    final spy = PianoSpy();
    var samples = Int32List(0);
    final methods = <String>[];
    const channel = MethodChannel('ear/voice');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      methods.add(call.method);
      return call.method == 'stop' ? samples : null;
    });
    addTearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null));
    await t.pumpWidget(MaterialApp(home: EarStudio(createEngine: () => spy)));
    await t.pumpAndSettle();
    await t.tap(find.text('视唱').first);
    await t.pump();
    await t.pump(const Duration(seconds: 2));
    final target = t.widget<Text>(find.textContaining('目标  ')).data!;
    final index = sol.indexWhere(target.contains);
    expect(index, greaterThanOrEqualTo(0));
    final midi = spy.calls.last.first.single + scale[index];
    samples = Int32List.fromList(tone(midi, .7).map((x) => (x * 32768).round()).toList());
    await t.tap(find.text('麦克风判分'));
    await t.pump();
    expect(find.text('结束采音'), findsOneWidget);
    await t.tap(find.text('结束采音'));
    await t.pump();
    expect(find.textContaining('麦克风判分  '), findsOneWidget);
    final rows = EarLog(await SharedPreferences.getInstance()).rows;
    expect(rows.single['ok'], true);
    expect(rows.single['mic'], true);
    expect(methods, containsAllInOrder(['start', 'stop']));
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 8));
  });
}

import 'package:ear_train/ui/screens/practice_sheet.dart';
import 'package:ear_train/core/audio/soundfont_engine.dart';
import 'dart:math';
import 'package:ear_train/domain/models/ear_phrase.dart';
import 'package:ear_train/ui/screens/song_lab.dart';
import 'package:ear_train/core/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AudioSpy extends SoundFontEngine {
  @override
  Future<void> playSequence(
    List<int> midiNotes,
    Duration noteDuration,
    Duration gapBetween,
  ) async {
    notes = [
      for (final n in midiNotes) [n],
    ];
  }

  List<List<int>> notes = [];
  @override
  bool get isLoaded => true;
  @override
  Future<void> playChordSequence(
    List<List<int>> chords,
    Duration duration,
    Duration gap,
  ) async {
    notes = chords;
  }
}

void main() {
  test('所有谱的指法与发声音高', () {
    for (final entry in PracticeSheet.shapes.entries) {
      for (int i = 0; i < 6; i++) {
        final f = entry.value[i];
        final hand = FingerTab.left[entry.key]![i];
        expect(
          'x0'.contains(f) ? f == hand : '1234'.contains(hand),
          true,
          reason: entry.key,
        );
      }
      for (int i = 0; i < 8; i++) {
        expect(
          PracticeSheet.pitches(entry.key),
          contains(FingerTab.midi(entry.key, i)),
        );
      }
    }
    expect(List.generate(8, (i) => FingerTab.midi('Bm', i)), [
      47,
      59,
      62,
      59,
      66,
      59,
      62,
      59,
    ]);
  });
  testWidgets('六线谱逐音和四小节', (t) async {
    final spy = AudioSpy();
    await t.pumpWidget(
      MaterialApp(
        home: FingerTab(chords: const ['G', 'Bm', 'C', 'D'], audio: spy),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.text('2  Bm'));
    await t.pumpAndSettle();
    await t.tap(find.text('a'));
    await t.pumpAndSettle();
    expect(spy.notes, [
      [66],
    ]);
    expect(find.textContaining('1 弦 2 品'), findsOneWidget);
    await t.ensureVisible(find.text('听完整四小节'));
    await t.tap(find.text('听完整四小节'));
    await t.pumpAndSettle();
    expect(spy.notes.length, 32);
  });
  testWidgets('练习谱按法、16 拍示范、自填保存', (t) async {
    SharedPreferences.setMockInitialValues({});
    final audio = AudioSpy();
    await t.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: PracticeSheet(createEngine: () => audio),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.text('Bm'));
    await t.pumpAndSettle();
    await t.tap(find.text('听选中和弦'));
    await t.pumpAndSettle();
    expect(audio.notes.single, [47, 54, 59, 62, 66]);
    await t.tap(find.text('听四小节'));
    await t.pumpAndSettle();
    expect(audio.notes.length, 16);
    expect(audio.notes[4], PracticeSheet.pitches('Bm'));
    await t.tap(find.text('自填四小节'));
    await t.pumpAndSettle();
    await t.tap(find.text('保存'));
    await t.pumpAndSettle();
    expect(
      (await SharedPreferences.getInstance()).getStringList(
        'practiceSheet.bars',
      ),
      ['G', 'Bm', 'C', 'D'],
    );
  });
  testWidgets('播放、输入、核对、保存与跟弹', (t) async {
    SharedPreferences.setMockInitialValues({});
    final audio = AudioSpy();
    await t.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: SongLab(createEngine: () => audio),
      ),
    );
    await t.pumpAndSettle();
    Future<void> tap(String text) async {
      await t.ensureVisible(find.text(text));
      await t.tap(find.text(text));
      await t.pumpAndSettle();
    }

    await tap('四个和弦');
    await tap('播放题目');
    expect(audio.notes.length, 4);
    final q = EarPhrase(false, []);
    for (final chord in audio.notes) {
      final button = find.widgetWithText(
        OutlinedButton,
        q.label(EarPhrase.intervals.indexOf(chord.first - 48) + 1, 0),
      );
      await t.ensureVisible(button);
      await t.tap(button);
      await t.pumpAndSettle();
    }
    await tap('核对答案');
    expect(
      (await SharedPreferences.getInstance()).getStringList('songLab.false'),
      ['1', '1'],
    );
    await tap('跟弹三轮');
    expect(audio.notes.length, 12);
    await tap('下一题');
    expect(find.text('播放题目'), findsOneWidget);
  });
  test('旋律范围、低音和换调', () {
    final r = Random(1);
    for (int i = 0; i < 100; i++) {
      final m = EarPhrase.next(true, r);
      expect(m.degrees.length, 4);
      expect(m.degrees.every((n) => n >= 1 && n <= 5), isTrue);
      final c = EarPhrase.next(false, r);
      expect(c.sound(3, 1), [47, 50, 54]);
      for (final d in c.degrees) {
        expect(c.sound(d, 0, bass: true).single, c.sound(d, 0).first);
        expect(c.sound(d, 1), c.sound(d, 0).map((v) => v - 5).toList());
      }
    }
  });
  testWidgets('两种模式的统计互相独立', (t) async {
    SharedPreferences.setMockInitialValues({
      'songLab.true': ['3', '5'],
      'songLab.false': ['1', '4'],
    });
    await t.pumpWidget(
      MaterialApp(theme: AppTheme.darkTheme, home: const SongLab()),
    );
    await t.pumpAndSettle();
    expect(find.textContaining('3 / 5'), findsOneWidget);
    await t.tap(find.text('四个和弦'));
    await t.pumpAndSettle();
    await t.tap(find.text('G 调'));
    await t.pumpAndSettle();
    expect(find.text('3 · Bm'), findsOneWidget);
    expect(find.textContaining('1 / 4'), findsOneWidget);
  });
}

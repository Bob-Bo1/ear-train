import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:ear_train/ui/screens/groove.dart';

void main() {
  test('BPM, four bars and isolated tracks', () {
    for (final pattern in grooves) {
      final parts = pattern.sublist(1);
      for (int t = 0; t < 3; t++) {
        final wave = drumWav(120, parts, [t == 0, t == 1, t == 2]);
        expect(wave.length, 44 + 22050 * 8 * 2);
        expect(wave.skip(44).any((x) => x != 0), true);
      }
      expect(
        drumWav(120, parts, [
          false,
          false,
          false,
        ]).skip(44).every((x) => x == 0),
        true,
      );
    }
  });

  testWidgets('鼓组默认，切换钢琴，重新进入恢复鼓组', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Builder(builder: (context) => Scaffold(
        body: TextButton(
          onPressed: () => Navigator.push(context, MaterialPageRoute<void>(
            builder: (_) => const Groove(),
          )),
          child: const Text('进入节奏'),
        ),
      )),
    ));
    Future<void> enter() async {
      await tester.tap(find.text('进入节奏'));
      await tester.pumpAndSettle();
    }
    ChoiceChip chip(String label) => tester.widget<ChoiceChip>(
      find.widgetWithText(ChoiceChip, label),
    );
    void drumSelected() {
      expect(chip('鼓组').selected, isTrue);
      expect(chip('钢琴').selected, isFalse);
      for (final label in ['底鼓', '军鼓', '踩镲']) {
        expect(find.widgetWithText(TextButton, label), findsOneWidget);
      }
    }

    await enter();
    drumSelected();
    await tester.tap(find.widgetWithText(ChoiceChip, '钢琴'));
    await tester.pumpAndSettle();
    expect(chip('鼓组').selected, isFalse);
    expect(chip('钢琴').selected, isTrue);
    for (final label in ['低音', '中音', '高音']) {
      expect(find.widgetWithText(TextButton, label), findsOneWidget);
    }
    await tester.pageBack();
    await tester.pumpAndSettle();
    await enter();
    drumSelected();
    await tester.pumpWidget(const SizedBox());
  });
}

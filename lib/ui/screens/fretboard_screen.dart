import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/app_router.dart';
import '../../data/providers/fretboard_provider.dart';
import '../../domain/models/fretboard_note.dart';
import '../../domain/models/guitar_string.dart';
import '../../domain/models/key.dart' show MusicalKey;
import '../theme/stage_theme.dart';
import '../utils/page_orientation.dart';

class FretboardScreen extends ConsumerStatefulWidget {
  const FretboardScreen({super.key});

  @override
  ConsumerState<FretboardScreen> createState() => _FretboardScreenState();
}

class _FretboardScreenState extends ConsumerState<FretboardScreen> {
  bool _lockedLandscape = false;
  bool _portrait = false;

  @override
  void dispose() {
    PageOrientation.portrait();
    super.dispose();
  }

  Future<void> _enterLandscape() async {
    setState(() {
      _portrait = false;
      _lockedLandscape = true;
    });
    await PageOrientation.landscape();
  }

  Future<void> _restorePortrait() async {
    setState(() {
      _portrait = true;
      _lockedLandscape = false;
    });
    await PageOrientation.portrait();
  }

  void _goHome() {
    PageOrientation.portrait();
    context.go(AppRouter.home);
  }

  @override
  Widget build(BuildContext context) {
    final keyIndex = ref.watch(selectedKeyIndexProvider);
    final currentKey = ref.watch(currentKeyProvider);
    final fretboard = ref.watch(fretboardNotesProvider);
    final isLandscape =
        MediaQuery.sizeOf(context).width > MediaQuery.sizeOf(context).height;

    if ((isLandscape && !_portrait) || _lockedLandscape) {
      return StageScaffold(
        appBar: StageAppBar(
          title: '指板音阶',
          leading: IconButton(
            tooltip: '返回首页',
            icon: const Icon(Icons.arrow_back),
            onPressed: _goHome,
          ),
          actions: [
            IconButton(
              tooltip: '恢复竖屏',
              icon: const Icon(Icons.stay_current_portrait),
              onPressed: _restorePortrait,
            ),
          ],
        ),
        child: _LandscapeFretboard(
          keyIndex: keyIndex,
          currentKey: currentKey,
          fretboard: fretboard,
          ref: ref,
        ),
      );
    }

    return StageScaffold(
      appBar: StageAppBar(
        title: '指板音阶',
        leading: IconButton(
          tooltip: '返回首页',
          icon: const Icon(Icons.home_outlined),
          onPressed: _goHome,
        ),
        actions: [
          IconButton(
            tooltip: '横屏查看',
            icon: const Icon(Icons.stay_current_landscape_rounded),
            onPressed: _enterLandscape,
          ),
        ],
      ),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
        children: [
          _Header(currentKey: currentKey),
          const SizedBox(height: 16),
          _KeySelector(selectedIndex: keyIndex, ref: ref),
          const SizedBox(height: 16),
          _FretboardDeck(fretboard: fretboard, compact: false),
          const SizedBox(height: 16),
          const _StartFindNoteTrainingCard(),
          const SizedBox(height: 16),
          const _LegendCard(),
        ],
      ),
    );
  }
}

class _LandscapeFretboard extends StatelessWidget {
  final int keyIndex;
  final MusicalKey currentKey;
  final List<List<FretboardNote>> fretboard;
  final WidgetRef ref;

  const _LandscapeFretboard({
    required this.keyIndex,
    required this.currentKey,
    required this.fretboard,
    required this.ref,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
          child: Row(
            children: [
              SizedBox(
                width: 220,
                child: _LandscapeSidePanel(
                  keyIndex: keyIndex,
                  currentKey: currentKey,
                  ref: ref,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: _FretboardDeck(fretboard: fretboard, compact: true),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _LandscapeSidePanel extends StatelessWidget {
  final int keyIndex;
  final MusicalKey currentKey;
  final WidgetRef ref;

  const _LandscapeSidePanel({
    required this.keyIndex,
    required this.currentKey,
    required this.ref,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      decoration: const BoxDecoration(color: StageTheme.panel),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '指板音阶',
              style: TextStyle(
                color: StageTheme.textPrimary,
                fontSize: 20,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 22),
            Text(
              '${currentKey.shortName} Major',
              style: const TextStyle(
                color: StageTheme.textPrimary,
                fontSize: 25,
                height: 1.05,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              '0-12 品完整展开',
              style: TextStyle(color: StageTheme.textSecondary, fontSize: 13),
            ),
            const SizedBox(height: 18),
            _KeySelector(selectedIndex: keyIndex, ref: ref),
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: () => context.push(AppRouter.fretboardTraining),
              icon: const Icon(Icons.my_location_rounded),
              label: const Text('找音训练'),
              style: StageTheme.primaryButtonStyle(height: 48),
            ),
            const SizedBox(height: 28),
            const Text(
              '点击调名切换音阶',
              style: TextStyle(
                color: StageTheme.textMuted,
                fontSize: 12,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  final MusicalKey currentKey;

  const _Header({required this.currentKey});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${currentKey.shortName} Major',
          style: const TextStyle(
            color: StageTheme.textPrimary,
            fontSize: 27,
            height: 1.1,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 5),
        const Text(
          '根音高亮，音阶像舞台灯位一样展开',
          style: TextStyle(color: StageTheme.textSecondary, fontSize: 13),
        ),
      ],
    );
  }
}

class _KeySelector extends StatelessWidget {
  final int selectedIndex;
  final WidgetRef ref;

  const _KeySelector({required this.selectedIndex, required this.ref});

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 5,
      runSpacing: 4,
      children: List.generate(MusicalKey.allMajorKeys.length, (index) {
        final key = MusicalKey.allMajorKeys[index];
        final selected = selectedIndex == index;
        return ChoiceChip(
          label: Text(key.shortName),
          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          visualDensity: VisualDensity.compact,
          padding: EdgeInsets.zero,
          selected: selected,
          showCheckmark: false,
          selectedColor: StageTheme.accent,
          backgroundColor: StageTheme.panelSoft,
          side: BorderSide(
            color: selected ? StageTheme.accent : StageTheme.line,
          ),
          labelStyle: TextStyle(
            color: selected ? StageTheme.accentText : StageTheme.textPrimary,
            fontSize: 13,
            fontWeight: FontWeight.w800,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          onSelected: (_) {
            ref.read(selectedKeyIndexProvider.notifier).state = index;
          },
        );
      }),
    );
  }
}

class _FretboardDeck extends StatelessWidget {
  final List<List<FretboardNote>> fretboard;
  final bool compact;

  const _FretboardDeck({required this.fretboard, required this.compact});

  @override
  Widget build(BuildContext context) {
    final strings = GuitarString.standardTuning.reversed.toList();

    return LayoutBuilder(
      builder: (context, constraints) {
        final canvasWidth = compact
            ? math.max(500.0, constraints.maxWidth - 28)
            : 520.0;
        final canvasHeight = compact
            ? math.max(238.0, constraints.maxHeight - 28)
            : 340.0;
        final spec = _FretboardSpec(
          width: canvasWidth,
          height: canvasHeight,
          compact: compact,
        );

        return Container(
          padding: EdgeInsets.all(compact ? 12 : 14),
          decoration: StageTheme.panelDecoration(radius: compact ? 18 : 18),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SizedBox(
              width: canvasWidth,
              height: canvasHeight,
              child: Stack(
                children: [
                  CustomPaint(
                    size: Size(canvasWidth, canvasHeight),
                    painter: _FretboardPainter(spec),
                  ),
                  for (var fret = 0; fret <= 12; fret++)
                    for (
                      var stringIndex = 0;
                      stringIndex < strings.length;
                      stringIndex++
                    )
                      _FretNoteDot(
                        spec: spec,
                        fret: fret,
                        stringIndex: stringIndex,
                        note: fretboard[fret].firstWhere(
                          (n) =>
                              n.position.guitarString == strings[stringIndex],
                        ),
                      ),
                  for (var fret = 0; fret <= 12; fret++)
                    Positioned(
                      left: spec.xForFret(fret) - 5,
                      bottom: 0,
                      child: Text(
                        fret == 0 ? '0' : '$fret',
                        style: TextStyle(
                          color: StageTheme.textMuted,
                          fontSize: compact ? 10 : 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  for (
                    var stringIndex = 0;
                    stringIndex < strings.length;
                    stringIndex++
                  )
                    Positioned(
                      left: 0,
                      top: spec.yForString(stringIndex) - 7,
                      child: Text(
                        '${strings[stringIndex].number}弦',
                        style: TextStyle(
                          color: StageTheme.textSecondary,
                          fontSize: compact ? 10 : 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _FretNoteDot extends StatelessWidget {
  final _FretboardSpec spec;
  final int fret;
  final int stringIndex;
  final FretboardNote note;

  const _FretNoteDot({
    required this.spec,
    required this.fret,
    required this.stringIndex,
    required this.note,
  });

  @override
  Widget build(BuildContext context) {
    final x = spec.xForFret(fret);
    final y = spec.yForString(stringIndex);
    final active = note.isInKey;
    final root = note.isRoot;
    final dotSize = spec.compact ? 25.0 : 28.0;

    return Positioned(
      left: x - dotSize / 2,
      top: y - dotSize / 2,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        width: dotSize,
        height: dotSize,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: root
              ? StageTheme.accent
              : active
              ? StageTheme.panelSoft
              : const Color(0xFF13131D),
          border: Border.all(
            color: root
                ? StageTheme.accent
                : active
                ? StageTheme.line
                : const Color(0xFF222233),
          ),
          boxShadow: root
              ? const [
                  BoxShadow(
                    color: StageTheme.accentSoft,
                    blurRadius: 14,
                    spreadRadius: 1,
                  ),
                ]
              : null,
        ),
        child: Text(
          note.note.name,
          maxLines: 1,
          style: TextStyle(
            color: root
                ? StageTheme.accentText
                : active
                ? StageTheme.textPrimary
                : StageTheme.textMuted,
            fontSize: spec.compact ? 10 : 11,
            fontWeight: root ? FontWeight.w900 : FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _FretboardSpec {
  final double width;
  final double height;
  final bool compact;

  const _FretboardSpec({
    required this.width,
    required this.height,
    required this.compact,
  });

  double get leftPad => compact ? 52 : 34;
  double get rightPad => compact ? 22 : 28;
  double get topPad => compact ? 42 : 56;
  double get bottomPad => compact ? 32 : 40;
  double get fretGap => (width - leftPad - rightPad) / 12;
  double get stringGap => (height - topPad - bottomPad) / 5;

  double xForFret(int fret) => leftPad + fret * fretGap;
  double yForString(int stringIndex) => topPad + stringIndex * stringGap;
}

class _FretboardPainter extends CustomPainter {
  final _FretboardSpec spec;

  const _FretboardPainter(this.spec);

  @override
  void paint(Canvas canvas, Size size) {
    final stringPaint = Paint()
      ..color = StageTheme.line
      ..strokeWidth = 2;
    final fretPaint = Paint()
      ..color = const Color(0xFF27273A)
      ..strokeWidth = 1;
    final nutPaint = Paint()
      ..color = StageTheme.line
      ..strokeWidth = 4;

    for (var stringIndex = 0; stringIndex < 6; stringIndex++) {
      final y = spec.yForString(stringIndex);
      canvas.drawLine(
        Offset(spec.leftPad, y),
        Offset(spec.xForFret(12), y),
        stringPaint..strokeWidth = 1.2 + stringIndex * 0.22,
      );
    }

    for (var fret = 0; fret <= 12; fret++) {
      final x = spec.xForFret(fret);
      canvas.drawLine(
        Offset(x, spec.topPad - 24),
        Offset(x, spec.yForString(5) + 24),
        fret == 0 ? nutPaint : fretPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _FretboardPainter oldDelegate) {
    return oldDelegate.spec != spec;
  }
}

class _StartFindNoteTrainingCard extends StatelessWidget {
  const _StartFindNoteTrainingCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: StageTheme.panelDecoration(radius: 16),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: StageTheme.accentSoft,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.my_location_rounded,
              color: StageTheme.accent,
              size: 23,
            ),
          ),
          const SizedBox(width: 14),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '开始找音训练',
                  style: TextStyle(
                    color: StageTheme.textPrimary,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: 3),
                Text(
                  '看音名，在指板上点出所有位置',
                  style: TextStyle(
                    color: StageTheme.textSecondary,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          FilledButton(
            onPressed: () => context.push(AppRouter.fretboardTraining),
            style: FilledButton.styleFrom(
              backgroundColor: StageTheme.accent,
              foregroundColor: StageTheme.accentText,
              minimumSize: const Size(86, 42),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: const Text('开始'),
          ),
        ],
      ),
    );
  }
}

class _LegendCard extends StatelessWidget {
  const _LegendCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: StageTheme.panelDecoration(
        radius: 16,
        color: StageTheme.panelDeep,
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '显示：音名 / 级数 / 根音',
            style: TextStyle(
              color: StageTheme.textPrimary,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          SizedBox(height: 6),
          Text(
            '下一步可做成横向可拖动指板。',
            style: TextStyle(color: StageTheme.textSecondary, fontSize: 13),
          ),
        ],
      ),
    );
  }
}

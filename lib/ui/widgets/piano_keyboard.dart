import 'package:flutter/material.dart';
import '../../core/audio/midi_utils.dart';

class PianoKeyboard extends StatelessWidget {
  final int lowestMidi;
  final int highestMidi;
  final int? selectedMidi;
  final Set<int>? highlightedMidi;
  final void Function(int midiNote)? onKeyTap;
  final bool enabled;
  final double height;
  final PianoKeyboardAppearance appearance;
  final double keyWidth;
  final double blackKeyVisualWidth;

  static const double whiteKeyWidth = 44;
  static const double whiteKeyHeight = 180;
  static const double blackKeyWidth = 26;
  static const double blackKeyHeight = 110;

  PianoKeyboard({
    super.key,
    required this.lowestMidi,
    required this.highestMidi,
    this.selectedMidi,
    this.highlightedMidi,
    this.onKeyTap,
    this.enabled = true,
    this.height = 180,
    this.appearance = const PianoKeyboardAppearance.studio(),
    this.keyWidth = whiteKeyWidth,
    this.blackKeyVisualWidth = blackKeyWidth,
  });

  late final double _whiteKeyHeight = height;
  late final double _blackKeyHeight =
      height * (blackKeyHeight / whiteKeyHeight);

  @override
  Widget build(BuildContext context) {
    final whiteKeys = <int>[];
    for (int midi = lowestMidi; midi <= highestMidi; midi++) {
      if (!MidiUtils.isBlackKey(midi)) {
        whiteKeys.add(midi);
      }
    }

    final totalWidth =
        whiteKeys.length * keyWidth + whiteKeys.length * appearance.whiteKeyGap;

    final keyHeight = _whiteKeyHeight;

    return SizedBox(
      height: keyHeight + 4,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SizedBox(
          width: totalWidth,
          height: keyHeight + 4,
          child: Stack(
            children: [
              _buildWhiteKeys(whiteKeys, keyHeight),
              _buildBlackKeys(whiteKeys, keyHeight),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildWhiteKeys(List<int> whiteKeys, double keyHeight) {
    return Row(
      children: [
        for (int i = 0; i < whiteKeys.length; i++)
          _WhiteKey(
            midi: whiteKeys[i],
            isSelected: whiteKeys[i] == selectedMidi,
            width: keyWidth,
            height: keyHeight,
            enabled: enabled,
            appearance: appearance,
            onTap: onKeyTap,
          ),
      ],
    );
  }

  Widget _buildBlackKeys(List<int> whiteKeys, double keyHeight) {
    final keys = <Widget>[];
    final bkHeight = _blackKeyHeight;
    for (int i = 0; i < whiteKeys.length; i++) {
      final midi = whiteKeys[i];
      final nextMidi = midi + 1;
      if (nextMidi <= highestMidi && MidiUtils.isBlackKey(nextMidi)) {
        keys.add(
          Positioned(
            left:
                i * (keyWidth + appearance.whiteKeyGap) +
                keyWidth -
                blackKeyVisualWidth * 0.6,
            top: 0,
            child: _BlackKey(
              midi: nextMidi,
              isSelected: nextMidi == selectedMidi,
              enabled: enabled,
              onTap: onKeyTap,
              height: bkHeight,
              width: blackKeyVisualWidth,
              appearance: appearance,
            ),
          ),
        );
      }
    }
    return Stack(children: keys);
  }
}

class PianoKeyboardAppearance {
  final Color whiteKey;
  final Color whiteKeySelected;
  final Color whiteKeyText;
  final Color whiteKeySelectedText;
  final Color whiteKeyBorder;
  final Color blackKey;
  final Color blackKeySelected;
  final Color keyShadow;
  final double whiteRadius;
  final double blackRadius;
  final double whiteKeyGap;

  const PianoKeyboardAppearance({
    required this.whiteKey,
    required this.whiteKeySelected,
    required this.whiteKeyText,
    required this.whiteKeySelectedText,
    required this.whiteKeyBorder,
    required this.blackKey,
    required this.blackKeySelected,
    required this.keyShadow,
    required this.whiteRadius,
    required this.blackRadius,
    required this.whiteKeyGap,
  });

  const PianoKeyboardAppearance.studio()
    : whiteKey = const Color(0xFFF7F3EA),
      whiteKeySelected = const Color(0xFFFFC857),
      whiteKeyText = const Color(0xFF171717),
      whiteKeySelectedText = const Color(0xFF171717),
      whiteKeyBorder = const Color(0xFF24242E),
      blackKey = const Color(0xFF13131A),
      blackKeySelected = const Color(0xFF6C63FF),
      keyShadow = const Color(0x99000000),
      whiteRadius = 10,
      blackRadius = 8,
      whiteKeyGap = 2;

  const PianoKeyboardAppearance.sheet()
    : whiteKey = const Color(0xFFFFFBF1),
      whiteKeySelected = const Color(0xFF2EC4B6),
      whiteKeyText = const Color(0xFF22302E),
      whiteKeySelectedText = Colors.white,
      whiteKeyBorder = const Color(0xFFD8D0BF),
      blackKey = const Color(0xFF25302F),
      blackKeySelected = const Color(0xFFEF476F),
      keyShadow = const Color(0x442C2114),
      whiteRadius = 4,
      blackRadius = 3,
      whiteKeyGap = 1;
}

class _WhiteKey extends StatelessWidget {
  final int midi;
  final bool isSelected;
  final double width;
  final double height;
  final bool enabled;
  final void Function(int)? onTap;
  final PianoKeyboardAppearance appearance;

  const _WhiteKey({
    required this.midi,
    required this.isSelected,
    required this.width,
    required this.height,
    required this.enabled,
    required this.appearance,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = isSelected
        ? appearance.whiteKeySelected
        : appearance.whiteKey;
    return GestureDetector(
      onTap: enabled ? () => onTap?.call(midi) : null,
      child: Container(
        width: width,
        height: height,
        margin: EdgeInsets.only(right: appearance.whiteKeyGap),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.only(
            bottomLeft: Radius.circular(appearance.whiteRadius),
            bottomRight: Radius.circular(appearance.whiteRadius),
          ),
          border: Border.all(color: appearance.whiteKeyBorder, width: 0.8),
          boxShadow: [
            BoxShadow(
              color: appearance.keyShadow.withAlpha(45),
              blurRadius: 10,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Align(
          alignment: Alignment.bottomCenter,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              MidiUtils.midiToNoteName(midi),
              style: TextStyle(
                fontSize: 11,
                color: isSelected
                    ? appearance.whiteKeySelectedText
                    : appearance.whiteKeyText,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BlackKey extends StatelessWidget {
  final int midi;
  final bool isSelected;
  final bool enabled;
  final void Function(int)? onTap;
  final double height;
  final double width;
  final PianoKeyboardAppearance appearance;

  const _BlackKey({
    required this.midi,
    required this.isSelected,
    required this.enabled,
    this.onTap,
    required this.height,
    required this.width,
    required this.appearance,
  });

  @override
  Widget build(BuildContext context) {
    final color = isSelected
        ? appearance.blackKeySelected
        : appearance.blackKey;
    return GestureDetector(
      onTap: enabled ? () => onTap?.call(midi) : null,
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.only(
            bottomLeft: Radius.circular(appearance.blackRadius),
            bottomRight: Radius.circular(appearance.blackRadius),
          ),
          boxShadow: [
            BoxShadow(
              color: appearance.keyShadow,
              blurRadius: 8,
              offset: const Offset(0, 5),
            ),
          ],
        ),
      ),
    );
  }
}

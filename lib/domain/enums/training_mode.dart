enum TrainingMode {
  absolutePitch('判断音名'),
  relativeInterval('音程'),
  relativeTargetNote('听音'),
  chordDegree('和弦级数'),
  chordQuality('和弦属性');

  final String label;
  const TrainingMode(this.label);

  bool get isSingleNote =>
      this == absolutePitch ||
      this == relativeInterval ||
      this == relativeTargetNote;

  bool get isChord => this == chordDegree || this == chordQuality;

  bool get isRelative => this == relativeInterval || this == relativeTargetNote;
}

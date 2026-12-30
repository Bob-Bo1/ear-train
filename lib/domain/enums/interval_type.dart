enum IntervalType {
  perfectUnison(0, '纯一度', 'P1'),
  minorSecond(1, '小二度', 'm2'),
  majorSecond(2, '大二度', 'M2'),
  minorThird(3, '小三度', 'm3'),
  majorThird(4, '大三度', 'M3'),
  perfectFourth(5, '纯四度', 'P4'),
  augmentedFourth(6, '增四度/减五度', 'A4/d5'),
  perfectFifth(7, '纯五度', 'P5'),
  minorSixth(8, '小六度', 'm6'),
  majorSixth(9, '大六度', 'M6'),
  minorSeventh(10, '小七度', 'm7'),
  majorSeventh(11, '大七度', 'M7'),
  perfectOctave(12, '纯八度', 'P8');

  final int semitones;
  final String name;
  final String shortName;
  const IntervalType(this.semitones, this.name, this.shortName);

  static IntervalType? fromSemitones(int semitones) {
    if (semitones < 0 || semitones > 12) return null;
    return values.firstWhere((i) => i.semitones == semitones);
  }

  static const List<IntervalType> trainable = [
    minorSecond, majorSecond, minorThird, majorThird,
    perfectFourth, augmentedFourth, perfectFifth,
    minorSixth, majorSixth, minorSeventh, majorSeventh, perfectOctave,
  ];
}

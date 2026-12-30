enum ChordDegree {
  one('I', 0, [0, 4, 7]),
  two('ii', 2, [2, 5, 9]),
  three('iii', 4, [4, 7, 11]),
  four('IV', 5, [5, 9, 12]),
  five('V', 7, [7, 11, 14]),
  six('vi', 9, [9, 12, 16]),
  seven('vii°', 11, [11, 14, 17]);

  final String label;
  final int rootOffset;
  final List<int> majorKeyOffsets;

  const ChordDegree(this.label, this.rootOffset, this.majorKeyOffsets);

  static const basic = [one, four, five, six];
  static const full = values;
}

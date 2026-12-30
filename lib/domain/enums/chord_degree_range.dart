enum ChordDegreeRange {
  basic('基础范围', 'I IV V vi'),
  full('完整七级', 'I ii iii IV V vi vii°');

  final String label;
  final String detail;

  const ChordDegreeRange(this.label, this.detail);
}

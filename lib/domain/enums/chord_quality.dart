enum ChordQuality {
  major('大三', [0, 4, 7]),
  minor('小三', [0, 3, 7]),
  diminished('减三', [0, 3, 6]);

  final String label;
  final List<int> offsets;

  const ChordQuality(this.label, this.offsets);
}

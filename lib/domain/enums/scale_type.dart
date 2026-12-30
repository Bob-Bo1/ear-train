enum ScaleType {
  major('大调', [0, 2, 4, 5, 7, 9, 11]);

  final String label;
  final List<int> semitones;
  const ScaleType(this.label, this.semitones);

  bool contains(int midi) => semitones.contains(midi % 12);
}

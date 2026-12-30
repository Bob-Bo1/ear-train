import 'dart:math';

class EarPhrase {
  static const patterns = [
    [1, 5, 6, 4],
    [1, 6, 4, 5],
    [4, 5, 3, 6],
    [6, 4, 1, 5],
    [1, 4, 5, 1],
    [6, 2, 5, 1],
    [4, 1, 6, 5],
    [1, 3, 4, 5],
  ];
  static const names = [
    ['C', 'Dm', 'Em', 'F', 'G', 'Am'],
    ['G', 'Am', 'Bm', 'C', 'D', 'Em'],
  ];
  static const intervals = [0, 2, 4, 5, 7, 9, 11];
  final bool melody;
  final List<int> degrees;
  EarPhrase(this.melody, this.degrees);
  factory EarPhrase.next(bool melody, Random random) {
    if (!melody) {
      return EarPhrase(false, patterns[random.nextInt(patterns.length)]);
    }
    var n = 1 + random.nextInt(5);
    final notes = [n];
    while (notes.length < 4) {
      final candidate = 1 + random.nextInt(5);
      if (candidate != notes.last && (candidate - notes.last).abs() <= 3) {
        notes.add(candidate);
      }
    }
    return EarPhrase(true, notes);
  }
  String label(int degree, int key) =>
      melody ? '$degree' : '$degree · ${names[key][degree - 1]}';
  List<int> sound(int degree, int key, {bool bass = false}) {
    final root = (key == 0 ? 48 : 43) + intervals[degree - 1];
    if (melody) return [root + 12];
    if (bass) return [root];
    return [
      root,
      root + ([2, 3, 6].contains(degree) ? 3 : 4),
      root + 7,
    ];
  }
}

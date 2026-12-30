class GuitarString {
  final int number; // 1=high E, 6=low E
  final int openMidi;

  const GuitarString({required this.number, required this.openMidi});

  static const standardTuning = [
    GuitarString(number: 6, openMidi: 40), // E2 (low E, thickest)
    GuitarString(number: 5, openMidi: 45), // A2
    GuitarString(number: 4, openMidi: 50), // D3
    GuitarString(number: 3, openMidi: 55), // G3
    GuitarString(number: 2, openMidi: 59), // B3
    GuitarString(number: 1, openMidi: 64), // E4 (high E, thinnest)
  ];

  int midiAtFret(int fret) => openMidi + fret;

  @override
  bool operator ==(Object other) =>
      other is GuitarString && other.number == number;

  @override
  int get hashCode => number.hashCode;
}

import 'note.dart';
import 'guitar_string.dart';

class FretPosition {
  final GuitarString guitarString;
  final int fret; // 0 = open string

  const FretPosition({required this.guitarString, required this.fret});
}

class FretboardNote {
  final FretPosition position;
  final Note note;
  final bool isInKey;
  final bool isRoot;
  final int? scaleDegree;

  const FretboardNote({
    required this.position,
    required this.note,
    required this.isInKey,
    required this.isRoot,
    this.scaleDegree,
  });

  String get displayName {
    if (scaleDegree != null) {
      return '${note.name}$scaleDegree';
    }
    return note.name;
  }
}

import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/enums/scale_type.dart';
import '../../domain/models/key.dart';
import '../../domain/models/note.dart';
import '../../domain/models/guitar_string.dart';
import '../../domain/models/fretboard_note.dart';

final selectedKeyIndexProvider = StateProvider<int>((ref) => 0);

final selectedScaleTypeProvider = StateProvider<ScaleType>((ref) => ScaleType.major);

final currentKeyProvider = Provider<MusicalKey>((ref) {
  final index = ref.watch(selectedKeyIndexProvider);
  return MusicalKey.allMajorKeys[index];
});

final fretboardNotesProvider = Provider<List<List<FretboardNote>>>((ref) {
  final key = ref.watch(currentKeyProvider);
  final strings = GuitarString.standardTuning;

  // For each string (1-indexed, high E first), compute notes for frets 0..12
  // We return a list of columns: each column is a fret, each row in column is a string
  // fret 0 = open string
  final result = <List<FretboardNote>>[];

  for (var fret = 0; fret <= 12; fret++) {
    final column = <FretboardNote>[];
    for (final gs in strings) {
      final midi = gs.midiAtFret(fret);
      final note = Note.fromMidi(midi);
      final isInKey = key.contains(midi);
      final isRoot = isInKey && (midi % 12) == (key.tonicMidi % 12);
      column.add(FretboardNote(
        position: FretPosition(guitarString: gs, fret: fret),
        note: note,
        isInKey: isInKey,
        isRoot: isRoot,
        scaleDegree: isInKey ? key.scaleDegree(midi) : null,
      ));
    }
    result.add(column);
  }

  return result;
});

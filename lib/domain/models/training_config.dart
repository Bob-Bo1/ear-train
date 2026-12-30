import '../enums/instrument.dart';
import '../enums/input_mode.dart';
import '../enums/chord_degree_range.dart';
import '../enums/training_mode.dart';

class TrainingConfig {
  final Instrument instrument;
  final TrainingMode mode;
  final InputMode inputMode;
  final int lowestMidi;
  final int highestMidi;
  final int questionCount;
  final int? timeLimitSeconds;
  final bool inKeyOnly;
  final ChordDegreeRange chordDegreeRange;

  const TrainingConfig({
    this.instrument = Instrument.piano,
    this.mode = TrainingMode.relativeTargetNote,
    this.inputMode = InputMode.piano,
    this.lowestMidi = 60,
    this.highestMidi = 72,
    this.questionCount = 20,
    this.timeLimitSeconds,
    this.inKeyOnly = true,
    this.chordDegreeRange = ChordDegreeRange.full,
  });

  static const defaultConfig = TrainingConfig();

  TrainingConfig copyWith({
    Instrument? instrument,
    TrainingMode? mode,
    InputMode? inputMode,
    int? lowestMidi,
    int? highestMidi,
    int? questionCount,
    int? timeLimitSeconds,
    bool? inKeyOnly,
    ChordDegreeRange? chordDegreeRange,
    bool clearTimeLimit = false,
  }) {
    return TrainingConfig(
      instrument: instrument ?? this.instrument,
      mode: mode ?? this.mode,
      inputMode: inputMode ?? this.inputMode,
      lowestMidi: lowestMidi ?? this.lowestMidi,
      highestMidi: highestMidi ?? this.highestMidi,
      questionCount: questionCount ?? this.questionCount,
      timeLimitSeconds: clearTimeLimit
          ? null
          : (timeLimitSeconds ?? this.timeLimitSeconds),
      inKeyOnly: inKeyOnly ?? this.inKeyOnly,
      chordDegreeRange: chordDegreeRange ?? this.chordDegreeRange,
    );
  }

  Map<String, dynamic> toJson() => {
    'instrument': instrument.name,
    'mode': mode.name,
    'inputMode': inputMode.name,
    'lowestMidi': lowestMidi,
    'highestMidi': highestMidi,
    'questionCount': questionCount,
    'timeLimitSeconds': timeLimitSeconds,
    'inKeyOnly': inKeyOnly,
    'chordDegreeRange': chordDegreeRange.name,
  };

  factory TrainingConfig.fromJson(Map<String, dynamic> json) {
    final rawMode = json['mode'] as String?;
    final mode = TrainingMode.values.firstWhere(
      (e) => e.name == rawMode,
      orElse: () => TrainingMode.relativeTargetNote,
    );

    return TrainingConfig(
      instrument: Instrument.values.firstWhere(
        (e) => e.name == json['instrument'],
        orElse: () => Instrument.piano,
      ),
      mode: mode == TrainingMode.absolutePitch
          ? TrainingMode.relativeTargetNote
          : mode,
      inputMode: InputMode.values.firstWhere(
        (e) => e.name == json['inputMode'],
        orElse: () => InputMode.piano,
      ),
      lowestMidi: json['lowestMidi'] as int? ?? 60,
      highestMidi: json['highestMidi'] as int? ?? 72,
      questionCount: json['questionCount'] as int? ?? 20,
      timeLimitSeconds: json['timeLimitSeconds'] as int?,
      inKeyOnly: json['inKeyOnly'] as bool? ?? true,
      chordDegreeRange: ChordDegreeRange.values.firstWhere(
        (e) => e.name == json['chordDegreeRange'],
        orElse: () => ChordDegreeRange.full,
      ),
    );
  }

  int get noteRangeSize => highestMidi - lowestMidi + 1;
}

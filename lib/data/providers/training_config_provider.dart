import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/models/training_config.dart';
import '../../domain/enums/chord_degree_range.dart';
import '../../domain/enums/instrument.dart';
import '../../domain/enums/training_mode.dart';
import '../../domain/enums/input_mode.dart';
import '../repositories/config_repository.dart';

class TrainingConfigNotifier extends StateNotifier<TrainingConfig> {
  TrainingConfigNotifier() : super(TrainingConfig.defaultConfig);

  Future<void> loadConfig() async {
    final saved = await ConfigRepository.load();
    state = saved;
  }

  Future<void> updateConfig(TrainingConfig config) async {
    state = config;
    await ConfigRepository.save(config);
  }

  void setInstrument(Instrument instrument) {
    state = state.copyWith(instrument: instrument);
    ConfigRepository.save(state);
  }

  void setMode(TrainingMode mode) {
    state = state.copyWith(mode: mode);
    ConfigRepository.save(state);
  }

  void setInputMode(InputMode inputMode) {
    state = state.copyWith(inputMode: inputMode);
    ConfigRepository.save(state);
  }

  void setPitchRange(int lowest, int highest) {
    state = state.copyWith(lowestMidi: lowest, highestMidi: highest);
    ConfigRepository.save(state);
  }

  void setQuestionCount(int count) {
    state = state.copyWith(questionCount: count);
    ConfigRepository.save(state);
  }

  void setTimeLimit(int? seconds) {
    state = state.copyWith(
      timeLimitSeconds: seconds,
      clearTimeLimit: seconds == null,
    );
    ConfigRepository.save(state);
  }

  void setInKeyOnly(bool enabled) {
    state = state.copyWith(inKeyOnly: enabled);
    ConfigRepository.save(state);
  }

  void setChordDegreeRange(ChordDegreeRange range) {
    state = state.copyWith(chordDegreeRange: range);
    ConfigRepository.save(state);
  }
}

final trainingConfigProvider =
    StateNotifierProvider<TrainingConfigNotifier, TrainingConfig>(
      (ref) => TrainingConfigNotifier(),
    );

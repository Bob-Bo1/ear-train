import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/audio/soundfont_engine.dart';

final soundFontEngineProvider = Provider<SoundFontEngine>((ref) {
  final engine = SoundFontEngine();
  engine.load('');
  return engine;
});

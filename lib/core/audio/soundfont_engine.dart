import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter/services.dart';
import 'package:audioplayers/audioplayers.dart';

// Synthesized harmonic tones, 21..108, mono PCM16 at 24 kHz.
class SoundFontEngine {
  static Future<Int16List>? _samples;
  static Future<Int16List> bank() => _samples ??= rootBundle
      .load('assets/soundfonts/keys.pcm')
      .then(
        (data) => Int16List.view(
          data.buffer,
          data.offsetInBytes,
          data.lengthInBytes ~/ 2,
        ),
      );
  AudioPlayer? _player;
  int _epoch = 0;
  bool _disposed = false;
  bool get isLoaded => _player != null;
  Future<void> load(String assetPath) async {
    if (_disposed) return;
    _player ??= AudioPlayer();
    await bank();
  }

  Future<void> playNote(int midiNote, Duration duration, {double volume = 1}) =>
      playChord([midiNote], duration, volume: volume);
  Future<void> playChord(
    List<int> midiNotes,
    Duration duration, {
    double volume = .82,
  }) => _play([midiNotes], duration, Duration.zero, volume: volume);
  Future<void> playSequence(
    List<int> midiNotes,
    Duration noteDuration,
    Duration gapBetween,
  ) => _play(
    midiNotes.map((m) => [m]).toList(),
    noteDuration,
    gapBetween,
    volume: 1,
  );
  static Int16List render(
    Int16List keys,
    List<List<int>> chords,
    Duration duration,
    Duration gap, {
    double volume = .82,
  }) {
    final size = math.max(1, duration.inMilliseconds * 24),
        pause = gap.inMilliseconds * 24;
    final pcm = Int16List(
      chords.isEmpty ? 0 : (size + pause) * chords.length - pause,
    );
    for (int j = 0; j < chords.length; j++) {
      final notes = chords[j];
      if (notes.isEmpty) continue;
      final offsets = [for (final n in notes) (n.clamp(21, 108) - 21) * 48000];
      final count = math.min(48000, size);
      final level = volume / math.sqrt(notes.length);
      for (int i = 0; i < count; i++) {
        int sum = 0;
        for (final base in offsets) {
          sum += keys[base + i];
        }
        final fade = math.min(1.0, (count - i - 1) / 1200);
        pcm[j * (size + pause) + i] = (sum * level * fade).round().clamp(
          -32767,
          32767,
        );
      }
    }
    return pcm;
  }

  Future<void> playChordSequence(
    List<List<int>> chords,
    Duration chordDuration,
    Duration gapBetween,
  ) => _play(chords, chordDuration, gapBetween);
  Future<void> _play(
    List<List<int>> chords,
    Duration chordDuration,
    Duration gapBetween, {
    double volume = .82,
  }) async {
    if (_disposed || chords.isEmpty) return;
    final id = ++_epoch;
    if (!isLoaded) await load('');
    final keys = await bank();
    if (id != _epoch || _disposed) return;
    final p = _player!;
    final bytes = encodeWav(
      render(
        keys,
        chords,
        chordDuration,
        gapBetween,
        volume: volume,
      ).buffer.asByteData(),
      24000,
    );
    await p.stop();
    if (id != _epoch) return;
    await p.setSourceBytes(bytes, mimeType: 'audio/wav');
    if (id == _epoch) await p.resume();
  }

  void allNotesOff() {
    _epoch++;
    _player?.stop();
  }

  void dispose() {
    _epoch++;
    _disposed = true;
    _player?.dispose();
    _player = null;
  }

  static Uint8List encodeWav(ByteData pcm, int sampleRate) {
    final dataSize = pcm.lengthInBytes;
    final totalSize = 44 + dataSize;
    final result = Uint8List(totalSize);
    final h = ByteData.sublistView(result);

    h.setUint8(0, 0x52); // R
    h.setUint8(1, 0x49); // I
    h.setUint8(2, 0x46); // F
    h.setUint8(3, 0x46); // F
    h.setUint32(4, totalSize - 8, Endian.little);
    h.setUint8(8, 0x57); // W
    h.setUint8(9, 0x41); // A
    h.setUint8(10, 0x56); // V
    h.setUint8(11, 0x45); // E

    h.setUint8(12, 0x66); // f
    h.setUint8(13, 0x6D); // m
    h.setUint8(14, 0x74); // t
    h.setUint8(15, 0x20); // (space)
    h.setUint32(16, 16, Endian.little);
    h.setUint16(20, 1, Endian.little);
    h.setUint16(22, 1, Endian.little);
    h.setUint32(24, sampleRate, Endian.little);
    h.setUint32(28, sampleRate * 2, Endian.little);
    h.setUint16(32, 2, Endian.little);
    h.setUint16(34, 16, Endian.little);

    h.setUint8(36, 0x64); // d
    h.setUint8(37, 0x61); // a
    h.setUint8(38, 0x74); // t
    h.setUint8(39, 0x61); // a
    h.setUint32(40, dataSize, Endian.little);

    result.setRange(44, totalSize, pcm.buffer.asUint8List());
    return result;
  }
}

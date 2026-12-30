import 'dart:math';

// 16 kHz mono. Use a normalized difference minimum to estimate a period.
double? pitchMidi(List<double> x, int start) {
  double power = 0;
  for (int j = 0; j < 640; j++) {
    power += x[start + j] * x[start + j];
  }
  if (power < .009) return null;
  double total = 0, prev = 1, prev2 = 1;
  for (int lag = 1; lag <= 230; lag++) {
    double diff = 0;
    for (int j = 0; j < 640; j++) {
      final delta = x[start + j] - x[start + j + lag];
      diff += delta * delta;
    }
    total += diff;
    final value = total == 0 ? 1.0 : diff * lag / total;
    if (lag >= 14 && prev < .18 && prev <= prev2 && value > prev) {
      final offset = .5 * (prev2 - value) / (prev2 + value - 2 * prev);
      return 69 + 12 * log(16000 / (lag - 1 + offset) / 440) / ln2;
    }
    prev2 = prev;
    prev = value;
  }
  return null;
}

class VoiceScore {
  final int matched;
  final String feedback;
  final bool stable;
  VoiceScore(this.matched, this.feedback, this.stable);
}

VoiceScore gradeVoice(
  List<double> samples,
  List<int> notes, {
  bool strict = false,
}) {
  int hit = 0, run = 0;
  double? previous, nearest;
  final deviations = <int>[];
  bool stable = false;
  int consecutive = 0;
  for (int i = 0; i + 870 <= samples.length; i += 640) {
    final pitch = pitchMidi(samples, i);
    if (pitch == null) {
      consecutive = 0;
      run = 0;
      previous = null;
      continue;
    }
    run = previous != null && (previous - pitch).abs() < .45 ? run + 1 : 1;
    previous = pitch;
    if (strict) {
      final diff = (pitch - notes[hit] + 6) % 12 - 6;
      consecutive = diff.abs() <= .5 ? consecutive + 1 : 0;
      // 12 frames with 40 ms hops span about 0.49 seconds.
      if (run >= 12) {
        stable = true;
        if (nearest == null || diff.abs() < nearest.abs()) nearest = diff;
      }
      if (consecutive < 12) continue;
      consecutive = 0;
    } else if (run < 4) {
      continue;
    }
    stable = true;
    final delta = (pitch - notes[hit] + 6) % 12 - 6;
    if (nearest == null || delta.abs() < nearest.abs()) nearest = delta;
    if (delta.abs() <= .5) {
      deviations.add((delta * 100).round());
      hit++;
      run = 0;
      nearest = null;
      if (hit == notes.length) break;
    }
  }
  if (!stable) return VoiceScore(0, '没听到稳定音高，请靠近麦克风，每个音保持半秒。', false);
  final details = hit == notes.length
      ? '偏差 ${deviations.join(" / ")} 音分'
      : nearest == null
      ? '第 ${hit + 1} 音未稳定半秒'
      : '第 ${hit + 1} 音最接近时偏${nearest > 0 ? "高" : "低"} ${(nearest.abs() * 100).round()} 音分';
  return VoiceScore(hit, '按顺序唱准 $hit / ${notes.length} · $details', true);
}

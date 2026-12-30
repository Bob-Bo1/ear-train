import 'dart:typed_data';
import 'package:flutter/services.dart';

const channel = MethodChannel('ear/voice');
Future<void> startVoice() => channel.invokeMethod<void>('start');
Future<Float32List> stopVoice() async {
  final a = await channel.invokeMethod<Int32List>('stop');
  return Float32List.fromList([for (final n in a ?? <int>[]) n / 32768]);
}


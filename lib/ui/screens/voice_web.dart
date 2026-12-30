import 'dart:js_interop';
import 'dart:typed_data';

@JS('earStart')
external JSPromise<JSBoolean> _start();
@JS('earStop')
external JSFloat32Array _stop();
Future<void> startVoice() async {
  await _start().toDart;
}

Future<Float32List> stopVoice() async => _stop().toDart;

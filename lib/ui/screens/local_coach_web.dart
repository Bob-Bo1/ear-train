import 'dart:js_interop';

bool get localCoach => Uri.base.host == '127.0.0.1';
@JS('fetch')
external JSPromise<_Response> _fetch(JSString url, JSObject init);
extension type _Response(JSObject _) implements JSObject {
  external bool get ok;
  external JSPromise<JSString> text();
}
Future<String> coachPost(String path, String data) async {
  if (!localCoach) throw StateError('仅本机可用');
  final opts =
      {
            'method': 'POST',
            'headers': {
              'Content-Type': 'application/json',
              'X-EarTrain': 'coach',
            },
            'body': data,
            'redirect': 'error',
          }.jsify()!
          as JSObject;
  final response = await _fetch(
    '/coach/$path'.toJS,
    opts,
  ).toDart.timeout(const Duration(seconds: 5));
  if (!response.ok) throw StateError('本机记录服务未就绪');
  return (await response.text().toDart).toDart;
}

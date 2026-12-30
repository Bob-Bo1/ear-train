import 'dart:js_interop';

@JS('parent.earPitch')
external JSFunction? get link;
bool get pitchAvailable => link != null;
void openPitch(int root, int degree) =>
    link?.callAsFunction(null, root.toJS, degree.toJS);

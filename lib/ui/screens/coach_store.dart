import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'local_coach_stub.dart'
    if (dart.library.js_interop) 'local_coach_web.dart';
export 'local_coach_stub.dart'
    if (dart.library.js_interop) 'local_coach_web.dart'
    show localCoach;
import '../../domain/models/free_set.dart';

String draftKey(Data job) => 'coach.draft.${job["id"]}';
String pendingKey(Data s) => 'coach.pending.${s["run"]}';
Future<List<Data>> loadJobs() async =>
    List<Data>.from(jsonDecode(await coachPost('plan', '{}')));
Future<bool> syncReport(SharedPreferences prefs, String key) async {
  final raw = prefs.getString(key);
  if (raw == null) return true;
  try {
    await coachPost('result', raw);
    await prefs.remove(key);
    return true;
  } catch (_) {
    return false;
  }
}

Future<bool> queueReport(SharedPreferences prefs, Data session) async {
  final key = pendingKey(session);
  try {
    if (!await prefs.setString(key, jsonEncode(session))) return false;
    return await syncReport(prefs, key);
  } catch (_) {
    return false;
  }
}

Future<int> flushReports(SharedPreferences prefs) async {
  var left = 0;
  for (final key
      in prefs
          .getKeys()
          .where((k) => k.startsWith('coach.pending.'))
          .toList()) {
    if (!await syncReport(prefs, key)) left++;
  }
  return left;
}

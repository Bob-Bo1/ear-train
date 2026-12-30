import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../../domain/models/training_config.dart';

class ConfigRepository {
  ConfigRepository._();

  static const _key = 'training_config';
  static const _defaultConfig = TrainingConfig();

  static Future<TrainingConfig> load() async {
    final prefs = await SharedPreferences.getInstance();
    final jsonStr = prefs.getString(_key);
    if (jsonStr == null) return _defaultConfig;
    try {
      final json = jsonDecode(jsonStr) as Map<String, dynamic>;
      return TrainingConfig.fromJson(json);
    } catch (_) {
      return _defaultConfig;
    }
  }

  static Future<void> save(TrainingConfig config) async {
    final prefs = await SharedPreferences.getInstance();
    final jsonStr = jsonEncode(config.toJson());
    await prefs.setString(_key, jsonStr);
  }
}

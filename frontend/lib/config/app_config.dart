import 'package:shared_preferences/shared_preferences.dart';

/// 应用配置：服务器地址、鉴权 token、主题、字体等
/// 单用户模式：token 就是后端 config.yaml 里的 auth_token
class AppConfig {
  static const _kServerUrl = 'server_url';
  static const _kAuthToken = 'auth_token';
  static const _kLastSync = 'last_sync';
  static const _kThemeMode = 'theme_mode'; // system/light/dark
  static const _kFontFamily = 'font_family';
  static const _kFontSize = 'font_size';
  static const _kLineHeight = 'line_height';
  static const _kAutoSaveSec = 'auto_save_sec';
  static const _kDailyGoal = 'daily_goal';

  String serverUrl;
  String authToken;
  DateTime lastSync;
  String themeMode;
  String fontFamily;
  double fontSize;
  double lineHeight;
  int autoSaveSec;
  int dailyGoal;

  AppConfig({
    this.serverUrl = 'http://localhost:8080',
    this.authToken = '',
    DateTime? lastSync,
    this.themeMode = 'system',
    this.fontFamily = '',
    this.fontSize = 17.0,
    this.lineHeight = 1.8,
    this.autoSaveSec = 5,
    this.dailyGoal = 2000,
  }) : lastSync = lastSync ?? DateTime.fromMillisecondsSinceEpoch(0);

  static Future<AppConfig> load() async {
    final sp = await SharedPreferences.getInstance();
    final last = sp.getInt(_kLastSync) ?? 0;
    return AppConfig(
      serverUrl: sp.getString(_kServerUrl) ?? 'http://localhost:8080',
      authToken: sp.getString(_kAuthToken) ?? '',
      lastSync: DateTime.fromMillisecondsSinceEpoch(last),
      themeMode: sp.getString(_kThemeMode) ?? 'system',
      fontFamily: sp.getString(_kFontFamily) ?? '',
      fontSize: sp.getDouble(_kFontSize) ?? 17.0,
      lineHeight: sp.getDouble(_kLineHeight) ?? 1.8,
      autoSaveSec: sp.getInt(_kAutoSaveSec) ?? 5,
      dailyGoal: sp.getInt(_kDailyGoal) ?? 2000,
    );
  }

  Future<void> save() async {
    final sp = await SharedPreferences.getInstance();
    await sp.setString(_kServerUrl, serverUrl);
    await sp.setString(_kAuthToken, authToken);
    await sp.setInt(_kLastSync, lastSync.millisecondsSinceEpoch);
    await sp.setString(_kThemeMode, themeMode);
    await sp.setString(_kFontFamily, fontFamily);
    await sp.setDouble(_kFontSize, fontSize);
    await sp.setDouble(_kLineHeight, lineHeight);
    await sp.setInt(_kAutoSaveSec, autoSaveSec);
    await sp.setInt(_kDailyGoal, dailyGoal);
  }

  Future<void> setLastSync(DateTime t) async {
    lastSync = t;
    final sp = await SharedPreferences.getInstance();
    await sp.setInt(_kLastSync, t.millisecondsSinceEpoch);
  }

  /// 是否已配置（有服务器地址和 token）
  bool get isConfigured => serverUrl.isNotEmpty && authToken.isNotEmpty;
}

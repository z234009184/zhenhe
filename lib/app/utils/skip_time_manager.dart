import 'package:get_storage/get_storage.dart';
import 'package:get/get.dart';

/// 视频跳过时间管理器
class SkipTimeManager {
  static final SkipTimeManager _instance = SkipTimeManager._internal();
  factory SkipTimeManager() => _instance;
  SkipTimeManager._internal();

  static const String _storageKey = 'SkipTimeSettings';
  late GetStorage _storage;

  // 跳过片头时间（秒）
  var skipStartSeconds = 0.obs;

  // 跳过片尾时间（秒）
  var skipEndSeconds = 0.obs;

  // 是否启用跳过片头
  var skipStartEnabled = false.obs;

  // 是否启用跳过片尾
  var skipEndEnabled = false.obs;

  /// 初始化
  Future<void> init() async {
    await GetStorage.init(_storageKey);
    _storage = GetStorage(_storageKey);
    _loadSettings();
  }

  /// 加载设置
  void _loadSettings() {
    skipStartSeconds.value = _storage.read('skip_start_seconds') ?? 0;
    skipEndSeconds.value = _storage.read('skip_end_seconds') ?? 0;
    skipStartEnabled.value = _storage.read('skip_start_enabled') ?? false;
    skipEndEnabled.value = _storage.read('skip_end_enabled') ?? false;

    print('跳过时间设置加载完成:');
    print('  跳过片头: ${skipStartEnabled.value}, 时间: ${skipStartSeconds.value}秒');
    print('  跳过片尾: ${skipEndEnabled.value}, 时间: ${skipEndSeconds.value}秒');
  }

  /// 保存设置
  void _saveSettings() {
    _storage.write('skip_start_seconds', skipStartSeconds.value);
    _storage.write('skip_end_seconds', skipEndSeconds.value);
    _storage.write('skip_start_enabled', skipStartEnabled.value);
    _storage.write('skip_end_enabled', skipEndEnabled.value);

    print('跳过时间设置已保存:');
    print('  跳过片头: ${skipStartEnabled.value}, 时间: ${skipStartSeconds.value}秒');
    print('  跳过片尾: ${skipEndEnabled.value}, 时间: ${skipEndSeconds.value}秒');
  }

  /// 更新跳过片头时间
  void updateSkipStart(int seconds) {
    skipStartSeconds.value = seconds;
    _saveSettings();
  }

  /// 更新跳过片尾时间
  void updateSkipEnd(int seconds) {
    skipEndSeconds.value = seconds;
    _saveSettings();
  }

  /// 切换跳过片头开关
  void toggleSkipStart(bool enabled) {
    skipStartEnabled.value = enabled;
    _saveSettings();
  }

  /// 切换跳过片尾开关
  void toggleSkipEnd(bool enabled) {
    skipEndEnabled.value = enabled;
    _saveSettings();
  }

  /// 获取跳过片头时间（毫秒）
  int get skipStartMilliseconds => skipStartSeconds.value * 1000;

  /// 获取跳过片尾时间（毫秒）
  int get skipEndMilliseconds => skipEndSeconds.value * 1000;

  /// 检查是否应该跳过片头
  bool shouldSkipStart() {
    return skipStartEnabled.value && skipStartSeconds.value > 0;
  }

  /// 检查是否应该跳过片尾
  bool shouldSkipEnd() {
    return skipEndEnabled.value && skipEndSeconds.value > 0;
  }

  /// 格式化时间显示
  String formatTime(int seconds) {
    if (seconds == 0) return '0秒';
    if (seconds < 60) return '$seconds秒';
    int minutes = seconds ~/ 60;
    int remainingSeconds = seconds % 60;
    if (remainingSeconds == 0) return '$minutes分钟';
    return '$minutes分$remainingSeconds秒';
  }

  /// 获取跳过提示文本
  String getSkipStartToastText() {
    if (!skipStartEnabled.value || skipStartSeconds.value == 0) return '';
    return '跳过片头 ${formatTime(skipStartSeconds.value)}';
  }

  /// 获取跳过提示文本
  String getSkipEndToastText() {
    if (!skipEndEnabled.value || skipEndSeconds.value == 0) return '';
    return '跳过片尾 ${formatTime(skipEndSeconds.value)}';
  }
}

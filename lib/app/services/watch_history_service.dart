import 'package:get_storage/get_storage.dart';
import 'package:zhenhe/app/data/watch_history_entity.dart';

class WatchHistoryService {
  static const String _storageKey = 'watch_history';
  static const int _maxHistoryCount = 10;
  final _box = GetStorage();

  List<WatchHistoryEntity> getHistoryList() {
    final List<dynamic>? data = _box.read(_storageKey);
    if (data == null) return [];
    
    return data.map((item) => WatchHistoryEntity.fromJson(item)).toList()
      ..sort((a, b) => b.lastWatchTime.compareTo(a.lastWatchTime));
  }

  void addHistory(WatchHistoryEntity history) {
    List<WatchHistoryEntity> histories = getHistoryList();
    
    // 移除相同视频的历史记录
    histories.removeWhere((item) => item.vodId == history.vodId);
    
    // 添加新的历史记录
    histories.insert(0, history);
    
    // 限制历史记录数量
    if (histories.length > _maxHistoryCount) {
      histories = histories.sublist(0, _maxHistoryCount);
    }
    
    // 保存到本地存储
    _box.write(_storageKey, histories.map((item) => item.toJson()).toList());
  }

  void clearHistory() {
    _box.remove(_storageKey);
  }

  void removeHistory(String vodId) {
    List<WatchHistoryEntity> histories = getHistoryList();
    histories.removeWhere((item) => item.vodId == vodId);
    _box.write(_storageKey, histories.map((item) => item.toJson()).toList());
  }
} 
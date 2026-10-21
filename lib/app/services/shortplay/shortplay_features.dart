/// 短剧模块的可用能力开关。
///
/// 这些开关只关闭入口，不删除历史数据：用户此前保存的弹幕偏好仍保留在
/// ShortplayLibraryService 中，接口恢复后可直接重新启用。
abstract final class ShortplayFeatures {
  /// 红果评论接口与新版取流签名不匹配，弹幕暂时关闭。
  static const danmaku = false;
}

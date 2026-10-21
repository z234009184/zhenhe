class NativeCapabilities {
  const NativeCapabilities({
    required this.platform,
    required this.abi,
    required this.pageSize,
    required this.cryptoAvailable,
    this.reason = '',
  });
  final String platform;
  final String abi;
  final int pageSize;
  final bool cryptoAvailable;
  final String reason;

  /// 只依赖解密库；中转签名已移除，不再作为能力门禁。
  bool get isAvailable => cryptoAvailable;
}

class ShortplayNativeException implements Exception {
  const ShortplayNativeException(this.message);
  final String message;
  @override
  String toString() => message;
}

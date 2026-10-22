import 'package:zhenhe/app/data/douban_review_entity.dart';

enum DoubanFailureType {
  network,
  timeout,
  blocked,
  parse,
  unsupportedPlatform,
  cancelled,
}

class DoubanFailure {
  final DoubanFailureType type;
  final String message;

  const DoubanFailure(this.type, this.message);

  String get userMessage {
    switch (type) {
      case DoubanFailureType.network:
        return '网络连接失败，请稍后重试';
      case DoubanFailureType.timeout:
        return '豆瓣响应超时，请稍后重试';
      case DoubanFailureType.blocked:
        return '豆瓣正在进行访问验证，请稍后重试';
      case DoubanFailureType.parse:
        return '豆瓣页面结构发生变化，暂时无法解析';
      case DoubanFailureType.unsupportedPlatform:
        return '当前设备暂不支持刷新豆瓣信息';
      case DoubanFailureType.cancelled:
        return '加载已取消';
    }
  }
}

class DoubanLoadResult<T> {
  final T? data;
  final DoubanFailure? failure;
  final bool fromCache;
  final bool isStale;
  final DateTime? updatedAt;

  const DoubanLoadResult({
    this.data,
    this.failure,
    this.fromCache = false,
    this.isStale = false,
    this.updatedAt,
  });

  bool get hasData => data != null;
  bool get isSuccess => data != null && failure == null;

  factory DoubanLoadResult.success(
    T data, {
    bool fromCache = false,
    bool isStale = false,
    DateTime? updatedAt,
    DoubanFailure? warning,
  }) {
    return DoubanLoadResult<T>(
      data: data,
      failure: warning,
      fromCache: fromCache,
      isStale: isStale,
      updatedAt: updatedAt,
    );
  }

  factory DoubanLoadResult.failure(DoubanFailure failure) {
    return DoubanLoadResult<T>(failure: failure);
  }
}

enum DoubanSectionPhase { idle, loading, data, empty, error }

class DoubanSectionState<T> {
  final DoubanSectionPhase phase;
  final T? data;
  final DoubanFailure? failure;
  final bool fromCache;
  final bool isStale;
  final DateTime? updatedAt;

  const DoubanSectionState({
    this.phase = DoubanSectionPhase.idle,
    this.data,
    this.failure,
    this.fromCache = false,
    this.isStale = false,
    this.updatedAt,
  });

  bool get isLoading => phase == DoubanSectionPhase.loading;
  bool get hasData => data != null;

  DoubanSectionState<T> toLoading() {
    return DoubanSectionState<T>(
      phase: DoubanSectionPhase.loading,
      data: data,
      failure: null,
      fromCache: fromCache,
      isStale: isStale,
      updatedAt: updatedAt,
    );
  }

  factory DoubanSectionState.fromResult(
    DoubanLoadResult<T> result, {
    required bool Function(T data) isEmpty,
  }) {
    final data = result.data;
    if (data != null) {
      return DoubanSectionState<T>(
        phase: isEmpty(data)
            ? DoubanSectionPhase.empty
            : DoubanSectionPhase.data,
        data: data,
        failure: result.failure,
        fromCache: result.fromCache,
        isStale: result.isStale,
        updatedAt: result.updatedAt,
      );
    }
    return DoubanSectionState<T>(
      phase: DoubanSectionPhase.error,
      failure:
          result.failure ??
          const DoubanFailure(DoubanFailureType.parse, '豆瓣数据为空'),
    );
  }
}

class DoubanReviewPage {
  final List<DoubanReviewEntity> reviews;
  final int? nextStart;

  const DoubanReviewPage({required this.reviews, this.nextStart});

  bool get hasMore => nextStart != null;
}

import 'package:dio/dio.dart';

/// 自定义异常基类
///
/// 提供统一的异常处理接口，包含错误代码和错误消息。
/// 支持网络异常、业务异常等各种类型的错误处理。
class FTException implements Exception {
  final String _message;
  final int _code;

  FTException(this._code, this._message);

  /// 获取错误代码
  int get code => _code;

  /// 获取错误消息
  String get message => _message;

  @override
  String toString() {
    return _message;
  }

  /// 获取错误消息（兼容旧版本）
  String getMessage() {
    return _message;
  }

  factory FTException.create(DioException error) {
    switch (error.type) {
      case DioExceptionType.cancel:
        {
          return BadRequestException(-1, "请求已取消");
        }
      case DioExceptionType.connectionTimeout:
        {
          return TimeoutException(-1, "连接超时，请检查网络连接");
        }
      case DioExceptionType.sendTimeout:
        {
          return TimeoutException(-1, "请求超时，请稍后重试");
        }
      case DioExceptionType.receiveTimeout:
        {
          return TimeoutException(-1, "响应超时，请检查网络状态");
        }
      case DioExceptionType.badResponse:
        {
          try {
            int? errCode = error.response?.statusCode;
            // String errMsg = error.response.statusMessage;
            // return ErrorEntity(code: errCode, message: errMsg);
            switch (errCode) {
              case 400:
                {
                  return BadRequestException(errCode!, "请求参数错误，请检查输入信息");
                }
              case 401:
                {
                  return UnauthorisedException(errCode!, "登录已过期，请重新登录");
                }
              case 403:
                {
                  return UnauthorisedException(errCode!, "权限不足，无法访问该资源");
                }
              case 404:
                {
                  return UnauthorisedException(errCode!, "请求的资源不存在");
                }
              case 405:
                {
                  return BadRequestException(errCode!, "请求方法不被支持");
                }
              case 500:
                {
                  return ServerException(errCode!, "服务器内部错误，请稍后重试");
                }
              case 502:
                {
                  return ServerException(errCode!, "服务器网关错误，请稍后重试");
                }
              case 503:
                {
                  return ServerException(errCode!, "服务暂时不可用，请稍后重试");
                }
              case 505:
                {
                  return ServerException(errCode!, "HTTP版本不支持");
                }
              default:
                {
                  return ServerException(errCode ?? -1, '服务器错误，请稍后重试');
                }
            }
          } on Exception catch (_) {
            return ServerException(-1, "服务器响应异常，请稍后重试");
          }
        }
      default:
        {
          return NetworkException(-1, "网络连接失败，请检查网络设置");
        }
    }
  }
}

/// 请求错误
class BadRequestException extends FTException {
  BadRequestException(super.code, super.message);
}

/// 未认证异常
class UnauthorisedException extends FTException {
  UnauthorisedException(super.code, super.message);
}

/// 网络连接异常
class NetworkException extends FTException {
  NetworkException(super.code, super.message);
}

/// 超时异常
class TimeoutException extends FTException {
  TimeoutException(super.code, super.message);
}

/// 服务器异常
class ServerException extends FTException {
  ServerException(super.code, super.message);
}

/// 业务逻辑异常
class BusinessException extends FTException {
  BusinessException(super.code, super.message);
}

/// 文件操作异常
class FileException extends FTException {
  FileException(super.code, super.message);
}

/// 数据库异常
class DatabaseException extends FTException {
  DatabaseException(super.code, super.message);
}

/// 播放器异常
class PlayerException extends FTException {
  PlayerException(super.code, super.message);
}

import 'package:zhenhe/app_session.dart';

/// Supabase错误消息翻译工具
class SupabaseErrorUtil {
  /// 常见错误消息映射表
  static const Map<String, String> _errorMap = {
    // ==================== 登录相关 ====================
    'Invalid login credentials': '邮箱或密码错误',
    'Email not confirmed': '请先验证邮箱后再登录',
    'Invalid email or password': '邮箱或密码错误',

    // ==================== 注册相关 ====================
    'User already registered': '该邮箱已被注册',
    'Password should be at least 6 characters': '密码至少需要6位',
    'Password should be at least 8 characters': '密码至少需要8位',
    'Signups not allowed for this instance': '当前不允许注册',
    'Email address is invalid': '邮箱地址无效',
    'Signup requires a valid password': '注册需要有效的密码',

    // ==================== OTP/验证码相关 ====================
    'Invalid OTP': '验证码无效或已过期',
    'Token has expired': '验证码已过期',
    'Invalid token': '验证码无效',
    'Otp expired': '验证码已过期',
    'Token has expired or is invalid': '验证码已过期或无效',

    // ==================== 频率限制 ====================
    'Email rate limit exceeded': '发送邮件过于频繁,请稍后再试',
    'SMS rate limit exceeded': '发送短信过于频繁,请稍后再试',
    'For security purposes, you can only request this once every 60 seconds':
        '为了安全,请在60秒后重试',

    // ==================== 网络相关 ====================
    'Network request failed': '网络连接失败,请检查网络',
    'Unable to reach authentication service': '无法连接到认证服务',
    'Failed to fetch': '网络请求失败',

    // ==================== 邮箱相关 ====================
    'Invalid email': '邮箱格式不正确',
    'Email address is not valid': '邮箱地址无效',
    'A user with this email address has already been registered': '该邮箱已被注册',

    // ==================== 密码相关 ====================
    'Password is too short': '密码太短',
    'Password is too weak': '密码强度不够',
    'New password should be different from the old password': '新密码不能与旧密码相同',

    // ==================== 会话/令牌相关 ====================
    'Invalid Refresh Token': '登录已过期,请重新登录',
    'Invalid access token': '访问令牌无效',
    'JWT expired': '登录已过期,请重新登录',
    'Invalid JWT': '登录信息无效',
    'Session not found': '会话不存在',
    'Session expired': '会话已过期',

    // ==================== 用户相关 ====================
    'User not found': '用户不存在',
    'User already exists': '用户已存在',
    'Email taken': '该邮箱已被使用',

    // ==================== 权限相关 ====================
    'permission denied for table': '数据库权限未配置，请联系管理员执行授权脚本',
    'permission denied': '无权限执行此操作',
    'Unauthorized': '未授权访问',
    'Access denied': '访问被拒绝',

    // ==================== 其他 ====================
    'Captcha verification failed': '验证码验证失败',
    'Invalid verification code': '验证码无效',
    'Database error': '数据库错误',
    'Internal server error': '服务器内部错误',
    'Signup disabled': '账号注册暂时关闭',
    'Email link is invalid or has expired': '邮件链接无效或已过期',
    'User not confirmed': '请先通过邮件验证后再试',
    'Flow state not found': '会话状态已失效,请重试',
    'Identity already exists': '该身份信息已被注册',
    'Function not found': '服务化配置错误,请联系管理员',
  };

  /// 翻译Supabase错误消息
  ///
  /// 参数:
  /// - [message] 原始英文错误消息
  ///
  /// 返回:
  /// - 如果找到映射,返回中文翻译
  /// - 如果未找到,返回原始消息(方便发现新错误)
  static String translate(String message) {
    final lowerMessage = message.toLowerCase();

    // 模糊匹配(针对包含变量的错误消息，且不区分大小写)
    for (final entry in _errorMap.entries) {
      if (lowerMessage.contains(entry.key.toLowerCase())) {
        return entry.value;
      }
    }

    // 未找到映射,记录原始错误消息并返回友好的通用错误
    logger.e('发现未定义的 Supabase 错误消息: "$message"');
    return '操作失败,请稍后重试';
  }

  /// 判断是否是网络错误
  static bool isNetworkError(String message) {
    return message.contains('Network') ||
        message.contains('fetch') ||
        message.contains('Unable to reach');
  }

  /// 判断是否是认证错误
  static bool isAuthError(String message) {
    return message.contains('Invalid login') ||
        message.contains('credentials') ||
        message.contains('Unauthorized');
  }
}

import 'package:zhenhe/app/utils/app_constants.dart';

/// 官网邀请链接不携带账号会话；只接受服务端生成的邀请码。
abstract final class InviteLink {
  static final _codePattern = RegExp(r'^[ABCDEFGHJKMNPQRSTUVWXYZ23456789]{6}$');

  static String? build(String code) {
    final normalized = code.trim().toUpperCase();
    if (!_codePattern.hasMatch(normalized)) return null;
    return Uri.parse(AppConstants.officialWebsiteUrl)
        .resolve('invite/')
        .replace(queryParameters: {'code': normalized})
        .toString();
  }

  static String? shareText(String code) {
    final link = build(code);
    if (link == null) return null;
    return '邀请你一起使用帧盒文音！打开链接注册，自动关联邀请，再到官网下载 App。\n$link';
  }
}

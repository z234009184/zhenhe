import 'package:get/get.dart';

import '../../../services/capability/review_copy.dart';
import '../../../../app_session.dart';

class PrivacyPolicySection {
  final String title;
  final List<String> content;
  PrivacyPolicySection({required this.title, required this.content});
}

class ExceptionController extends GetxController {
  final List<PrivacyPolicySection> sections = [];

  /// 审核面使用播放器工具口径的隐私政策，完整面保留原有文本。
  String get _policyText =>
      app.isReviewSurface ? ReviewCopy.privacyPolicy : _fullText;

  final String _fullText = '''
帧盒文音隐私政策
生效日期：本政策自用户首次使用本App时生效，用户继续使用即视为接受最新版本条款。

一、数据收集范围
必要信息：
- 设备信息（型号、操作系统版本、设备ID）；
- 账户信息（注册邮箱、昵称、头像）。
使用行为数据：
- 浏览记录、搜索关键词、直播源订阅列表；
- 使用时长、点击热图、错误日志。
第三方数据：
- 通过合法渠道获取的公开影视信息IMDb。

二、数据使用原则
目的限制：
- 仅用于提供个性化推荐、优化服务及故障排查；
- 不用于广告推送或与第三方共享（法律法规另有规定除外）。
匿名化处理：
- 用户行为数据经脱敏处理后用于分析，无法关联到个人身份。

三、数据存储与保护
存储地点：
- 中国境内服务器（符合《网络安全法》要求）；
- 数据保留期限：账户注销后60日内删除。
安全措施：
- 采用AES-256加密传输及存储；
- 定期进行渗透测试及漏洞修复。

四、用户权利
访问与更正：
- 通过“个人-编辑”查看或修改个人信息；
- 删除账号后，数据将永久清除。
撤回授权：
- 用户可在设置中撤回非必要权限授权。

五、未成年人保护
年龄限制：
- 未满18周岁的用户需监护人同意注册；
特殊保护：
- 限制未成年人直播源订阅范围（仅限教育类内容）。

六、第三方服务
SDK接入：
- 友盟统计分析等；
免责声明：
- 第三方服务的数据处理行为不受本政策约束，用户需自行审阅其条款。

七、争议解决
- 因本政策产生的争议，双方应协商解决；协商不成，提交上海市浦东新区人民法院诉讼解决。

附：重要提示
- 直播源合规：建议用户优先选择持有《信息网络传播视听节目许证》的机构源；
- 隐私保护：用户可通过“隐私设置”关闭非必要权限（如位置、通讯录）；
- 版本更新：协议变更将通过弹窗及邮件通知，用户需及时查看。
''';

  @override
  void onInit() {
    super.onInit();
    _parsePolicyText();
  }

  void _parsePolicyText() {
    final lines = _policyText.trim().split('\n');
    PrivacyPolicySection? current;

    for (var line in lines) {
      line = line.trim();
      if (line.isEmpty) continue;

      if (line.contains('、') ||
          (!line.contains('：') && !line.startsWith('-'))) {
        if (current != null) sections.add(current);
        current = PrivacyPolicySection(title: line, content: []);
      } else if (current != null) {
        current.content.add(line);
      }
    }
    if (current != null) sections.add(current);

    if (sections.isNotEmpty) {
      final first = sections.removeAt(0);
      sections.insert(
        0,
        PrivacyPolicySection(
          title: first.title,
          content: [first.content.join('\n')],
        ),
      );
    }
  }
}

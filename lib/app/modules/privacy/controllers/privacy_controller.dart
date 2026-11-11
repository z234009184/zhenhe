import 'package:get/get.dart';

import '../../../services/capability/review_copy.dart';
import '../../../../app_session.dart';

class PrivacyController extends GetxController {
  final List<PrivacySection> sections = [];

  /// 审核面使用播放器工具口径的协议文本，完整面保留原有文本。
  String get _privacyText =>
      app.isReviewSurface ? ReviewCopy.userAgreement : _fullText;

  final String _fullText = '''
帧盒文音用户协议
生效日期：本协议自用户首次使用本App时生效，用户继续使用即视为接受最新版本条款。

一、协议主体
服务方（以下简称“我们”）：帧盒文音开发者及运营主体。
用户（以下简称“您”）：下载、安装并使用本App的自然人或法人。

二、服务内容
核心功能：
- 影视信息查询、分类浏览及介绍；
- 集成播放器工具组件（仅支持用户订阅的合法直播源播放）。
禁止功能：
- 直接提供影视资源下载或在线播放；
- 传播盗版、侵权或非法内容。

三、用户权利与义务
用户权利：
- 免费使用基础功能（信息查询、分类浏览）；
- 申请订阅合规直播源（需经审核）；
- 对App功能提出改进建议。
用户义务：
- 提供真实注册信息，不得冒用他人身份；
- 确保订阅的直播源来源合法，禁止接入盗版、色情、暴力等违规内容；
- 不得利用App进行商业倒卖、数据抓取或网络攻击。

四、直播源订阅规范
合法性要求：
- 用户需自行取得直播源的合法授权，禁止使用未经授权的第三方源；
- 若直播源涉及版权纠纷，用户需承担全部法律责任，我们有权立即终止服务。
审核机制：
- 用户提交的直播源需通过形式审查（如域名合法性、内容合规性）；
- 审核结果将通过App通知，用户需在48小时内补充材料。

五、知识产权
平台内容：
- App内影视介绍文案、界面设计、商标等知识产权归我们或授权方所有；
- 用户不得反向工程、破解或复制App代码。
用户内容：
- 用户上传的直播源名称、简介等归用户所有，但授予我们全球性、免许可费、永久使用权；
- 用户删除账号后，相关内容将同步清除。

六、免责声明
服务风险：
- 不保证直播源播放稳定性，因网络、设备等问题导致的中断不承担责任；
- 用户自行添加的直播源若引发版权纠纷，由用户承担全部后果。
内容审核：
- 对用户订阅的直播源进行形式审查，但不对内容合法性作绝对保证。

七、协议变更与终止
变更权：
- 我们保留单方面修改协议的权利，修改后通过App公告通知用户，用户继续使用视为同意。
终止情形：
- 用户违反协议条款；
- 因政策调整或技术原因终止服务，我们将提前30日通知。

八、争议解决
因本协议产生的争议，双方应协商解决；协商不成，提交北京市海淀区人民法院诉讼解决。
''';

  @override
  void onInit() {
    super.onInit();
    _parsePrivacyText();
  }

  void _parsePrivacyText() {
    final lines = _privacyText.trim().split('\n');
    PrivacySection? currentSection;

    for (var line in lines) {
      line = line.trim();
      if (line.isEmpty) continue;

      // 检查是否是主标题或副标题
      if (line.contains('、') || !line.contains('：') && !line.startsWith('-')) {
        if (currentSection != null) {
          sections.add(currentSection);
        }
        currentSection = PrivacySection(title: line, content: []);
      } else if (currentSection != null) {
        currentSection.content.add(line);
      }
    }

    if (currentSection != null) {
      sections.add(currentSection);
    }

    // 手动处理第一个部分
    if (sections.isNotEmpty) {
      final firstSection = sections.removeAt(0);
      final title = firstSection.title;
      final content = firstSection.content.join('\n');

      sections.insert(0, PrivacySection(title: title, content: [content]));
    }
  }
}

class PrivacySection {
  final String title;
  final List<String> content;

  PrivacySection({required this.title, required this.content});
}

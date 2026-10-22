import 'package:zhenhe/app/modules/super_webview/utils/webview_ad_blocker.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('WebviewAdBlocker', () {
    test('拦截解析页当前使用的广告脚本域名', () {
      expect(
        WebviewAdBlocker.isBlockedUrl('https://k2n2fzb.com:866/o.js'),
        isTrue,
      );
      expect(WebviewAdBlocker.isBlockedUrl('https://f3531.top/o.js'), isTrue);
    });

    test('拦截已知广告域名的子域名', () {
      expect(
        WebviewAdBlocker.isBlockedUrl('https://cdn.doubleclick.net/ad.js'),
        isTrue,
      );
    });

    test('不使用字符串包含方式误杀正常域名和视频请求', () {
      expect(
        WebviewAdBlocker.isBlockedUrl('https://doubleclick.net.example.com/a'),
        isFalse,
      );
      expect(
        WebviewAdBlocker.isBlockedUrl(
          'https://jx.xmflv.com/?url=https://www.iqiyi.com/video.mp4',
        ),
        isFalse,
      );
    });

    test('同时提供加载前规则和文档开始脚本', () {
      expect(WebviewAdBlocker.contentBlockers, isNotEmpty);
      expect(WebviewAdBlocker.initialUserScripts, isNotEmpty);

      final filter = WebviewAdBlocker.contentBlockers.single.trigger.urlFilter;
      expect(RegExp(filter).hasMatch('https://k2n2fzb.com:866/o.js'), isTrue);
      expect(
        RegExp(filter).hasMatch('https://jx.xmflv.com/player.js'),
        isFalse,
      );
    });
  });
}

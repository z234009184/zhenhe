import 'package:zhenhe/app/modules/root/models/root_tab_destination.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('新Tab只插入电视与我的之间，审核模式不增加入口', () {
    expect(buildRootTabIds(reviewMode: false, showShortplay: true), [
      RootTabId.home,
      RootTabId.live,
      RootTabId.shortplay,
      RootTabId.profile,
    ]);
    expect(buildRootTabIds(reviewMode: false, showShortplay: false), [
      RootTabId.home,
      RootTabId.live,
      RootTabId.profile,
    ]);
    for (final enabled in [true, false]) {
      expect(buildRootTabIds(reviewMode: true, showShortplay: enabled), [
        RootTabId.tool,
        RootTabId.profile,
      ]);
    }
  });
}

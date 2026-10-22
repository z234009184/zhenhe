import 'package:zhenhe/app_session.dart';
import 'package:zhenhe/app/utils/app_constants.dart';
import 'package:flutter_test/flutter_test.dart';
import 'shortplay_storage_fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('同步恢复记录和隐私开关，不依赖包信息或网络初始化完成', () async {
    final f = ShortplayStorageFixture();
    await f.open();
    final session = AppSession()..storage = f.box;
    await f.box.write(AppConstants.isEnableHistoryKey, false);
    await f.box.write(AppConstants.privacyLockEnabledKey, true);
    await f.box.write(AppConstants.privacyLockRequireOnHistoryKey, true);
    session.restoreHistoryPreferences();
    expect(session.isOpenHistory.value, false);
    expect(session.isPrivacyLockEnabled.value, true);
    expect(session.isRequireLockOnHistory.value, true);
    await f.close();
  });
}

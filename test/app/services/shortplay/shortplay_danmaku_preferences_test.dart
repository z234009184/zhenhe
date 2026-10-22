import 'package:zhenhe/app/services/shortplay/shortplay_library_service.dart';
import 'package:flutter_test/flutter_test.dart';
import '../../modules/shortplay/shortplay_storage_fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('弹幕开关重启沿用且与旧播放器/记录键隔离', () async {
    final fixture = ShortplayStorageFixture();
    await fixture.open();
    addTearDown(fixture.close);
    await fixture.box.write('danmaku_enabled', true);
    expect(fixture.library.danmakuEnabled, true);
    await fixture.library.saveDanmakuEnabled(false);
    final next = ShortplayLibraryService(
      storage: fixture.box,
      identity: () => null,
      historyEnabled: () => true,
    );
    expect(next.danmakuEnabled, false);
    expect(fixture.box.read('danmaku_enabled'), true);
    expect(next.records, isEmpty);
    next.onClose();
  });
}

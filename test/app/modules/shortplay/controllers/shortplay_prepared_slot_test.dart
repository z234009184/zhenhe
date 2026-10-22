import 'dart:async';
import 'package:danbo_shortplay_native/danbo_shortplay_native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zhenhe/app/modules/shortplay/controllers/shortplay_prepared_slot.dart';
import 'package:zhenhe/app/modules/shortplay/controllers/shortplay_playback_controller.dart';
import 'shortplay_prepared_playback_test.dart' show MutedPlayer;
import 'shortplay_playback_controller_test.dart' show source;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ShortplayPreparedSlot slot;
  late MutedPlayer native;
  int created = 0;
  setUp(() {
    native = MutedPlayer();
    created = 0;
    slot = ShortplayPreparedSlot(
      create: () {
        created++;
        return ShortplayPlaybackController(
          native: native,
          acquire: () async => true,
          release: () async {},
          awake: (_) async {},
        );
      },
    );
  });
  tearDown(() async {
    await slot.clear();
    await native.stream.close();
  });
  test('单槽预备不创建第三实例，命中移交后不再由槽清理', () async {
    await slot.prepare('two', await source(null));
    await slot.prepare('three', await source(null));
    expect(created, 1);
    final ready = await slot.take('two');
    expect(ready, isNotNull);
    await slot.clear();
    expect(ready!.hasSession, true);
    await ready.stop();
  });
  test('未就绪切集先取消清理，再走普通创建', () async {
    native.pendingCreate = Completer();
    final pending = slot.prepare('two', await source(null));
    await Future<void>.delayed(Duration.zero);
    final taking = slot.take('two');
    native.pendingCreate!.complete(const NativePlaybackHandle(1, 12));
    await pending;
    expect(await taking, isNull);
    expect(slot.preview.value, isNull);
  });
  test('后台清理后迟到创建不能重新出现预备画面', () async {
    native.pendingCreate = Completer();
    final pending = slot.prepare('two', await source(null));
    await Future<void>.delayed(Duration.zero);
    final clearing = slot.clear();
    native.pendingCreate!.complete(const NativePlaybackHandle(1, 12));
    await pending;
    await clearing;
    expect(slot.preview.value, isNull);
  });
}

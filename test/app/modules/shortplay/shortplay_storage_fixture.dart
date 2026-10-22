import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_storage/get_storage.dart';
import 'package:zhenhe/app/services/shortplay/shortplay_library_service.dart';

class ShortplayStorageFixture {
  late Directory root;
  late GetStorage box;
  late ShortplayLibraryService library;
  String? user;
  bool enabled = true;
  Future<void> open() async {
    root = await Directory.systemTemp.createTemp(
      'shortplay_controller_storage_',
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (_) async => root.path,
        );
    box = GetStorage(root.path.split('/').last, root.path);
    await box.initStorage;
    library = ShortplayLibraryService(
      storage: box,
      identity: () => user,
      historyEnabled: () => enabled,
    );
  }

  Future<void> close() async {
    library.onClose();
    await box.queue.add(() async {});
    await root.delete(recursive: true);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          null,
        );
  }
}

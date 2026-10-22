import 'dart:async';

import 'package:zhenhe/app/data/video_source_entity.dart';
import 'package:zhenhe/app_session.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    Get.testMode = true;
    Get.reset();
  });

  tearDown(Get.reset);

  test('并发等待影视源时只执行一轮资源加载', () async {
    final gate = Completer<void>();
    final session = _SourceTestSession(gate);

    final first = session.ensureVideoSourcesReady();
    final second = session.ensureVideoSourcesReady();
    await Future<void>.delayed(Duration.zero);

    expect(session.defaultLoadCount, 1);

    gate.complete();
    final results = await Future.wait(<Future<List<VideoSourceEntity>>>[
      first,
      second,
    ]);

    expect(results[0].single.name, '测试默认源');
    expect(results[1].single.name, '测试默认源');
    expect(session.defaultLoadCount, 1);
  });

  test('已有影视源时立即返回且不重复刷新', () async {
    final session = _SourceTestSession(Completer<void>())
      ..sources = <VideoSourceEntity>[
        VideoSourceEntity(
          name: '已有源',
          url: 'https://example.com/existing',
          flag: 0,
        ),
      ];

    final result = await session.ensureVideoSourcesReady();

    expect(result.single.name, '已有源');
    expect(session.defaultLoadCount, 0);
  });

  test('影视源加载失败会向搜索流程返回错误', () async {
    final session = _FailingSourceTestSession();

    await expectLater(
      session.ensureVideoSourcesReady(),
      throwsA(isA<StateError>()),
    );

    expect(session.sources, isEmpty);
  });

  test('用户关闭两类影视源时直接返回无源且不触发加载', () async {
    final session = _SourceTestSession(Completer<void>())
      ..isEnableDefaultSource.value = false
      ..isEnableCustomSource.value = false;

    final result = await session.ensureVideoSourcesReady();

    expect(result, isEmpty);
    expect(session.defaultLoadCount, 0);
  });

  test('普通搜索移除内存会员源，恢复 VIP 后重新拉取完整资源层级', () async {
    final session = _VipTierSourceTestSession()
      ..defaultSources = <VideoSourceEntity>[
        _source('普通源', vipOnly: false),
        _source('旧会员源', vipOnly: true),
      ]
      ..sources = <VideoSourceEntity>[
        _source('普通源', vipOnly: false),
        _source('旧会员源', vipOnly: true),
      ];

    final regularSources = await session.ensureVideoSourcesForSearch(
      allowVip: false,
    );

    expect(regularSources.map((source) => source.name), <String>['普通源']);
    expect(session.sources.map((source) => source.name), <String>['普通源']);
    expect(session.defaultSources.map((source) => source.name), <String>[
      '普通源',
    ]);

    final vipSources = await session.ensureVideoSourcesForSearch(
      allowVip: true,
    );

    expect(session.vipLoadCount, 1);
    expect(vipSources.map((source) => source.name), <String>['新会员源', '普通源']);
  });

  test('普通搜索首次加载显式使用普通资源层级，不依赖内存 VIP 状态', () async {
    final session = _VipTierSourceTestSession()..isVipUser.value = true;

    final regularSources = await session.ensureVideoSourcesForSearch(
      allowVip: false,
    );

    expect(session.requestedAccessTiers, <bool>[false]);
    expect(regularSources.every((source) => !source.vipOnly), isTrue);
  });
}

VideoSourceEntity _source(String name, {required bool vipOnly}) {
  return VideoSourceEntity(
    name: name,
    url: 'https://example.com/$name',
    flag: 0,
  )..vipOnly = vipOnly;
}

class _SourceTestSession extends AppSession {
  _SourceTestSession(this.gate);

  final Completer<void> gate;
  int defaultLoadCount = 0;

  @override
  bool isLogin() => true;

  @override
  Future<List<VideoSourceEntity>> fetchDefaultResource() async {
    defaultLoadCount++;
    await gate.future;
    defaultSources = <VideoSourceEntity>[
      VideoSourceEntity(
        name: '测试默认源',
        url: 'https://example.com/default',
        flag: 0,
      ),
    ];
    return defaultSources;
  }

  @override
  Future<List<VideoSourceEntity>> fetchCustomResource() async {
    customSources = <VideoSourceEntity>[];
    return customSources;
  }

  @override
  Future<void> refreshVipStatus() async {}

  @override
  Future<void> fetchConfig({int type = 0}) async {}
}

class _FailingSourceTestSession extends AppSession {
  @override
  Future<List<VideoSourceEntity>> fetchDefaultResource() {
    throw StateError('测试资源加载失败');
  }
}

class _VipTierSourceTestSession extends AppSession {
  int vipLoadCount = 0;
  final List<bool> requestedAccessTiers = <bool>[];

  @override
  bool isLogin() => true;

  @override
  Future<List<VideoSourceEntity>> fetchDefaultResourceForAccess({
    required bool allowVip,
  }) async {
    requestedAccessTiers.add(allowVip);
    if (allowVip) vipLoadCount++;
    defaultSources = <VideoSourceEntity>[
      _source('新会员源', vipOnly: true),
      _source('普通源', vipOnly: false),
    ];
    return defaultSources;
  }

  @override
  Future<List<VideoSourceEntity>> fetchCustomResource() async {
    customSources = <VideoSourceEntity>[];
    return customSources;
  }
}

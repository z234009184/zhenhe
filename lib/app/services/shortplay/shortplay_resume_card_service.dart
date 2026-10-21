import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import '../../data/shortplay/shortplay_playback_record.dart';
import '../playback/playback_resume_card_service.dart';
import '../playback/resume_card_bridge.dart';
import 'shortplay_library_service.dart';
export '../playback/resume_card_bridge.dart';

/// 保留短剧模块接口，系统展示与点击由全局共享编排器统一持有。
class ShortplayResumeCardService extends GetxService {
  ShortplayResumeCardService({
    required this.library,
    required ShortplayResumeCardBridge bridge,
    required Future<void> Function(ShortplayPlayerRequest, bool Function())
    navigate,
    PlaybackResumeCardService? sharedCore,
    DateTime Function()? now,
    String Function()? tokenFactory,
    Future<bool> Function()? requestPermission,
    void Function(String)? onNotice,
  }) : core =
           sharedCore ??
           PlaybackResumeCardService(
             bridge: bridge,
             store: MemoryResumeCardIndexStore(),
             sources: [source(library)],
             now: now,
             tokenFactory: tokenFactory,
             requestPermission: requestPermission,
             onNotice: onNotice,
             navigate: (target, isCurrent) =>
                 navigate(request(target), isCurrent),
           ),
       _ownsCore = sharedCore == null;
  final ShortplayLibraryService library;
  final PlaybackResumeCardService core;
  final bool _ownsCore;
  Object? _attachedOwner;
  RxString get notice => core.notice;
  static bool get supported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);
  static ResumeCardSource source(ShortplayLibraryService library) =>
      ResumeCardSource(
        kind: 'shortplay',
        identity: () => library.resumeIdentityKey,
        enabled: () => library.historyEnabled,
        revision: library.revision,
        legacyIndex: () => library.resumeCardIndex,
        resolve: (entry) {
          final id = entry['contentId'] ?? entry['seriesId'];
          final record = id is String ? library.resumeRecord(id) : null;
          if (record == null) return null;
          return ResumeCardTarget(
            kind: 'shortplay',
            contentId: record.series.id,
            record: record,
            extra: entry,
          );
        },
      );
  static ShortplayPlayerRequest request(ResumeCardTarget target) {
    final record = target.record as ShortplayPlaybackRecord;
    return ShortplayPlayerRequest(
      series: record.series,
      resumeRecord: record,
      offlineOnly: target.extra['offlineOnly'] == true,
      cachedDefinition: target.extra['cachedDefinition'] as String?,
    );
  }

  Future<void> initialize() => core.initialize();
  void setNavigationReady([bool ready = true]) =>
      core.setNavigationReady(ready);
  void attach(
    Object owner, {
    required Future<void> Function(ShortplayPlaybackRecord) resume,
  }) {
    _attachedOwner = owner;
    core.attach(
      owner,
      kind: 'shortplay',
      resume: (target) => resume(target.record as ShortplayPlaybackRecord),
    );
  }

  Future<void> detach(Object owner, {bool preserveResumeIntent = false}) async {
    final owned = core.owns(owner);
    final clearing = owned
        ? library.clearResumeCardIndex()
        : Future<void>.value();
    await core.detach(owner, preserveResumeIntent: preserveResumeIntent);
    await clearing;
  }

  Future<void> update(
    Object owner,
    ShortplayWatchSession session,
    ShortplayPlaybackRecord record, {
    bool offlineOnly = false,
    String? cachedDefinition,
  }) async {
    if (!library.isWatchSessionValid(session) ||
        library.resumeRecord(record.series.id)?.updatedAtMs !=
            record.updatedAtMs) {
      return;
    }
    await core.update(
      owner,
      ResumeCardSnapshot(
        kind: 'shortplay',
        contentId: record.series.id,
        partition: library.resumeIdentityKey,
        recordRevision: record.updatedAtMs,
        payload: {
          'title': record.series.title,
          'episodeNumber': record.episodeIndex + 1,
          if (record.series.cover != null)
            'coverUrl': record.series.cover.toString(),
        },
        extra: {
          'seriesId': record.series.id,
          'offlineOnly': offlineOnly,
          if (cachedDefinition != null) 'cachedDefinition': cachedDefinition,
        },
        isValid: () => library.isWatchSessionValid(session),
        persist: (entry) => library.saveResumeCardIndex(session, entry),
      ),
    );
  }

  Future<void> show(Object owner) => core.show(owner);
  void didChangeAppLifecycleState(AppLifecycleState state) =>
      core.didChangeAppLifecycleState(state);
  Future<void> invalidate({Object? owner, bool cancelResume = true}) async {
    final caller = owner ?? _attachedOwner;
    if (caller == null || !core.owns(caller)) return;
    final invalidating = core.invalidate(cancelResume: cancelResume);
    await library.clearResumeCardIndex();
    await invalidating;
  }

  Future<void> flush() => core.flush();
  Future<void> close() async {
    if (_ownsCore) await core.close();
  }

  @override
  void onClose() {
    unawaited(close());
    super.onClose();
  }
}

import '../../data/movie_detail_entity.dart';
import '../history_service.dart';
import 'playback_resume_card_service.dart';

abstract final class VideoResumeCardSource {
  static ResumeCardSource source(HistoryService history) => ResumeCardSource(
    kind: 'video',
    identity: () => history.resumeIdentityKey,
    enabled: () => true,
    revision: history.revision,
    resolve: (entry) {
      final id = entry['contentId'];
      final record = id is String ? history.readResumeRecord(id) : null;
      return record == null
          ? null
          : ResumeCardTarget(
              kind: 'video',
              contentId: id as String,
              record: record,
              extra: entry,
            );
    },
  );
  static MovieDetailEntity movie(ResumeCardTarget target) =>
      target.record as MovieDetailEntity;
}

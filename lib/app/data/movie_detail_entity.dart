import 'dart:convert';
import 'package:zhenhe/app/utils/extension.dart';
import 'package:zhenhe/generated/json/base/json_field.dart';
import 'package:zhenhe/generated/json/movie_detail_entity.g.dart';

@JsonSerializable()
class MovieDetailEntity {
  @JSONField(name: "vod_id")
  int? vodId;
  @JSONField(name: "type_id")
  int? typeId;
  @JSONField(name: "type_id_1")
  int? typeId1;
  @JSONField(name: "group_id")
  int? groupId;
  @JSONField(name: "vod_name")
  String? vodName;
  @JSONField(name: "vod_sub")
  String? vodSub;
  @JSONField(name: "vod_en")
  String? vodEn;
  @JSONField(name: "vod_status")
  int? vodStatus;
  @JSONField(name: "vod_letter")
  String? vodLetter;
  @JSONField(name: "vod_color")
  String? vodColor;
  @JSONField(name: "vod_tag")
  String? vodTag;
  @JSONField(name: "vod_class")
  String? vodClass;
  @JSONField(name: "vod_pic")
  String? vodPic;
  @JSONField(name: "vod_pic_thumb")
  String? vodPicThumb;
  @JSONField(name: "vod_pic_slide")
  String? vodPicSlide;
  @JSONField(name: "vod_actor")
  String? vodActor;
  @JSONField(name: "vod_director")
  String? vodDirector;
  @JSONField(name: "vod_writer")
  String? vodWriter;
  @JSONField(name: "vod_behind")
  String? vodBehind;
  @JSONField(name: "vod_blurb")
  String? vodBlurb;
  @JSONField(name: "vod_remarks")
  String? vodRemarks;
  @JSONField(name: "vod_pubdate")
  String? vodPubdate;
  @JSONField(name: "vod_total")
  int? vodTotal;
  @JSONField(name: "vod_serial")
  String? vodSerial;
  @JSONField(name: "vod_tv")
  String? vodTv;
  @JSONField(name: "vod_weekday")
  String? vodWeekday;
  @JSONField(name: "vod_area")
  String? vodArea;
  @JSONField(name: "vod_lang")
  String? vodLang;
  @JSONField(name: "vod_year")
  String? vodYear;
  @JSONField(name: "vod_version")
  String? vodVersion;
  @JSONField(name: "vod_state")
  String? vodState;
  @JSONField(name: "vod_author")
  String? vodAuthor;
  @JSONField(name: "vod_jumpurl")
  String? vodJumpurl;
  @JSONField(name: "vod_tpl")
  String? vodTpl;
  @JSONField(name: "vod_tpl_play")
  String? vodTplPlay;
  @JSONField(name: "vod_tpl_down")
  String? vodTplDown;
  @JSONField(name: "vod_isend")
  int? vodIsend;
  @JSONField(name: "vod_lock")
  int? vodLock;
  @JSONField(name: "vod_level")
  int? vodLevel;
  @JSONField(name: "vod_points_play")
  int? vodPointsPlay;
  @JSONField(name: "vod_points_down")
  int? vodPointsDown;
  @JSONField(name: "vod_hits")
  int? vodHits;
  @JSONField(name: "vod_hits_day")
  int? vodHitsDay;
  @JSONField(name: "vod_hits_week")
  int? vodHitsWeek;
  @JSONField(name: "vod_hits_month")
  int? vodHitsMonth;
  @JSONField(name: "vod_duration")
  String? vodDuration;
  @JSONField(name: "vod_up")
  int? vodUp;
  @JSONField(name: "vod_down")
  int? vodDown;
  @JSONField(name: "vod_score")
  String? vodScore;
  @JSONField(name: "vod_score_all")
  int? vodScoreAll;
  @JSONField(name: "vod_score_num")
  int? vodScoreNum;
  @JSONField(name: "vod_time")
  String? vodTime;
  @JSONField(name: "vod_time_add")
  int? vodTimeAdd;
  @JSONField(name: "vod_time_hits")
  int? vodTimeHits;
  @JSONField(name: "vod_time_make")
  int? vodTimeMake;
  @JSONField(name: "vod_trysee")
  int? vodTrysee;
  @JSONField(name: "vod_douban_id")
  int? vodDoubanId;
  @JSONField(name: "vod_douban_score")
  String? vodDoubanScore;
  @JSONField(name: "vod_reurl")
  String? vodReurl;
  @JSONField(name: "vod_rel_vod")
  String? vodRelVod;
  @JSONField(name: "vod_rel_art")
  String? vodRelArt;
  @JSONField(name: "vod_content")
  String? vodContent;
  @JSONField(name: "vod_play_from")
  String? vodPlayFrom;
  @JSONField(name: "vod_play_server")
  String? vodPlayServer;
  @JSONField(name: "vod_play_note")
  String? vodPlayNote;
  @JSONField(name: "vod_play_url")
  String? vodPlayUrl;
  @JSONField(name: "vod_down_from")
  String? vodDownFrom;
  @JSONField(name: "vod_down_server")
  String? vodDownServer;
  @JSONField(name: "vod_down_note")
  String? vodDownNote;
  @JSONField(name: "vod_down_url")
  String? vodDownUrl;
  @JSONField(name: "vod_pic_screenshot")
  String? vodPicScreenshot;
  @JSONField(name: "vod_plot")
  int? vodPlot;
  @JSONField(name: "vod_plot_name")
  String? vodPlotName;
  @JSONField(name: "vod_plot_detail")
  String? vodPlotDetail;
  @JSONField(name: "vod_pwd")
  String? vodPwd;
  @JSONField(name: "vod_pwd_url")
  String? vodPwdUrl;
  @JSONField(name: "vod_pwd_play")
  String? vodPwdPlay;
  @JSONField(name: "vod_pwd_play_url")
  String? vodPwdPlayUrl;
  @JSONField(name: "vod_pwd_down")
  String? vodPwdDown;
  @JSONField(name: "vod_pwd_down_url")
  String? vodPwdDownUrl;
  @JSONField(name: "vod_copyright")
  int? vodCopyright;
  @JSONField(name: "vod_points")
  int? vodPoints;
  @JSONField(name: "type_name")
  String? typeName;
  @JSONField(serialize: false, deserialize: false)
  List<MovieEpisodeEntity> episodeList = [];

  // 以下是扩展字段

  // 此影视对应的资源渠道名称如(卧龙资源)
  String sourceName = '';
  // 此影视对应的资源渠道地址
  String sourceUrl = '';
  // 标识表示此资源的类型
  int flag = 0;
  // 解析地址 有些视频可以通过解析地址拼接上视频的真实地址可以返回网页的播放器来播放此视频
  String jxUrl = '';
  // 当前资源源对应的弹幕解析地址
  String danmakuApiUrl = '';

  // 历史纪录缓存使用
  // 历史记录时间
  int historyTime = 0;
  // 历史记录播放的剧集索引
  int historyPlayIndex = 0;
  // 历史播放进度位置
  int historyPosition = 0;
  // 历史此视频总时长
  int historyDuration = 10;
  // 是否是短剧（用于历史记录跳转时区分）
  bool isShortDrama = false;
  // 短剧后台配置中的稳定源 code，避免把解析凭证写入历史。
  String shortDramaSourceCode = '';

  // 下载相关使用
  // 下载的剧集索引
  int downloadEpisodeIndex = 0;
  // 下载的时间
  int downloadTime = 0;
  // 下载状态 0未下载, 1下载中 2暂停 3下载完成
  int downloadStatus = 0;
  // 下载进度
  double downloadProgress = 0;

  MovieDetailEntity();

  String get key {
    final list = getEpisodeList();
    if (downloadEpisodeIndex >= 0 && downloadEpisodeIndex < list.length) {
      String url = list[downloadEpisodeIndex].url;
      return url;
    } else {
      return '${sourceName}_${vodId}_$downloadEpisodeIndex';
    }
  }

  MovieDetailEntity copy() {
    Map<String, dynamic> map = toJson();
    MovieDetailEntity entity = MovieDetailEntity.fromJson(map);
    return entity;
  }

  factory MovieDetailEntity.fromJson(Map<String, dynamic> json) =>
      $MovieDetailEntityFromJson(json);

  Map<String, dynamic> toJson() => $MovieDetailEntityToJson(this);

  @override
  String toString() {
    return jsonEncode(this);
  }

  /// 解析获取所有剧集
  List<MovieEpisodeEntity> getEpisodeList() {
    if (vodPlayUrl == null) return [];
    if (this.episodeList.isNotEmpty) return this.episodeList;
    String playUrl = (vodPlayUrl ?? '').trimAll();

    // 如果有多个播放源，需要选择正确的源（跳过密文源）
    if (vodPlayNote != null &&
        vodPlayNote!.isNotEmpty &&
        vodPlayFrom != null &&
        vodPlayFrom!.isNotEmpty) {
      List<String> typeNames = vodPlayFrom!.split(vodPlayNote!);
      List<String> urls = vodPlayUrl!.split(vodPlayNote!);

      // 遍历所有源，找到第一个包含 .html 或 .m3u8 的有效源
      for (int i = 0; i < urls.length && i < typeNames.length; i++) {
        String sourceUrl = urls[i].trimAll();
        if (sourceUrl.isEmpty) continue;

        // 检查这个源的第一个剧集URL，判断是否是有效源
        final firstEpisode = sourceUrl
            .split('#')
            .where((e) => e.isNotEmpty)
            .firstOrNull;
        if (firstEpisode != null) {
          final firstUrl = firstEpisode.split(r'$').lastOrNull ?? '';
          // 跳过密文源（既不包含 .html 也不包含 .m3u8）
          if (firstUrl.contains('.html') || firstUrl.contains('.m3u8')) {
            playUrl = sourceUrl;
            break;
          }
        }
      }
    }

    var splitEpisodeString = '#';
    if (playUrl.isEmpty) {
      return [];
    }
    playUrl = playUrl.trimAll();
    final episodeListMap = playUrl
        .split(splitEpisodeString)
        .where((element) => element.isNotEmpty)
        .toList();
    List<MovieEpisodeEntity> episodeList = episodeListMap
        .map<MovieEpisodeEntity>((e) {
          List<String> episodeItem = e.split(r'$');
          MovieEpisodeEntity episode = MovieEpisodeEntity();
          episode.name = episodeItem.first;
          episode.url = episodeItem.last;
          return episode;
        })
        .toList();
    this.episodeList = episodeList;
    return this.episodeList;
  }
}

/// 影视剧集model
class MovieEpisodeEntity {
  bool selected = false;
  String name = '';
  String url = '';
}

class MovieDetailRefreshResult {
  final MovieDetailEntity movieEntity;
  final int activeEpisodeIndex;

  const MovieDetailRefreshResult({
    required this.movieEntity,
    required this.activeEpisodeIndex,
  });
}

MovieDetailRefreshResult mergeMovieDetailWithLatest({
  required MovieDetailEntity currentEntity,
  required MovieDetailEntity latestEntity,
  required int currentPlayIndex,
}) {
  final currentEpisodes = currentEntity.getEpisodeList();
  final latestEpisodes = latestEntity.getEpisodeList();

  latestEntity.sourceName = currentEntity.sourceName;
  latestEntity.sourceUrl = currentEntity.sourceUrl;
  latestEntity.flag = currentEntity.flag;
  latestEntity.jxUrl = currentEntity.jxUrl;
  latestEntity.danmakuApiUrl = currentEntity.danmakuApiUrl;
  latestEntity.vodReurl = (latestEntity.vodReurl ?? '').isNotEmpty
      ? latestEntity.vodReurl
      : currentEntity.vodReurl;
  latestEntity.vodDoubanId ??= currentEntity.vodDoubanId;
  latestEntity.vodDoubanScore = (latestEntity.vodDoubanScore ?? '').isNotEmpty
      ? latestEntity.vodDoubanScore
      : currentEntity.vodDoubanScore;

  latestEntity.historyTime = currentEntity.historyTime;
  latestEntity.historyPlayIndex = mapMovieEpisodeIndex(
    currentEpisodes: currentEpisodes,
    latestEpisodes: latestEpisodes,
    previousIndex: currentEntity.historyPlayIndex,
  );
  latestEntity.historyPosition = currentEntity.historyPosition;
  latestEntity.historyDuration = currentEntity.historyDuration;
  latestEntity.isShortDrama = currentEntity.isShortDrama;
  if (currentEntity.shortDramaSourceCode.isNotEmpty) {
    latestEntity.shortDramaSourceCode = currentEntity.shortDramaSourceCode;
  }

  latestEntity.downloadEpisodeIndex = mapMovieEpisodeIndex(
    currentEpisodes: currentEpisodes,
    latestEpisodes: latestEpisodes,
    previousIndex: currentEntity.downloadEpisodeIndex,
  );
  latestEntity.downloadTime = currentEntity.downloadTime;
  latestEntity.downloadStatus = currentEntity.downloadStatus;
  latestEntity.downloadProgress = currentEntity.downloadProgress;

  return MovieDetailRefreshResult(
    movieEntity: latestEntity,
    activeEpisodeIndex: mapMovieEpisodeIndex(
      currentEpisodes: currentEpisodes,
      latestEpisodes: latestEpisodes,
      previousIndex: currentPlayIndex,
    ),
  );
}

int mapMovieEpisodeIndex({
  required List<MovieEpisodeEntity> currentEpisodes,
  required List<MovieEpisodeEntity> latestEpisodes,
  required int previousIndex,
}) {
  if (latestEpisodes.isEmpty) {
    return 0;
  }

  if (currentEpisodes.isEmpty) {
    return _clampEpisodeIndex(previousIndex, latestEpisodes.length);
  }

  final safeIndex = _clampEpisodeIndex(previousIndex, currentEpisodes.length);
  final currentEpisode = currentEpisodes[safeIndex];
  final currentName = _normalizeEpisodeToken(currentEpisode.name);
  final currentUrl = _normalizeEpisodeToken(currentEpisode.url);

  if (currentName.isNotEmpty && currentUrl.isNotEmpty) {
    final mappedIndex = latestEpisodes.indexWhere(
      (episode) =>
          _normalizeEpisodeToken(episode.name) == currentName &&
          _normalizeEpisodeToken(episode.url) == currentUrl,
    );
    if (mappedIndex != -1) {
      return mappedIndex;
    }
  }

  if (currentName.isNotEmpty) {
    final mappedIndex = latestEpisodes.indexWhere(
      (episode) => _normalizeEpisodeToken(episode.name) == currentName,
    );
    if (mappedIndex != -1) {
      return mappedIndex;
    }
  }

  if (currentUrl.isNotEmpty) {
    final mappedIndex = latestEpisodes.indexWhere(
      (episode) => _normalizeEpisodeToken(episode.url) == currentUrl,
    );
    if (mappedIndex != -1) {
      return mappedIndex;
    }
  }

  return _clampEpisodeIndex(safeIndex, latestEpisodes.length);
}

int _clampEpisodeIndex(int index, int length) {
  if (length <= 0) {
    return 0;
  }
  if (index < 0) {
    return 0;
  }
  if (index >= length) {
    return length - 1;
  }
  return index;
}

String _normalizeEpisodeToken(String value) {
  return value.trimAll().toLowerCase();
}

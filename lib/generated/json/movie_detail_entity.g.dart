import 'package:zhenhe/generated/json/base/json_convert_content.dart';
import 'package:zhenhe/app/data/movie_detail_entity.dart';

MovieDetailEntity $MovieDetailEntityFromJson(Map<String, dynamic> json) {
  final MovieDetailEntity movieDetailEntity = MovieDetailEntity();
  final int? vodId = jsonConvert.convert<int>(json['vod_id']);
  if (vodId != null) {
    movieDetailEntity.vodId = vodId;
  }
  final int? typeId = jsonConvert.convert<int>(json['type_id']);
  if (typeId != null) {
    movieDetailEntity.typeId = typeId;
  }
  final int? typeId1 = jsonConvert.convert<int>(json['type_id_1']);
  if (typeId1 != null) {
    movieDetailEntity.typeId1 = typeId1;
  }
  final int? groupId = jsonConvert.convert<int>(json['group_id']);
  if (groupId != null) {
    movieDetailEntity.groupId = groupId;
  }
  final String? vodName = jsonConvert.convert<String>(json['vod_name']);
  if (vodName != null) {
    movieDetailEntity.vodName = vodName;
  }
  final String? vodSub = jsonConvert.convert<String>(json['vod_sub']);
  if (vodSub != null) {
    movieDetailEntity.vodSub = vodSub;
  }
  final String? vodEn = jsonConvert.convert<String>(json['vod_en']);
  if (vodEn != null) {
    movieDetailEntity.vodEn = vodEn;
  }
  final int? vodStatus = jsonConvert.convert<int>(json['vod_status']);
  if (vodStatus != null) {
    movieDetailEntity.vodStatus = vodStatus;
  }
  final String? vodLetter = jsonConvert.convert<String>(json['vod_letter']);
  if (vodLetter != null) {
    movieDetailEntity.vodLetter = vodLetter;
  }
  final String? vodColor = jsonConvert.convert<String>(json['vod_color']);
  if (vodColor != null) {
    movieDetailEntity.vodColor = vodColor;
  }
  final String? vodTag = jsonConvert.convert<String>(json['vod_tag']);
  if (vodTag != null) {
    movieDetailEntity.vodTag = vodTag;
  }
  final String? vodClass = jsonConvert.convert<String>(json['vod_class']);
  if (vodClass != null) {
    movieDetailEntity.vodClass = vodClass;
  }
  final String? vodPic = jsonConvert.convert<String>(json['vod_pic']);
  if (vodPic != null) {
    movieDetailEntity.vodPic = vodPic;
  }
  final String? vodPicThumb = jsonConvert.convert<String>(
    json['vod_pic_thumb'],
  );
  if (vodPicThumb != null) {
    movieDetailEntity.vodPicThumb = vodPicThumb;
  }
  final String? vodPicSlide = jsonConvert.convert<String>(
    json['vod_pic_slide'],
  );
  if (vodPicSlide != null) {
    movieDetailEntity.vodPicSlide = vodPicSlide;
  }
  final String? vodActor = jsonConvert.convert<String>(json['vod_actor']);
  if (vodActor != null) {
    movieDetailEntity.vodActor = vodActor;
  }
  final String? vodDirector = jsonConvert.convert<String>(json['vod_director']);
  if (vodDirector != null) {
    movieDetailEntity.vodDirector = vodDirector;
  }
  final String? vodWriter = jsonConvert.convert<String>(json['vod_writer']);
  if (vodWriter != null) {
    movieDetailEntity.vodWriter = vodWriter;
  }
  final String? vodBehind = jsonConvert.convert<String>(json['vod_behind']);
  if (vodBehind != null) {
    movieDetailEntity.vodBehind = vodBehind;
  }
  final String? vodBlurb = jsonConvert.convert<String>(json['vod_blurb']);
  if (vodBlurb != null) {
    movieDetailEntity.vodBlurb = vodBlurb;
  }
  final String? vodRemarks = jsonConvert.convert<String>(json['vod_remarks']);
  if (vodRemarks != null) {
    movieDetailEntity.vodRemarks = vodRemarks;
  }
  final String? vodPubdate = jsonConvert.convert<String>(json['vod_pubdate']);
  if (vodPubdate != null) {
    movieDetailEntity.vodPubdate = vodPubdate;
  }
  final int? vodTotal = jsonConvert.convert<int>(json['vod_total']);
  if (vodTotal != null) {
    movieDetailEntity.vodTotal = vodTotal;
  }
  final String? vodSerial = jsonConvert.convert<String>(json['vod_serial']);
  if (vodSerial != null) {
    movieDetailEntity.vodSerial = vodSerial;
  }
  final String? vodTv = jsonConvert.convert<String>(json['vod_tv']);
  if (vodTv != null) {
    movieDetailEntity.vodTv = vodTv;
  }
  final String? vodWeekday = jsonConvert.convert<String>(json['vod_weekday']);
  if (vodWeekday != null) {
    movieDetailEntity.vodWeekday = vodWeekday;
  }
  final String? vodArea = jsonConvert.convert<String>(json['vod_area']);
  if (vodArea != null) {
    movieDetailEntity.vodArea = vodArea;
  }
  final String? vodLang = jsonConvert.convert<String>(json['vod_lang']);
  if (vodLang != null) {
    movieDetailEntity.vodLang = vodLang;
  }
  final String? vodYear = jsonConvert.convert<String>(json['vod_year']);
  if (vodYear != null) {
    movieDetailEntity.vodYear = vodYear;
  }
  final String? vodVersion = jsonConvert.convert<String>(json['vod_version']);
  if (vodVersion != null) {
    movieDetailEntity.vodVersion = vodVersion;
  }
  final String? vodState = jsonConvert.convert<String>(json['vod_state']);
  if (vodState != null) {
    movieDetailEntity.vodState = vodState;
  }
  final String? vodAuthor = jsonConvert.convert<String>(json['vod_author']);
  if (vodAuthor != null) {
    movieDetailEntity.vodAuthor = vodAuthor;
  }
  final String? vodJumpurl = jsonConvert.convert<String>(json['vod_jumpurl']);
  if (vodJumpurl != null) {
    movieDetailEntity.vodJumpurl = vodJumpurl;
  }
  final String? vodTpl = jsonConvert.convert<String>(json['vod_tpl']);
  if (vodTpl != null) {
    movieDetailEntity.vodTpl = vodTpl;
  }
  final String? vodTplPlay = jsonConvert.convert<String>(json['vod_tpl_play']);
  if (vodTplPlay != null) {
    movieDetailEntity.vodTplPlay = vodTplPlay;
  }
  final String? vodTplDown = jsonConvert.convert<String>(json['vod_tpl_down']);
  if (vodTplDown != null) {
    movieDetailEntity.vodTplDown = vodTplDown;
  }
  final int? vodIsend = jsonConvert.convert<int>(json['vod_isend']);
  if (vodIsend != null) {
    movieDetailEntity.vodIsend = vodIsend;
  }
  final int? vodLock = jsonConvert.convert<int>(json['vod_lock']);
  if (vodLock != null) {
    movieDetailEntity.vodLock = vodLock;
  }
  final int? vodLevel = jsonConvert.convert<int>(json['vod_level']);
  if (vodLevel != null) {
    movieDetailEntity.vodLevel = vodLevel;
  }
  final int? vodPointsPlay = jsonConvert.convert<int>(json['vod_points_play']);
  if (vodPointsPlay != null) {
    movieDetailEntity.vodPointsPlay = vodPointsPlay;
  }
  final int? vodPointsDown = jsonConvert.convert<int>(json['vod_points_down']);
  if (vodPointsDown != null) {
    movieDetailEntity.vodPointsDown = vodPointsDown;
  }
  final int? vodHits = jsonConvert.convert<int>(json['vod_hits']);
  if (vodHits != null) {
    movieDetailEntity.vodHits = vodHits;
  }
  final int? vodHitsDay = jsonConvert.convert<int>(json['vod_hits_day']);
  if (vodHitsDay != null) {
    movieDetailEntity.vodHitsDay = vodHitsDay;
  }
  final int? vodHitsWeek = jsonConvert.convert<int>(json['vod_hits_week']);
  if (vodHitsWeek != null) {
    movieDetailEntity.vodHitsWeek = vodHitsWeek;
  }
  final int? vodHitsMonth = jsonConvert.convert<int>(json['vod_hits_month']);
  if (vodHitsMonth != null) {
    movieDetailEntity.vodHitsMonth = vodHitsMonth;
  }
  final String? vodDuration = jsonConvert.convert<String>(json['vod_duration']);
  if (vodDuration != null) {
    movieDetailEntity.vodDuration = vodDuration;
  }
  final int? vodUp = jsonConvert.convert<int>(json['vod_up']);
  if (vodUp != null) {
    movieDetailEntity.vodUp = vodUp;
  }
  final int? vodDown = jsonConvert.convert<int>(json['vod_down']);
  if (vodDown != null) {
    movieDetailEntity.vodDown = vodDown;
  }
  final String? vodScore = jsonConvert.convert<String>(json['vod_score']);
  if (vodScore != null) {
    movieDetailEntity.vodScore = vodScore;
  }
  final int? vodScoreAll = jsonConvert.convert<int>(json['vod_score_all']);
  if (vodScoreAll != null) {
    movieDetailEntity.vodScoreAll = vodScoreAll;
  }
  final int? vodScoreNum = jsonConvert.convert<int>(json['vod_score_num']);
  if (vodScoreNum != null) {
    movieDetailEntity.vodScoreNum = vodScoreNum;
  }
  final String? vodTime = jsonConvert.convert<String>(json['vod_time']);
  if (vodTime != null) {
    movieDetailEntity.vodTime = vodTime;
  }
  final int? vodTimeAdd = jsonConvert.convert<int>(json['vod_time_add']);
  if (vodTimeAdd != null) {
    movieDetailEntity.vodTimeAdd = vodTimeAdd;
  }
  final int? vodTimeHits = jsonConvert.convert<int>(json['vod_time_hits']);
  if (vodTimeHits != null) {
    movieDetailEntity.vodTimeHits = vodTimeHits;
  }
  final int? vodTimeMake = jsonConvert.convert<int>(json['vod_time_make']);
  if (vodTimeMake != null) {
    movieDetailEntity.vodTimeMake = vodTimeMake;
  }
  final int? vodTrysee = jsonConvert.convert<int>(json['vod_trysee']);
  if (vodTrysee != null) {
    movieDetailEntity.vodTrysee = vodTrysee;
  }
  final int? vodDoubanId = jsonConvert.convert<int>(json['vod_douban_id']);
  if (vodDoubanId != null) {
    movieDetailEntity.vodDoubanId = vodDoubanId;
  }
  final String? vodDoubanScore = jsonConvert.convert<String>(
    json['vod_douban_score'],
  );
  if (vodDoubanScore != null) {
    movieDetailEntity.vodDoubanScore = vodDoubanScore;
  }
  final String? vodReurl = jsonConvert.convert<String>(json['vod_reurl']);
  if (vodReurl != null) {
    movieDetailEntity.vodReurl = vodReurl;
  }
  final String? vodRelVod = jsonConvert.convert<String>(json['vod_rel_vod']);
  if (vodRelVod != null) {
    movieDetailEntity.vodRelVod = vodRelVod;
  }
  final String? vodRelArt = jsonConvert.convert<String>(json['vod_rel_art']);
  if (vodRelArt != null) {
    movieDetailEntity.vodRelArt = vodRelArt;
  }
  final String? vodContent = jsonConvert.convert<String>(json['vod_content']);
  if (vodContent != null) {
    movieDetailEntity.vodContent = vodContent;
  }
  final String? vodPlayFrom = jsonConvert.convert<String>(
    json['vod_play_from'],
  );
  if (vodPlayFrom != null) {
    movieDetailEntity.vodPlayFrom = vodPlayFrom;
  }
  final String? vodPlayServer = jsonConvert.convert<String>(
    json['vod_play_server'],
  );
  if (vodPlayServer != null) {
    movieDetailEntity.vodPlayServer = vodPlayServer;
  }
  final String? vodPlayNote = jsonConvert.convert<String>(
    json['vod_play_note'],
  );
  if (vodPlayNote != null) {
    movieDetailEntity.vodPlayNote = vodPlayNote;
  }
  final String? vodPlayUrl = jsonConvert.convert<String>(json['vod_play_url']);
  if (vodPlayUrl != null) {
    movieDetailEntity.vodPlayUrl = vodPlayUrl;
  }
  final String? vodDownFrom = jsonConvert.convert<String>(
    json['vod_down_from'],
  );
  if (vodDownFrom != null) {
    movieDetailEntity.vodDownFrom = vodDownFrom;
  }
  final String? vodDownServer = jsonConvert.convert<String>(
    json['vod_down_server'],
  );
  if (vodDownServer != null) {
    movieDetailEntity.vodDownServer = vodDownServer;
  }
  final String? vodDownNote = jsonConvert.convert<String>(
    json['vod_down_note'],
  );
  if (vodDownNote != null) {
    movieDetailEntity.vodDownNote = vodDownNote;
  }
  final String? vodDownUrl = jsonConvert.convert<String>(json['vod_down_url']);
  if (vodDownUrl != null) {
    movieDetailEntity.vodDownUrl = vodDownUrl;
  }
  final String? vodPicScreenshot = jsonConvert.convert<String>(
    json['vod_pic_screenshot'],
  );
  if (vodPicScreenshot != null) {
    movieDetailEntity.vodPicScreenshot = vodPicScreenshot;
  }
  final int? vodPlot = jsonConvert.convert<int>(json['vod_plot']);
  if (vodPlot != null) {
    movieDetailEntity.vodPlot = vodPlot;
  }
  final String? vodPlotName = jsonConvert.convert<String>(
    json['vod_plot_name'],
  );
  if (vodPlotName != null) {
    movieDetailEntity.vodPlotName = vodPlotName;
  }
  final String? vodPlotDetail = jsonConvert.convert<String>(
    json['vod_plot_detail'],
  );
  if (vodPlotDetail != null) {
    movieDetailEntity.vodPlotDetail = vodPlotDetail;
  }
  final String? vodPwd = jsonConvert.convert<String>(json['vod_pwd']);
  if (vodPwd != null) {
    movieDetailEntity.vodPwd = vodPwd;
  }
  final String? vodPwdUrl = jsonConvert.convert<String>(json['vod_pwd_url']);
  if (vodPwdUrl != null) {
    movieDetailEntity.vodPwdUrl = vodPwdUrl;
  }
  final String? vodPwdPlay = jsonConvert.convert<String>(json['vod_pwd_play']);
  if (vodPwdPlay != null) {
    movieDetailEntity.vodPwdPlay = vodPwdPlay;
  }
  final String? vodPwdPlayUrl = jsonConvert.convert<String>(
    json['vod_pwd_play_url'],
  );
  if (vodPwdPlayUrl != null) {
    movieDetailEntity.vodPwdPlayUrl = vodPwdPlayUrl;
  }
  final String? vodPwdDown = jsonConvert.convert<String>(json['vod_pwd_down']);
  if (vodPwdDown != null) {
    movieDetailEntity.vodPwdDown = vodPwdDown;
  }
  final String? vodPwdDownUrl = jsonConvert.convert<String>(
    json['vod_pwd_down_url'],
  );
  if (vodPwdDownUrl != null) {
    movieDetailEntity.vodPwdDownUrl = vodPwdDownUrl;
  }
  final int? vodCopyright = jsonConvert.convert<int>(json['vod_copyright']);
  if (vodCopyright != null) {
    movieDetailEntity.vodCopyright = vodCopyright;
  }
  final int? vodPoints = jsonConvert.convert<int>(json['vod_points']);
  if (vodPoints != null) {
    movieDetailEntity.vodPoints = vodPoints;
  }
  final String? typeName = jsonConvert.convert<String>(json['type_name']);
  if (typeName != null) {
    movieDetailEntity.typeName = typeName;
  }
  final String? sourceName = jsonConvert.convert<String>(json['sourceName']);
  if (sourceName != null) {
    movieDetailEntity.sourceName = sourceName;
  }
  final String? sourceUrl = jsonConvert.convert<String>(json['sourceUrl']);
  if (sourceUrl != null) {
    movieDetailEntity.sourceUrl = sourceUrl;
  }
  final int? flag = jsonConvert.convert<int>(json['flag']);
  if (flag != null) {
    movieDetailEntity.flag = flag;
  }
  final String? jxUrl = jsonConvert.convert<String>(json['jxUrl']);
  if (jxUrl != null) {
    movieDetailEntity.jxUrl = jxUrl;
  }
  final String? danmakuApiUrl =
      jsonConvert.convert<String>(json['danmakuApiUrl']) ??
      jsonConvert.convert<String>(json['danmaku_api_url']);
  if (danmakuApiUrl != null) {
    movieDetailEntity.danmakuApiUrl = danmakuApiUrl;
  }
  final int? historyTime = jsonConvert.convert<int>(json['historyTime']);
  if (historyTime != null) {
    movieDetailEntity.historyTime = historyTime;
  }
  final int? historyPlayIndex = jsonConvert.convert<int>(
    json['historyPlayIndex'],
  );
  if (historyPlayIndex != null) {
    movieDetailEntity.historyPlayIndex = historyPlayIndex;
  }
  final int? historyPosition = jsonConvert.convert<int>(
    json['historyPosition'],
  );
  if (historyPosition != null) {
    movieDetailEntity.historyPosition = historyPosition;
  }
  final int? historyDuration = jsonConvert.convert<int>(
    json['historyDuration'],
  );
  if (historyDuration != null) {
    movieDetailEntity.historyDuration = historyDuration;
  }
  final bool? isShortDrama =
      jsonConvert.convert<bool>(json['isShortDrama']) ??
      jsonConvert.convert<bool>(json['is_short_drama']);
  if (isShortDrama != null) {
    movieDetailEntity.isShortDrama = isShortDrama;
  }
  final String? shortDramaSourceCode =
      jsonConvert.convert<String>(json['shortDramaSourceCode']) ??
      jsonConvert.convert<String>(json['short_drama_source_code']);
  if (shortDramaSourceCode != null) {
    movieDetailEntity.shortDramaSourceCode = shortDramaSourceCode;
  }
  final int? downloadEpisodeIndex = jsonConvert.convert<int>(
    json['downloadEpisodeIndex'],
  );
  if (downloadEpisodeIndex != null) {
    movieDetailEntity.downloadEpisodeIndex = downloadEpisodeIndex;
  }
  final int? downloadTime = jsonConvert.convert<int>(json['downloadTime']);
  if (downloadTime != null) {
    movieDetailEntity.downloadTime = downloadTime;
  }
  final int? downloadStatus = jsonConvert.convert<int>(json['downloadStatus']);
  if (downloadStatus != null) {
    movieDetailEntity.downloadStatus = downloadStatus;
  }
  final double? downloadProgress = jsonConvert.convert<double>(
    json['downloadProgress'],
  );
  if (downloadProgress != null) {
    movieDetailEntity.downloadProgress = downloadProgress;
  }
  return movieDetailEntity;
}

Map<String, dynamic> $MovieDetailEntityToJson(MovieDetailEntity entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['vod_id'] = entity.vodId;
  data['type_id'] = entity.typeId;
  data['type_id_1'] = entity.typeId1;
  data['group_id'] = entity.groupId;
  data['vod_name'] = entity.vodName;
  data['vod_sub'] = entity.vodSub;
  data['vod_en'] = entity.vodEn;
  data['vod_status'] = entity.vodStatus;
  data['vod_letter'] = entity.vodLetter;
  data['vod_color'] = entity.vodColor;
  data['vod_tag'] = entity.vodTag;
  data['vod_class'] = entity.vodClass;
  data['vod_pic'] = entity.vodPic;
  data['vod_pic_thumb'] = entity.vodPicThumb;
  data['vod_pic_slide'] = entity.vodPicSlide;
  data['vod_actor'] = entity.vodActor;
  data['vod_director'] = entity.vodDirector;
  data['vod_writer'] = entity.vodWriter;
  data['vod_behind'] = entity.vodBehind;
  data['vod_blurb'] = entity.vodBlurb;
  data['vod_remarks'] = entity.vodRemarks;
  data['vod_pubdate'] = entity.vodPubdate;
  data['vod_total'] = entity.vodTotal;
  data['vod_serial'] = entity.vodSerial;
  data['vod_tv'] = entity.vodTv;
  data['vod_weekday'] = entity.vodWeekday;
  data['vod_area'] = entity.vodArea;
  data['vod_lang'] = entity.vodLang;
  data['vod_year'] = entity.vodYear;
  data['vod_version'] = entity.vodVersion;
  data['vod_state'] = entity.vodState;
  data['vod_author'] = entity.vodAuthor;
  data['vod_jumpurl'] = entity.vodJumpurl;
  data['vod_tpl'] = entity.vodTpl;
  data['vod_tpl_play'] = entity.vodTplPlay;
  data['vod_tpl_down'] = entity.vodTplDown;
  data['vod_isend'] = entity.vodIsend;
  data['vod_lock'] = entity.vodLock;
  data['vod_level'] = entity.vodLevel;
  data['vod_points_play'] = entity.vodPointsPlay;
  data['vod_points_down'] = entity.vodPointsDown;
  data['vod_hits'] = entity.vodHits;
  data['vod_hits_day'] = entity.vodHitsDay;
  data['vod_hits_week'] = entity.vodHitsWeek;
  data['vod_hits_month'] = entity.vodHitsMonth;
  data['vod_duration'] = entity.vodDuration;
  data['vod_up'] = entity.vodUp;
  data['vod_down'] = entity.vodDown;
  data['vod_score'] = entity.vodScore;
  data['vod_score_all'] = entity.vodScoreAll;
  data['vod_score_num'] = entity.vodScoreNum;
  data['vod_time'] = entity.vodTime;
  data['vod_time_add'] = entity.vodTimeAdd;
  data['vod_time_hits'] = entity.vodTimeHits;
  data['vod_time_make'] = entity.vodTimeMake;
  data['vod_trysee'] = entity.vodTrysee;
  data['vod_douban_id'] = entity.vodDoubanId;
  data['vod_douban_score'] = entity.vodDoubanScore;
  data['vod_reurl'] = entity.vodReurl;
  data['vod_rel_vod'] = entity.vodRelVod;
  data['vod_rel_art'] = entity.vodRelArt;
  data['vod_content'] = entity.vodContent;
  data['vod_play_from'] = entity.vodPlayFrom;
  data['vod_play_server'] = entity.vodPlayServer;
  data['vod_play_note'] = entity.vodPlayNote;
  data['vod_play_url'] = entity.vodPlayUrl;
  data['vod_down_from'] = entity.vodDownFrom;
  data['vod_down_server'] = entity.vodDownServer;
  data['vod_down_note'] = entity.vodDownNote;
  data['vod_down_url'] = entity.vodDownUrl;
  data['vod_pic_screenshot'] = entity.vodPicScreenshot;
  data['vod_plot'] = entity.vodPlot;
  data['vod_plot_name'] = entity.vodPlotName;
  data['vod_plot_detail'] = entity.vodPlotDetail;
  data['vod_pwd'] = entity.vodPwd;
  data['vod_pwd_url'] = entity.vodPwdUrl;
  data['vod_pwd_play'] = entity.vodPwdPlay;
  data['vod_pwd_play_url'] = entity.vodPwdPlayUrl;
  data['vod_pwd_down'] = entity.vodPwdDown;
  data['vod_pwd_down_url'] = entity.vodPwdDownUrl;
  data['vod_copyright'] = entity.vodCopyright;
  data['vod_points'] = entity.vodPoints;
  data['type_name'] = entity.typeName;
  data['sourceName'] = entity.sourceName;
  data['sourceUrl'] = entity.sourceUrl;
  data['flag'] = entity.flag;
  data['jxUrl'] = entity.jxUrl;
  data['danmakuApiUrl'] = entity.danmakuApiUrl;
  data['historyTime'] = entity.historyTime;
  data['historyPlayIndex'] = entity.historyPlayIndex;
  data['historyPosition'] = entity.historyPosition;
  data['historyDuration'] = entity.historyDuration;
  data['isShortDrama'] = entity.isShortDrama;
  data['shortDramaSourceCode'] = entity.shortDramaSourceCode;
  data['downloadEpisodeIndex'] = entity.downloadEpisodeIndex;
  data['downloadTime'] = entity.downloadTime;
  data['downloadStatus'] = entity.downloadStatus;
  data['downloadProgress'] = entity.downloadProgress;
  return data;
}

extension MovieDetailEntityExtension on MovieDetailEntity {
  MovieDetailEntity copyWith({
    int? vodId,
    int? typeId,
    int? typeId1,
    int? groupId,
    String? vodName,
    String? vodSub,
    String? vodEn,
    int? vodStatus,
    String? vodLetter,
    String? vodColor,
    String? vodTag,
    String? vodClass,
    String? vodPic,
    String? vodPicThumb,
    String? vodPicSlide,
    String? vodActor,
    String? vodDirector,
    String? vodWriter,
    String? vodBehind,
    String? vodBlurb,
    String? vodRemarks,
    String? vodPubdate,
    int? vodTotal,
    String? vodSerial,
    String? vodTv,
    String? vodWeekday,
    String? vodArea,
    String? vodLang,
    String? vodYear,
    String? vodVersion,
    String? vodState,
    String? vodAuthor,
    String? vodJumpurl,
    String? vodTpl,
    String? vodTplPlay,
    String? vodTplDown,
    int? vodIsend,
    int? vodLock,
    int? vodLevel,
    int? vodPointsPlay,
    int? vodPointsDown,
    int? vodHits,
    int? vodHitsDay,
    int? vodHitsWeek,
    int? vodHitsMonth,
    String? vodDuration,
    int? vodUp,
    int? vodDown,
    String? vodScore,
    int? vodScoreAll,
    int? vodScoreNum,
    String? vodTime,
    int? vodTimeAdd,
    int? vodTimeHits,
    int? vodTimeMake,
    int? vodTrysee,
    int? vodDoubanId,
    String? vodDoubanScore,
    String? vodReurl,
    String? vodRelVod,
    String? vodRelArt,
    String? vodContent,
    String? vodPlayFrom,
    String? vodPlayServer,
    String? vodPlayNote,
    String? vodPlayUrl,
    String? vodDownFrom,
    String? vodDownServer,
    String? vodDownNote,
    String? vodDownUrl,
    String? vodPicScreenshot,
    int? vodPlot,
    String? vodPlotName,
    String? vodPlotDetail,
    String? vodPwd,
    String? vodPwdUrl,
    String? vodPwdPlay,
    String? vodPwdPlayUrl,
    String? vodPwdDown,
    String? vodPwdDownUrl,
    int? vodCopyright,
    int? vodPoints,
    String? typeName,
    List<MovieEpisodeEntity>? episodeList,
    String? sourceName,
    String? sourceUrl,
    int? flag,
    String? jxUrl,
    String? danmakuApiUrl,
    int? historyTime,
    int? historyPlayIndex,
    int? historyPosition,
    int? historyDuration,
    bool? isShortDrama,
    String? shortDramaSourceCode,
    int? downloadEpisodeIndex,
    int? downloadTime,
    int? downloadStatus,
    double? downloadProgress,
  }) {
    return MovieDetailEntity()
      ..vodId = vodId ?? this.vodId
      ..typeId = typeId ?? this.typeId
      ..typeId1 = typeId1 ?? this.typeId1
      ..groupId = groupId ?? this.groupId
      ..vodName = vodName ?? this.vodName
      ..vodSub = vodSub ?? this.vodSub
      ..vodEn = vodEn ?? this.vodEn
      ..vodStatus = vodStatus ?? this.vodStatus
      ..vodLetter = vodLetter ?? this.vodLetter
      ..vodColor = vodColor ?? this.vodColor
      ..vodTag = vodTag ?? this.vodTag
      ..vodClass = vodClass ?? this.vodClass
      ..vodPic = vodPic ?? this.vodPic
      ..vodPicThumb = vodPicThumb ?? this.vodPicThumb
      ..vodPicSlide = vodPicSlide ?? this.vodPicSlide
      ..vodActor = vodActor ?? this.vodActor
      ..vodDirector = vodDirector ?? this.vodDirector
      ..vodWriter = vodWriter ?? this.vodWriter
      ..vodBehind = vodBehind ?? this.vodBehind
      ..vodBlurb = vodBlurb ?? this.vodBlurb
      ..vodRemarks = vodRemarks ?? this.vodRemarks
      ..vodPubdate = vodPubdate ?? this.vodPubdate
      ..vodTotal = vodTotal ?? this.vodTotal
      ..vodSerial = vodSerial ?? this.vodSerial
      ..vodTv = vodTv ?? this.vodTv
      ..vodWeekday = vodWeekday ?? this.vodWeekday
      ..vodArea = vodArea ?? this.vodArea
      ..vodLang = vodLang ?? this.vodLang
      ..vodYear = vodYear ?? this.vodYear
      ..vodVersion = vodVersion ?? this.vodVersion
      ..vodState = vodState ?? this.vodState
      ..vodAuthor = vodAuthor ?? this.vodAuthor
      ..vodJumpurl = vodJumpurl ?? this.vodJumpurl
      ..vodTpl = vodTpl ?? this.vodTpl
      ..vodTplPlay = vodTplPlay ?? this.vodTplPlay
      ..vodTplDown = vodTplDown ?? this.vodTplDown
      ..vodIsend = vodIsend ?? this.vodIsend
      ..vodLock = vodLock ?? this.vodLock
      ..vodLevel = vodLevel ?? this.vodLevel
      ..vodPointsPlay = vodPointsPlay ?? this.vodPointsPlay
      ..vodPointsDown = vodPointsDown ?? this.vodPointsDown
      ..vodHits = vodHits ?? this.vodHits
      ..vodHitsDay = vodHitsDay ?? this.vodHitsDay
      ..vodHitsWeek = vodHitsWeek ?? this.vodHitsWeek
      ..vodHitsMonth = vodHitsMonth ?? this.vodHitsMonth
      ..vodDuration = vodDuration ?? this.vodDuration
      ..vodUp = vodUp ?? this.vodUp
      ..vodDown = vodDown ?? this.vodDown
      ..vodScore = vodScore ?? this.vodScore
      ..vodScoreAll = vodScoreAll ?? this.vodScoreAll
      ..vodScoreNum = vodScoreNum ?? this.vodScoreNum
      ..vodTime = vodTime ?? this.vodTime
      ..vodTimeAdd = vodTimeAdd ?? this.vodTimeAdd
      ..vodTimeHits = vodTimeHits ?? this.vodTimeHits
      ..vodTimeMake = vodTimeMake ?? this.vodTimeMake
      ..vodTrysee = vodTrysee ?? this.vodTrysee
      ..vodDoubanId = vodDoubanId ?? this.vodDoubanId
      ..vodDoubanScore = vodDoubanScore ?? this.vodDoubanScore
      ..vodReurl = vodReurl ?? this.vodReurl
      ..vodRelVod = vodRelVod ?? this.vodRelVod
      ..vodRelArt = vodRelArt ?? this.vodRelArt
      ..vodContent = vodContent ?? this.vodContent
      ..vodPlayFrom = vodPlayFrom ?? this.vodPlayFrom
      ..vodPlayServer = vodPlayServer ?? this.vodPlayServer
      ..vodPlayNote = vodPlayNote ?? this.vodPlayNote
      ..vodPlayUrl = vodPlayUrl ?? this.vodPlayUrl
      ..vodDownFrom = vodDownFrom ?? this.vodDownFrom
      ..vodDownServer = vodDownServer ?? this.vodDownServer
      ..vodDownNote = vodDownNote ?? this.vodDownNote
      ..vodDownUrl = vodDownUrl ?? this.vodDownUrl
      ..vodPicScreenshot = vodPicScreenshot ?? this.vodPicScreenshot
      ..vodPlot = vodPlot ?? this.vodPlot
      ..vodPlotName = vodPlotName ?? this.vodPlotName
      ..vodPlotDetail = vodPlotDetail ?? this.vodPlotDetail
      ..vodPwd = vodPwd ?? this.vodPwd
      ..vodPwdUrl = vodPwdUrl ?? this.vodPwdUrl
      ..vodPwdPlay = vodPwdPlay ?? this.vodPwdPlay
      ..vodPwdPlayUrl = vodPwdPlayUrl ?? this.vodPwdPlayUrl
      ..vodPwdDown = vodPwdDown ?? this.vodPwdDown
      ..vodPwdDownUrl = vodPwdDownUrl ?? this.vodPwdDownUrl
      ..vodCopyright = vodCopyright ?? this.vodCopyright
      ..vodPoints = vodPoints ?? this.vodPoints
      ..typeName = typeName ?? this.typeName
      ..episodeList = episodeList ?? this.episodeList
      ..sourceName = sourceName ?? this.sourceName
      ..sourceUrl = sourceUrl ?? this.sourceUrl
      ..flag = flag ?? this.flag
      ..jxUrl = jxUrl ?? this.jxUrl
      ..danmakuApiUrl = danmakuApiUrl ?? this.danmakuApiUrl
      ..historyTime = historyTime ?? this.historyTime
      ..historyPlayIndex = historyPlayIndex ?? this.historyPlayIndex
      ..historyPosition = historyPosition ?? this.historyPosition
      ..historyDuration = historyDuration ?? this.historyDuration
      ..isShortDrama = isShortDrama ?? this.isShortDrama
      ..shortDramaSourceCode = shortDramaSourceCode ?? this.shortDramaSourceCode
      ..downloadEpisodeIndex = downloadEpisodeIndex ?? this.downloadEpisodeIndex
      ..downloadTime = downloadTime ?? this.downloadTime
      ..downloadStatus = downloadStatus ?? this.downloadStatus
      ..downloadProgress = downloadProgress ?? this.downloadProgress;
  }
}

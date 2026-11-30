// SPDX-License-Identifier: GPL-3.0-only
// Adapted from:
//   - jackotom/hongguo-drama v8.5 (commit 94423cb3fb31b71c92fc30fa723cf98c01a506f9):
//     src/native/app-source.js (videoDetailRequest / fetchAppEpisodeList) & src/native/hongguo.js
//   - N3urda/hongguoTV v0.16.20 (commit 615b0c5b5e3fc5202512da6c279ba4498736bbea):
//     EpisodeDirectory.kt & ContentRepository.kt (directory/all_items fallback & completeness guard)
//   - Protocol path reference from beilunyang/openhongguo (Apache-2.0):
//     internal/protocol/app.go (PathSeries / PathSeriesBatch)
// Pure request-builder & response-parser module for Dart host HTTP bridge.
'use strict';

const { gzipSync } = require('node:zlib');
const { signPlaybackV5Expanded } = require('./playback-v5-expanded');
const { parseJsonSafe } = require('./json_int64');

const VIDEO_DETAIL_API_B = 'https://api5-normal-sinfonlineb.fqnovel.com/novel/player/video_detail/v1/';
const VIDEO_DETAIL_API_A = 'https://api5-normal-sinfonlinea.fqnovel.com/novel/player/video_detail/v1/';
const MULTI_VIDEO_DETAIL_PLAYER_API = 'https://api5-normal-sinfonlineb.fqnovel.com/novel/player/multi_video_detail/player/v1';
const DIRECTORY_ALL_ITEMS_API_A = 'https://api5-normal-sinfonlinea.fqnovel.com/reading/bookapi/directory/all_items/v/';
const DIRECTORY_ALL_ITEMS_API_B = 'https://api5-normal-sinfonlineb.fqnovel.com/reading/bookapi/directory/all_items/v/';

const SERIES_ID_RE = /^[0-9]{15,20}$/;
const EPISODE_ID_RE = /^[0-9]{15,20}$/;

function str(v, fallback = '') {
  return String(v == null ? fallback : v).trim();
}

function positiveInt(v) {
  const s = str(v);
  if (!/^[0-9]+$/.test(s)) return 0;
  const n = Number(s);
  return Number.isSafeInteger(n) && n > 0 ? n : 0;
}

function safeHttpCover(v) {
  const clean = str(v)
    .replace(/\\\//g, '/')
    .replace(/\\u0026/g, '&')
    .replace(/&amp;/g, '&');
  return /^https?:\/\/[^\s/$.?#].[^\s]*$/i.test(clean) ? clean : '';
}

function signedV5Route(base, values, body, { field21 = 312, method = 'POST' } = {}) {
  const signed = signPlaybackV5Expanded({
    base,
    values,
    body,
    now: Date.now(),
    field21,
  });
  return {
    url: signed.url,
    method,
    headers: {
      ...signed.headers,
      'User-Agent': 'okhttp/4.12.0',
      Accept: 'application/json',
      ...(body
        ? {
            'Content-Type': 'application/json; charset=utf-8',
            'Content-Encoding': 'gzip',
          }
        : {}),
    },
    bodyHex: body ? body.toString('hex') : null,
  };
}

function buildEpisodeListRoutes(identity, seriesId) {
  const sid = str(seriesId);
  if (!SERIES_ID_RE.test(sid)) {
    throw new Error('INVALID_SERIES_ID');
  }
  if (!identity || !str(identity.device_id) || !str(identity.iid) || !str(identity.cdid)) {
    throw new Error('INVALID_DEVICE_IDENTITY');
  }

  const v5DetailValues = {
    aid: '8662',
    app_name: 'novelread',
    version_code: '74532',
    version_name: '7.4.5.32',
    update_version_code: '74532',
    manifest_version_code: '74532',
    os: 'android',
    ssmix: 'a',
    channel: 'update_64',
    device_platform: 'android',
    device_type: '25053RT47C',
    device_brand: 'Redmi',
    os_version: '16',
    os_api: '36',
    ac: 'wifi',
    language: 'zh',
    host_abi: 'arm64-v8a',
    iid: str(identity.iid),
    cdid: str(identity.cdid),
    device_id: str(identity.device_id),
  };

  const detailPayload = gzipSync(
    Buffer.from(
      JSON.stringify({
        series_id: sid,
        biz_param: {
          caller_scene: 'single_col',
          detail_page_version: 0,
          from_video_id: '',
          need_all_video_definition: false,
          need_mp4_align: false,
          source: 4,
          video_id_type: 1,
        },
      })
    )
  );

  const batchDetailPayload = gzipSync(
    Buffer.from(
      JSON.stringify({
        series_id: sid,
        biz_param: {
          detail_page_version: 0,
          disable_digg_stat: false,
          need_all_video_definition: false,
          need_mp4_align: false,
          source: 7,
          use_os_player: false,
          use_server_dns: false,
        },
        dr_scene: 'player',
      })
    )
  );

  const directoryQueryValues = {
    ...v5DetailValues,
    book_id: sid,
    need_version: 'true',
  };

  return [
    {
      id: 'video_detail_b',
      auth: 'v5',
      ...signedV5Route(VIDEO_DETAIL_API_B, v5DetailValues, detailPayload, { field21: 312 }),
    },
    {
      id: 'video_detail_a',
      auth: 'v5',
      ...signedV5Route(VIDEO_DETAIL_API_A, v5DetailValues, detailPayload, { field21: 312 }),
    },
    {
      id: 'multi_video_detail_player',
      auth: 'v5',
      ...signedV5Route(MULTI_VIDEO_DETAIL_PLAYER_API, v5DetailValues, batchDetailPayload, { field21: 312 }),
    },
    {
      id: 'directory_all_items_a',
      auth: 'v5',
      ...signedV5Route(DIRECTORY_ALL_ITEMS_API_A, directoryQueryValues, null, {
        field21: 312,
        method: 'GET',
      }),
    },
    {
      id: 'directory_all_items_b',
      auth: 'v5',
      ...signedV5Route(DIRECTORY_ALL_ITEMS_API_B, directoryQueryValues, null, {
        field21: 312,
        method: 'GET',
      }),
    },
  ];
}

function extractTags(vd, bookInfo) {
  const out = [];
  const seen = new Set();
  const push = raw => {
    const val = str(raw);
    if (val && !seen.has(val)) {
      seen.add(val);
      out.push(val);
    }
  };

  const directTags = vd && vd.tags;
  if (Array.isArray(directTags)) {
    for (const item of directTags) push(item);
  } else if (directTags != null && str(directTags)) {
    for (const part of str(directTags).split(/[,，/\s]+/)) push(part);
  }

  if (vd && Array.isArray(vd.category_list)) {
    for (const item of vd.category_list) {
      if (item && typeof item === 'object') push(item.name);
    }
  }

  const schema = str(vd && vd.category_schema);
  if (schema.startsWith('[')) {
    const parsed = parseJsonSafe(schema);
    if (Array.isArray(parsed)) {
      for (const item of parsed) {
        if (item && typeof item === 'object') push(item.name);
      }
    }
  }

  if (bookInfo && Array.isArray(bookInfo.pure_category_tags)) {
    for (const item of bookInfo.pure_category_tags) {
      if (typeof item === 'string') push(item);
      else if (item && typeof item === 'object') push(item.name || item.tag_name);
    }
  }

  return out;
}

function resolveStatusText(vd, bookInfo) {
  const seriesStatus = str(vd && vd.series_status);
  if (seriesStatus === '1') return '已完结';
  if (seriesStatus === '0') return '连载中';
  const bookStatus = str(bookInfo && bookInfo.status);
  if (bookStatus === '2') return '已完结';
  if (bookStatus === '1') return '连载中';
  return '';
}

function parseEpisodeListResponse(bodyText, seriesId) {
  const sid = str(seriesId);
  if (!SERIES_ID_RE.test(sid)) {
    return { status: 'error', code: 'INVALID_SERIES_ID' };
  }
  if (!bodyText || !String(bodyText).trim()) {
    return { status: 'empty' };
  }

  const parsed = parseJsonSafe(String(bodyText));
  if (!parsed || typeof parsed !== 'object') {
    return { status: 'error', code: 'INVALID_JSON' };
  }

  const hasCode = Object.hasOwn(parsed, 'code') || Object.hasOwn(parsed, 'Code');
  const businessCode = hasCode ? Number(parsed.code ?? parsed.Code ?? -1) : 0;
  if (businessCode !== 0) {
    return { status: 'error', code: 'BUSINESS_REJECTED', businessCode };
  }

  const data = parsed.data;
  if (!data || typeof data !== 'object') {
    return { status: 'error', code: 'MISSING_DATA' };
  }

  let vd = null;
  let bookInfo = null;
  let rawRows = null;

  if (data.video_data && typeof data.video_data === 'object' && !Array.isArray(data.video_data)) {
    vd = data.video_data;
    rawRows = Array.isArray(vd.video_list) ? vd.video_list : null;
  } else if (Array.isArray(data.item_data_list) || Array.isArray(data.lists)) {
    bookInfo = data.book_info && typeof data.book_info === 'object' ? data.book_info : null;
    rawRows = Array.isArray(data.item_data_list) ? data.item_data_list : data.lists;
  } else if (Object.hasOwn(data, sid) && data[sid] && typeof data[sid] === 'object') {
    const slot = data[sid];
    vd = slot.video_data && typeof slot.video_data === 'object' ? slot.video_data : slot;
    rawRows = Array.isArray(vd.video_list) ? vd.video_list : null;
  } else {
    // 若返回了其他 seriesId 的键，严格失败闭合，禁止取第一个 key
    const otherKeys = Object.keys(data).filter(k => SERIES_ID_RE.test(k) && k !== sid);
    if (otherKeys.length > 0) {
      return { status: 'error', code: 'SERIES_MISMATCH' };
    }
    return { status: 'error', code: 'MISSING_EPISODE_LIST' };
  }

  const returnedSid = str(
    (vd && (vd.series_id_str ?? vd.series_id)) ??
    (bookInfo && (bookInfo.book_id_str ?? bookInfo.book_id))
  );
  if (returnedSid && returnedSid !== sid) {
    return { status: 'error', code: 'SERIES_MISMATCH' };
  }

  if (!Array.isArray(rawRows) || rawRows.length === 0) {
    return { status: 'error', code: 'EMPTY_EPISODE_LIST' };
  }

  const normalizedRows = [];
  let hasExplicitVidIndex = false;

  for (let i = 0; i < rawRows.length; i++) {
    const item = rawRows[i];
    if (!item || typeof item !== 'object') {
      return { status: 'error', code: 'INVALID_EPISODE_ITEM' };
    }
    const vid = str(item.vid ?? item.item_id_str ?? item.item_id ?? item.video_id_str ?? item.video_id ?? item.videoId);
    // 严格拒绝空串、v1_ 混淆串或非 15~20 位纯数字 ID（禁止静默丢弃以免产出残缺集数）
    if (!EPISODE_ID_RE.test(vid)) {
      return { status: 'error', code: 'OBFUSCATED_OR_INVALID_VID' };
    }
    const itemSeriesId = str(item.series_id_str ?? item.series_id ?? item.book_id);
    if (itemSeriesId && itemSeriesId !== sid) {
      return { status: 'error', code: 'SERIES_MISMATCH' };
    }

    const explicitIndex = positiveInt(item.vid_index ?? item.episode_index ?? item.order);
    if (explicitIndex > 0) {
      hasExplicitVidIndex = true;
    }
    normalizedRows.push({
      vid,
      vidIndex: explicitIndex > 0 ? explicitIndex : i + 1,
      rawOrder: i,
      title: str(item.title ?? item.name),
      cover: safeHttpCover(item.cover_url ?? item.series_cover ?? item.cover),
    });
  }

  if (hasExplicitVidIndex) {
    normalizedRows.sort((a, b) => a.vidIndex - b.vidIndex || a.rawOrder - b.rawOrder);
  }

  const seenVids = new Set();
  for (const row of normalizedRows) {
    if (seenVids.has(row.vid)) {
      return { status: 'error', code: 'DUPLICATE_EPISODE_ID' };
    }
    seenVids.add(row.vid);
  }

  const expectedCount = Math.max(
    0,
    positiveInt(vd && vd.episode_cnt),
    positiveInt(vd && vd.series_episode_info && vd.series_episode_info.episode_cnt),
    positiveInt(bookInfo && bookInfo.serial_count)
  );
  if (expectedCount > 0 && normalizedRows.length < expectedCount) {
    return {
      status: 'error',
      code: 'INCOMPLETE_EPISODE_LIST',
      expectedCount,
      actualCount: normalizedRows.length,
    };
  }

  const seriesTitle =
    str(
      (vd && (vd.series_title || vd.series_name || vd.title || vd.book_name)) ||
      (bookInfo && (bookInfo.book_name || bookInfo.title))
    ) || '未命名短剧';

  const seriesCover =
    safeHttpCover(
      (vd && (vd.series_cover || vd.cover_url || vd.cover || vd.thumb_url)) ||
      (bookInfo && (bookInfo.thumb_url || bookInfo.cover))
    ) ||
    (normalizedRows[0] && normalizedRows[0].cover) ||
    '';

  const intro = str(
    (vd && (vd.series_intro || vd.video_desc || vd.description)) ||
    (bookInfo && (bookInfo.abstract || bookInfo.description))
  );

  const heat = str(
    (vd && (vd.rec_text || vd.series_play_cnt || vd.play_cnt)) ||
    (bookInfo && bookInfo.read_cnt_text)
  );

  const statusText = resolveStatusText(vd, bookInfo);
  const tags = extractTags(vd, bookInfo);

  const episodes = normalizedRows.map((row, idx) => ({
    seriesId: sid,
    videoId: row.vid,
    itemId: row.vid,
    index: idx,
    episodeNumber: idx + 1,
    vidIndex: row.vidIndex,
    title: row.title || `第${idx + 1}集`,
  }));

  return {
    status: 'ok',
    result: {
      seriesId: sid,
      title: seriesTitle,
      cover: seriesCover,
      intro,
      episodeCount: episodes.length,
      total: episodes.length,
      status: statusText,
      tags,
      heat,
      episodes,
    },
  };
}

module.exports = {
  buildEpisodeListRoutes,
  parseEpisodeListResponse,
};

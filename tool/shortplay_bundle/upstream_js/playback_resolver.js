// SPDX-License-Identifier: GPL-3.0-only
// Adapted from jackotom/hongguo-drama v8.4.0–v8.5
// (commits 6816bf56f6cc692158a031724e961376a0b9cdc7, 94423cb3fb31b71c92fc30fa723cf98c01a506f9):
// src/native/playback-device.js, src/native/playback-v5.js,
// src/native/playback-signature.js, src/native/app-source.js,
// with 36-field Medusa v5 envelope from N3urda/hongguoTV commit 69f219ef9c
// and episode directory completeness guards from commit 615b0c5b5e3fc5202512da6c279ba4498736bbea.
// Dual-entry (fetchEpisodeList + resolve) module for Dart host HTTP bridge,
// 100% backward compatible with 1.0.0+26112701 clients.
'use strict';

const crypto = require('node:crypto');
const { gzipSync } = require('node:zlib');
const { signPlaybackV5Expanded } = require('./playback-v5-expanded');
const { signPlayer } = require('./playback-signature');
const codec = require('./app_source_codec');
const { preserveLargeJsonIntegers, parseJsonSafe } = require('./json_int64');
const { buildEpisodeListRoutes, parseEpisodeListResponse } = require('./episode_list_resolver');

const REGISTER_URL = 'https://log5-applog-lf.fqnovel.com/service/2/device_register/?tt_data=a&cronet_version=8d40f833_2026-03-03&ttnet_version=4.2.243.31-douyin&use_store_region_cookie=1';
const KDF_SALT = Buffer.from('4dd4c2e6b83162090e52b3c7a6733ba41cb2462b829ab58a196b39db57177524f49baf7f08e8d68d26a72e37c1a95a2f1f05a51892aef2949732b62a38aadd58', 'hex');

const VIDEO_API = 'https://api5-normal-sinfonlineb.fqnovel.com/novel/player/multi_video_model/v1/';
const VIDEO_TAB_API = 'https://api5-normal-sinfonlineb.fqnovel.com/reading/bookapi/video_tab/multi_video_model/v1/';
const PLAYER_API = 'https://api5-normal-sinfonlineb.fqnovel.com/novel/player/multi_video_model/player/v1';
const PRELOAD_API = 'https://reading.snssdk.com/novel/player/multi_video_model/preload/v1';
const MODEL_APIS = [
  'https://api5-normal-sinfonlinea.fqnovel.com/novel/player/video_model/v1/',
  'https://api5-normal-sinfonlinec.fqnovel.com/novel/player/video_model/v1/',
];
const VIDEO_UA = 'com.phoenix.read/71332 (Linux; U; Android 16; zh_CN; 25053RT47C; Build/BP2A.250605.031.A3; Cronet/TTNetVersion:04657795 2026-01-23 QuicVersion:c67e9834 2025-09-08)';
const DEVICE = {
  ac: 'wifi', channel: 'update_64', aid: '8662', app_name: 'novelread',
  version_code: '71332', version_name: '7.1.3.32', device_platform: 'android', os: 'android',
  ssmix: 'a', device_type: '25053RT47C', device_brand: 'Redmi', language: 'zh', os_api: '36',
  os_version: '16', manifest_version_code: '71332', resolution: '1280*2772', dpi: '520',
  update_version_code: '71332', host_abi: 'arm64-v8a', dragon_device_type: 'phone', pv_player: '71332',
  compliance_status: '0', need_personal_recommend: '1', player_so_load: '1', is_android_pad_screen: '0',
};
const PLAYBACK_DEVICE = {
  ...DEVICE, version_code: '74332', version_name: '7.4.3.32',
  manifest_version_code: '74332', update_version_code: '74332', pv_player: '74332',
};

const DEFINITION_RE = /^[0-9]{3,4}p$/;

function str(v, fallback = '') { return String(v == null ? fallback : v).trim(); }
function cleanUrl(v) { return str(v).replace(/\\\//g, '/').replace(/\\u0026/g, '&').replace(/&amp;/g, '&'); }
function jsonBody(v) { return parseJsonSafe(typeof v === 'string' ? v : ''); }

function buildRegisterRequest() {
  const now = Date.now();
  const cdid = crypto.randomUUID();
  const header = {
    display_name: '红果免费短剧', update_version_code: 73932, manifest_version_code: 73932,
    app_version_minor: '7.3.9.32', aid: 8662, channel: 'update_64', package: 'com.phoenix.read',
    app_version: '7.3.9.32', version_code: 73932, sdk_version: '3.7.0-rc.34-fanqie-xiaoshuo',
    sdk_target_version: 29, git_hash: '3a88f4e', os: 'Android', os_version: '16', os_api: 36,
    device_model: '25053RT47C', device_brand: 'Redmi', device_manufacturer: 'Redmi',
    cpu_abi: 'arm64-v8a', release_build: 'b5e187f', density_dpi: 520, display_density: 'mdpi',
    resolution: '1280x2772', language: 'zh', timezone: 8, access: 'wifi', not_request_sender: 0,
    carrier: 'CHINA MOBILE', mcc_mnc: '46000', rom: 'eng.root.20231116.160340',
    rom_version: 'W528JS release-keys', cdid,
    sig_hash: '56a962410c494bbaf0b58dba20cae56f', openudid: crypto.randomBytes(8).toString('hex'),
    clientudid: crypto.randomUUID(), ipv6_list: [], region: 'CN', tz_name: 'Asia/Shanghai',
    tz_offset: 28800, sim_region: 'cn', sim_serial_number: [], oaid_may_support: false,
    req_id: crypto.randomUUID(), device_platform: 'android',
    custom: { account_region_src: 'fallback', account_region: 'cn', host_bit: 64, dragon_device_type: 'phone' },
    pre_installed_channel: '', apk_first_install_time: now, is_system_app: 0, sdk_flavor: 'china', guest_mode: 0,
  };
  const compressed = gzipSync(Buffer.from(JSON.stringify({ magic_tag: 'ss_app_log', header, _gen_time: now })));
  const random = crypto.randomBytes(32);
  const derived = crypto.createHash('sha512').update(Buffer.concat([
    crypto.createHash('sha512').update(random).digest(), KDF_SALT,
  ])).digest();
  const cipher = crypto.createCipheriv('aes-128-cbc', derived.subarray(0, 16), derived.subarray(16, 32));
  const plaintext = Buffer.concat([crypto.createHash('sha512').update(compressed).digest(), compressed]);
  const data = Buffer.concat([Buffer.from('746305100000', 'hex'), random, cipher.update(plaintext), cipher.final()]);
  return {
    cdid,
    url: REGISTER_URL,
    method: 'POST',
    headers: {
      'User-Agent': 'com.phoenix.read/72232 (Linux; U; Android 16; zh_CN; 25053RT47C; Build/BP2A.250605.031.A3)',
      Accept: 'application/json',
      'Content-Type': 'application/octet-stream;tt-data=a',
      'log-encode-type': 'gzip',
      'x-ss-dp': '8662',
      'x-ss-req-ticket': String(now),
      'x-vc-bdturing-sdk-version': '4.0.3.cn',
      lc: '101',
      'sdk-version': '2',
      'passport-sdk-version': '5051452',
      'x-neptune': '-8|50:51:59:30:40:47:49:39',
      'x-ss-stub': crypto.createHash('md5').update(data).digest('hex').toUpperCase(),
    },
    bodyHex: data.toString('hex'),
  };
}

function responseId(response, name) {
  const preferred = response && response[`${name}_str`];
  const value = preferred === undefined || preferred === null || preferred === '' ? (response && response[name]) : preferred;
  if (typeof value === 'number') return Number.isSafeInteger(value) && value > 0 ? String(value) : '';
  return typeof value === 'string' && /^\d{1,30}$/.test(value) && /[1-9]/.test(value) ? value : '';
}

function parseRegisterResponse(bodyText, cdid) {
  const parsed = jsonBody(bodyText);
  if (!parsed || typeof parsed !== 'object') throw new Error('INVALID_REGISTER_JSON');
  if (Number(parsed.code ?? parsed.Code ?? 0) !== 0) throw new Error('REGISTER_BUSINESS_REJECTED');
  const device_id = responseId(parsed, 'device_id');
  const iid = responseId(parsed, 'install_id');
  if (!device_id || !iid) throw new Error('INVALID_REGISTER_IDS');
  return { device_id, iid, cdid };
}

function signedV5Route(base, values, body, { field21, method = 'POST' } = {}) {
  const signed = signPlaybackV5Expanded({
    base, values, body, now: Date.now(),
    ...(field21 != null ? { field21 } : {}),
  });
  return {
    url: signed.url,
    method,
    headers: {
      ...signed.headers,
      'User-Agent': 'okhttp/4.12.0',
      Accept: 'application/json',
      ...(body ? { 'Content-Type': 'application/json; charset=utf-8', 'Content-Encoding': 'gzip' } : {}),
    },
    bodyHex: body ? body.toString('hex') : null,
  };
}

function signedPlayerRoute(base, values, body, { method = 'POST' } = {}) {
  const requestTicket = Date.now(), khronos = Math.floor(requestTicket / 1000);
  const query = codec.pythonUrlEncode({ ...values, ts: String(khronos), _rticket: String(requestTicket) });
  const signature = signPlayer({ query, body, ts: khronos });
  return {
    url: `${base}?${query}`,
    method,
    headers: {
      'User-Agent': VIDEO_UA,
      Accept: 'application/json; charset=utf-8,application/x-protobuf',
      'x-ss-req-ticket': signature['x-ss-req-ticket'],
      'sdk-version': '2',
      'x-xs-from-web': '0',
      'passport-sdk-version': '5051452',
      'x-ss-dp': String(values.aid || '8662'),
      'x-khronos': signature['x-khronos'],
      'x-ladon': signature['x-ladon'],
      'x-argus': signature['x-argus'],
      'x-ss-stub': signature['x-ss-stub'],
      'Content-Type': 'application/json; charset=UTF-8',
      ...(body ? { 'Content-Encoding': 'gzip' } : {}),
      Connection: 'close',
    },
    bodyHex: body ? body.toString('hex') : null,
  };
}

function buildPlaybackRoutes(identity, vid, contentType = '1004') {
  const vidStr = str(vid);
  const playerPayload = gzipSync(Buffer.from(JSON.stringify({
    biz_param: {
      detail_page_version: 0, device_level: 1, disable_digg_stat: false,
      disable_video_relate_book: false, need_all_video_definition: true,
      need_mp4_align: false, use_os_player: false, use_server_dns: false, video_platform: 1024,
    },
    mixed_video_id_map: { [contentType]: [vidStr] },
    dr_scene: 'player',
  })));

  const preloadPayload = gzipSync(Buffer.from(JSON.stringify({
    biz_param: {
      detail_page_version: 0, device_level: 2, disable_digg_stat: false,
      disable_video_relate_book: false, need_all_video_definition: true,
      need_mp4_align: false, use_os_player: false, use_server_dns: false, video_platform: 1024,
    },
    mixed_video_id_map: { [contentType]: [vidStr] },
    dr_scene: 'preload',
  })));

  const modelPayload = gzipSync(Buffer.from(JSON.stringify({
    biz_param: {
      detail_page_version: 0, device_level: 3, disable_digg_stat: false, from_video_id: '',
      need_all_video_definition: true, need_mp4_align: false, source: 9, use_os_player: false,
      use_server_dns: false, video_platform: 3,
    },
    content_type: Number(contentType),
    video_id: vidStr,
  })));

  const v5VivoValues = {
    aid: '8662', app_name: 'novelread', version_code: '74332', version_name: '7.4.3.32',
    channel: 'vivo_8662_64', device_platform: 'android', device_type: 'PGT-AN10',
    os_version: '12', update_version_code: '74332',
    iid: identity.iid, cdid: identity.cdid, device_id: identity.device_id,
  };

  return [
    {
      id: 'preload_current',
      auth: 'v5',
      ...signedV5Route(PRELOAD_API, {
        aid: '8662', app_name: 'novelread', version_code: '74532', version_name: '7.4.5.32',
        update_version_code: '74532', manifest_version_code: '74532', os: 'android', ssmix: 'a',
        channel: 'update_64', device_platform: 'android', device_type: '25053RT47C',
        device_brand: 'Redmi', os_version: '16', os_api: '36', ac: 'wifi', language: 'zh',
        host_abi: 'arm64-v8a', iid: identity.iid, cdid: identity.cdid, device_id: identity.device_id,
      }, preloadPayload, { field21: 312 }),
    },
    {
      id: 'video_tab',
      auth: 'v5',
      ...signedV5Route(VIDEO_TAB_API, {
        ...v5VivoValues,
        video_id: vidStr, video_id_type: '0', device_level: '1',
        need_all_video_definition: '1', need_mp4_align: '0', use_os_player: '0',
        video_platform: '1024', source: '0', from_video_id: '',
      }, null, { method: 'GET' }),
    },
    {
      id: 'player_b',
      auth: 'v5',
      ...signedV5Route(PLAYER_API, v5VivoValues, playerPayload),
    },
    {
      id: 'player_a',
      auth: 'v5',
      ...signedV5Route(PLAYER_API.replace('sinfonlineb.', 'sinfonlinea.'), v5VivoValues, playerPayload),
    },
    {
      id: 'model_0',
      auth: 'v5',
      ...signedV5Route(MODEL_APIS[0], v5VivoValues, modelPayload),
    },
    {
      id: 'model_1',
      auth: 'v5',
      ...signedV5Route(MODEL_APIS[1], v5VivoValues, modelPayload),
    },
    {
      id: 'legacy_player551',
      auth: 'player',
      ...signedPlayerRoute(VIDEO_API, { ...PLAYBACK_DEVICE, ...identity }, playerPayload),
    },
  ];
}

function parseFallbackUrl(value) {
  if (typeof value === 'string') {
    const parsed = jsonBody(value);
    return (parsed && parsed.fallback_api) || value;
  }
  if (Array.isArray(value)) return str(value[0]);
  return str(value && value.fallback_api);
}

function parsePlayModel(info, requestedDefinition) {
  if (!info || typeof info !== 'object') throw new Error('MISSING_MODEL');
  const rawList = (Array.isArray(info.video_list) ? info.video_list : Object.values(info.video_list || {})).filter(
    item => item && (item.main_url || item.backup_url || Array.isArray(item.backup_url_list))
  );
  const rows = rawList.map(item => {
    const meta = item.video_meta || {};
    const c = str(item.codec_type || meta.codec_type).toLowerCase();
    const codecRank = ['h264', 'avc', 'avc1'].includes(c) ? 0 : ['hevc', 'h265', 'hvc1', 'hev1', 'bytevc1'].includes(c) ? 1 : 2;
    const definition = str(item.quality_desc || item.definition || meta.definition);
    const w = Number(item.vwidth || item.width || meta.vwidth || meta.width || 0);
    const h = Number(item.vheight || item.height || meta.vheight || meta.height || 0);
    const pixels = (w > 0 && h > 0) ? Math.min(w, h) : Number((definition.match(/\d+/) || [0])[0]);
    return { item, codec: c === 'bytevc1' ? 'hevc' : c, codecRank, definition, pixels };
  }).filter(row => row.codecRank < 2)
    .sort((a, b) => a.codecRank - b.codecRank || b.pixels - a.pixels);

  if (!rows.length) throw new Error('NO_COMPATIBLE_SOURCE');
  const definitions = Array.from(new Set(rows.map(r => r.definition).filter(d => DEFINITION_RE.test(d))))
    .sort((a, b) => Number(b.replace('p', '')) - Number(a.replace('p', '')));

  const reqDef = str(requestedDefinition);
  const matches = reqDef ? rows.filter(r => r.definition === reqDef) : rows;
  if (!matches.length) throw new Error('DEFINITION_NOT_AVAILABLE');

  for (const selected of matches) {
    const spade = selected.item.spade_a || (selected.item.encrypt_info && selected.item.encrypt_info.spade_a);
    let keyHex = '';
    if (spade) {
      try {
        keyHex = codec.deriveContentKey(spade).toString('hex');
      } catch (_) {
        continue;
      }
    }
    const candidates = [selected.item.main_url, selected.item.backup_url, selected.item.backup_url_1]
      .concat(Array.isArray(selected.item.backup_url_list) ? selected.item.backup_url_list : [])
      .filter(u => typeof u === 'string' && u.length > 0);
    for (const cand of candidates) {
      let url;
      try {
        url = info.key_seed
          ? codec.decryptSpadeUrl(cand, Buffer.from(info.key_seed, 'base64'))
          : cleanUrl(cand);
      } catch (_) {
        continue;
      }
      if (/^https:\/\//.test(url)) {
        return {
          url,
          keyHex,
          codec: selected.codec,
          definition: DEFINITION_RE.test(selected.definition) ? selected.definition : '',
          definitions,
        };
      }
    }
  }
  throw new Error('NO_VALID_URL');
}

function parsePlaybackResponse(bodyText, vid, contentType = '1004', requestedDefinition = '') {
  if (!bodyText || !String(bodyText).trim()) {
    return { status: 'empty' };
  }
  const vidStr = str(vid);
  const parsed = jsonBody(bodyText);
  if (!parsed || typeof parsed !== 'object') {
    return { status: 'error', code: 'INVALID_JSON' };
  }
  const businessCode = Number(parsed.Code || parsed.code || 0);
  if (businessCode !== 0) {
    return { status: 'error', code: 'BUSINESS_REJECTED', businessCode };
  }
  const entries = (parsed.data && (parsed.data[contentType] ?? parsed.data.video_model_data)) ?? parsed.data;
  const entry = entries && entries[vidStr];
  const model = entry && typeof entry.video_model === 'string' ? jsonBody(entry.video_model) : (entry && entry.video_model);
  if (!model || typeof model !== 'object') {
    return { status: 'error', code: 'MISSING_MODEL' };
  }
  const hasInline = model.video_list && typeof model.video_list === 'object' && Object.keys(model.video_list).length > 0;
  if (hasInline) {
    try {
      return { status: 'ok', result: parsePlayModel(model, requestedDefinition), via: 'inline' };
    } catch (_) {
      // Fall through to fallback_api if available
    }
  }
  const fallbackUrl = parseFallbackUrl(model.fallback_api);
  if (fallbackUrl) {
    return {
      status: 'need_fallback',
      fallbackUrl,
      fallbackHeaders: { 'User-Agent': VIDEO_UA },
    };
  }
  return { status: 'error', code: 'NO_VIDEO_LIST_OR_FALLBACK' };
}

function parseFallbackResponse(bodyText, requestedDefinition = '') {
  const outer = jsonBody(bodyText);
  if (!outer || typeof outer !== 'object') throw new Error('INVALID_FALLBACK_JSON');
  if (Number(outer.Code || outer.code || 0) !== 0 || Number((outer.video_info && (outer.video_info.Code || outer.video_info.code)) || 0) !== 0) {
    throw new Error('FALLBACK_BUSINESS_REJECTED');
  }
  return parsePlayModel(outer.video_info && outer.video_info.data, requestedDefinition);
}

function resolveTransport(transportOrOptions) {
  if (typeof transportOrOptions === 'function') return transportOrOptions;
  if (transportOrOptions && typeof transportOrOptions.transport === 'function') {
    return transportOrOptions.transport;
  }
  if (typeof globalThis.__zhHostHttpRequest === 'function') {
    return globalThis.__zhHostHttpRequest;
  }
  throw new Error('HOST_TRANSPORT_REQUIRED');
}

function registerAnonymousDevice(send) {
  const regReq = buildRegisterRequest();
  const regBody = send({
    url: regReq.url,
    method: regReq.method || 'POST',
    headers: regReq.headers,
    bodyHex: regReq.bodyHex,
    stage: 'register',
  });
  if (!regBody || !String(regBody).trim()) {
    throw new Error('EMPTY_REGISTER_RESPONSE');
  }
  return parseRegisterResponse(String(regBody), regReq.cdid);
}

/**
 * 双入口之入口 1：拉取整部剧完整真实数字分集列表与剧集元数据。
 */
function fetchEpisodeList(seriesId, transportOrOptions) {
  const sid = str(seriesId);
  if (!/^[0-9]{15,20}$/.test(sid)) {
    throw new Error('INVALID_SERIES_ID');
  }
  const send = resolveTransport(transportOrOptions);
  const identity = (transportOrOptions && transportOrOptions.identity) || registerAnonymousDevice(send);
  const routes = buildEpisodeListRoutes(identity, sid);
  let lastCode = 'EMPTY_EPISODE_LIST';

  for (const route of routes) {
    const bodyText = send({
      url: route.url,
      method: route.method || 'POST',
      headers: route.headers,
      bodyHex: route.bodyHex,
      stage: 'episode_list',
      routeId: route.id,
    });
    if (!bodyText || !String(bodyText).trim()) continue;
    const parsed = parseEpisodeListResponse(String(bodyText), sid);
    if (parsed.status === 'ok' && parsed.result) {
      return parsed.result;
    }
    if (parsed.code) {
      lastCode = parsed.code;
    }
  }
  throw new Error(lastCode);
}

/**
 * 双入口之入口 2：解析单集加密/直链播放地址与 32 位 CENC 密钥。
 */
function resolve(vid, definition = '', transportOrOptions) {
  const vidStr = str(vid);
  if (!/^[0-9]{1,30}$/.test(vidStr)) {
    throw new Error('INVALID_VIDEO_ID');
  }
  const send = resolveTransport(transportOrOptions);
  const contentType = str(transportOrOptions && transportOrOptions.contentType, '1004') || '1004';
  const identity = (transportOrOptions && transportOrOptions.identity) || registerAnonymousDevice(send);
  const routes = buildPlaybackRoutes(identity, vidStr, contentType);
  let lastCode = 'NO_PLAYABLE_SOURCE';

  for (const route of routes) {
    const bodyText = send({
      url: route.url,
      method: route.method || 'POST',
      headers: route.headers,
      bodyHex: route.bodyHex,
      stage: 'playback',
      routeId: route.id,
    });
    if (!bodyText || !String(bodyText).trim()) continue;
    const parsed = parsePlaybackResponse(String(bodyText), vidStr, contentType, definition);
    if (parsed.status === 'ok' && parsed.result) {
      return parsed.result;
    }
    if (parsed.status === 'need_fallback' && parsed.fallbackUrl) {
      const fbBody = send({
        url: parsed.fallbackUrl,
        method: 'GET',
        headers: parsed.fallbackHeaders || {},
        bodyHex: null,
        stage: 'fallback',
        routeId: route.id,
      });
      if (!fbBody || !String(fbBody).trim()) continue;
      return parseFallbackResponse(String(fbBody), definition);
    }
    if (parsed.code) {
      lastCode = parsed.code;
    }
  }
  throw new Error(lastCode);
}

module.exports = {
  // 1.0.0+26112701 向后兼容导出（严禁改动签名或语义）
  buildRegisterRequest,
  parseRegisterResponse,
  buildPlaybackRoutes,
  parsePlaybackResponse,
  parseFallbackResponse,
  // 2.0.0 双入口与 64 位整数防截断扩展导出
  preserveLargeJsonIntegers,
  parseJsonSafe,
  buildEpisodeListRoutes,
  parseEpisodeListResponse,
  fetchEpisodeList,
  resolve,
};

// SPDX-License-Identifier: GPL-3.0-only
//
// zhenhe 红果短剧双入口（分集列表 + 播放取流）单文件 JS Bundle（由 build_bundle.dart 自动生成）
// Bundle Version: 2.0.0
// Contract Version: 2 (100% 向后兼容 1.0.0+26112701 单入口客户端)
// 上游溯源：
//   - jackotom/hongguo-drama v8.4.0–v8.5 (commits 6816bf56f6cc692158a031724e961376a0b9cdc7,
//     94423cb3fb31b71c92fc30fa723cf98c01a506f9):
//     src/native/{sm3,playback-signature,playback-v5,playback-device,app-source,hongguo}.js
//   - N3urda/hongguoTV commits 69f219ef9c (36-field Medusa v5 device envelope),
//     615b0c5b5e3fc5202512da6c279ba4498736bbea (episode directory completeness & fallback),
//     7444bb01aec7b0420740103e551c45f1f66101c9, 18c37c2afd0567520135abcae312352542f09083,
//     eea73e6a45569a2cbbb9440f7cd5290c459b0b70
//   - beilunyang/openhongguo (Apache-2.0): public anonymous API path conventions
//   - woshishiq1/drpys commit 22261adfa31435e3b3ef5a730b8a2a75bcaf1715
//
(function (global) {
  'use strict';
  if (typeof global.__registerModule !== "function") {
    throw new Error("ShortplayJsRuntime shim not loaded");
  }

  // ---- module: sm3.js ----
  global.__registerModule("sm3.js", function (require, module, exports) {
// SPDX-License-Identifier: GPL-3.0-only
// Upstream: jackotom/hongguo-drama v8.4.0 (commit 6816bf56f6cc692158a031724e961376a0b9cdc7, src/native/sm3.js).
// SM3 (GB/T 32905), pure JavaScript: Electron's bundled crypto may omit SM3.
module.exports = function sm3(input) {
  const source = Buffer.isBuffer(input) ? input : Buffer.from(input);
  const data = Buffer.alloc(Math.ceil((source.length + 9) / 64) * 64);
  source.copy(data);
  data[source.length] = 0x80;
  data.writeBigUInt64BE(BigInt(source.length) * 8n, data.length - 8);
  const state = new Uint32Array([0x7380166f, 0x4914b2b9, 0x172442d7, 0xda8a0600, 0xa96f30bc, 0x163138aa, 0xe38dee4d, 0xb0fb0e4e]);
  const words = new Uint32Array(68);
  const rotate = (x, n) => ((x << (n & 31)) | (x >>> ((32 - n) & 31))) >>> 0;
  for (let offset = 0; offset < data.length; offset += 64) {
    for (let i = 0; i < 16; i++) words[i] = data.readUInt32BE(offset + i * 4);
    for (let i = 16; i < 68; i++) {
      const x = words[i - 16] ^ words[i - 9] ^ rotate(words[i - 3], 15);
      words[i] = x ^ rotate(x, 15) ^ rotate(x, 23) ^ rotate(words[i - 13], 7) ^ words[i - 6];
    }
    let [a, b, c, d, e, f, g, h] = state;
    for (let i = 0; i < 64; i++) {
      const a12 = rotate(a, 12);
      const s1 = rotate((a12 + e + rotate(i < 16 ? 0x79cc4519 : 0x7a879d8a, i)) >>> 0, 7);
      const s2 = s1 ^ a12;
      const ff = i < 16 ? a ^ b ^ c : (a & b) | (a & c) | (b & c);
      const gg = i < 16 ? e ^ f ^ g : (e & f) | (~e & g);
      const t1 = (ff + d + s2 + (words[i] ^ words[i + 4])) >>> 0;
      const t2 = (gg + h + s1 + words[i]) >>> 0;
      d = c; c = rotate(b, 9); b = a; a = t1;
      h = g; g = rotate(f, 19); f = e;
      e = (t2 ^ rotate(t2, 9) ^ rotate(t2, 17)) >>> 0;
    }
    const next = [a, b, c, d, e, f, g, h];
    for (let i = 0; i < 8; i++) state[i] ^= next[i];
  }
  const digest = Buffer.alloc(32);
  for (let i = 0; i < 8; i++) digest.writeUInt32BE(state[i], i * 4);
  return digest;
};

  });

  // ---- module: playback-signature.js ----
  global.__registerModule("playback-signature.js", function (require, module, exports) {
// SPDX-License-Identifier: GPL-3.0-only
// Playback-only 551 Argus/Ladon signing; transport and registered identities remain in their existing modules.
// Adapted from N3urda/hongguoTV 7444bb01aec7b0420740103e551c45f1f66101c9,
// kotlin-tv/core/src/main/kotlin/com/hongguotv/core/Argus.kt (blob 9f1b06f16c778f07d1bd9e1f8e9a596590e57213).
// Upstream attributes GPL-3.0-only ch6vip/fqapp rust/src/sign/{argus,simon,ladon,protobuf}.rs.
// Public protocol constants below are not account credentials. Legacy Gorgon/registration code is excluded.
const crypto = require('node:crypto');
const sm3 = require('./sm3');
const LICENSE_ID = 1611921764n;
const SIGN_KEY = Buffer.from('fc78e0a9657a0c748ce51559903ccf03510e51d3cff232d71343e88a321c5304', 'hex');
const AES_KEY = Buffer.from('d31e3718288a1027baab59f146a09a9c', 'hex');
const AES_IV = Buffer.from('ea180a0336ed352fcd24e4d50018ae54', 'hex');
const MAGIC8 = Buffer.from('f2f7fcfff2f7fcff', 'hex');
const TAIL9 = Buffer.from('eafb2cfe8568519154', 'hex');
const u64 = value => BigInt.asUintN(64, value);
const rol64 = (value, bits) => u64((u64(value) << BigInt(bits)) | (u64(value) >> BigInt(64 - bits)));
const ror64 = (value, bits) => rol64(value, 64 - bits);
const integer = value => {
  if (typeof value === 'bigint') return value;
  if (!Number.isSafeInteger(value)) throw new TypeError('Safe integer or BigInt required');
  return BigInt(value);
};
const le64 = value => { const out = Buffer.alloc(8); out.writeBigUInt64LE(u64(value)); return out; };
function varint(value) {
  let n = BigInt.asUintN(32, integer(value));
  const out = [];
  while (n >= 128n) { out.push(Number(n & 127n) | 128); n >>= 7n; }
  out.push(Number(n));
  return Buffer.from(out);
}
class ProtoBuf {
  constructor() { this.parts = []; }
  putVarint(tag, value) { this.parts.push(varint(BigInt(tag) << 3n), varint(value)); return this; }
  putBytes(tag, bytes) { const value = Buffer.from(bytes); this.parts.push(varint((BigInt(tag) << 3n) | 2n), varint(value.length), value); return this; }
  putUtf8(tag, value) { return this.putBytes(tag, Buffer.from(value, 'utf8')); }
  putProtobuf(tag, value) { return this.putBytes(tag, value.toBuf()); }
  toBuf() { return Buffer.concat(this.parts); }
}
// The code uses four u64 key words and two u64 block words, despite the upstream size comment.
const Simon = {
  keyExpansion(key) {
    if (!Array.isArray(key) || key.length !== 4) throw new TypeError('Four Simon key words required');
    const expanded = key.map(value => u64(integer(value)));
    for (let i = 4; i < 72; i++) {
      let tmp = ror64(expanded[i - 1], 3) ^ expanded[i - 3];
      tmp ^= ror64(tmp, 1);
      const bit = (0x3dc94c3a046d678bn >> BigInt((i - 4) % 62)) & 1n;
      expanded.push(u64(~expanded[i - 4] ^ tmp ^ bit ^ 3n));
    }
    return expanded;
  },
  encrypt(left, right, key) {
    let x = u64(integer(left)), y = u64(integer(right));
    for (const roundKey of Simon.keyExpansion(key)) {
      const previous = y;
      y = u64(x ^ (rol64(y, 1) & rol64(y, 8)) ^ rol64(y, 2) ^ roundKey);
      x = previous;
    }
    return [x, y];
  },
};
const pad16 = data => Buffer.concat([data, Buffer.alloc(16 - data.length % 16, 16 - data.length % 16)]);
function queryParam(query, name) {
  const decode = value => { try { return decodeURIComponent(value.replace(/\+/g, ' ')); } catch { return value; } };
  for (const part of query.split('&')) {
    const at = part.indexOf('='), key = at < 0 ? part : part.slice(0, at);
    if (decode(key) === name) return decode(at < 0 ? '' : part.slice(at + 1));
  }
  return null;
}
const Argus = {
  bodyHash(stubHex) {
    if (!stubHex) return sm3(Buffer.alloc(16)).subarray(0, 6);
    const bytes = /^(?:[a-f\d]{2})+$/i.test(stubHex) ? Buffer.from(stubHex, 'hex') : Buffer.alloc(0);
    return sm3(bytes).subarray(0, 6);
  },
  queryHash(query) { return sm3(query ? Buffer.from(query, 'utf8') : Buffer.alloc(16)).subarray(0, 6); },
  sign(query, stubHex, ts, aid, licenseId, deviceId, installId, randField) {
    if (typeof query !== 'string' || typeof stubHex !== 'string' || typeof deviceId !== 'string' || typeof installId !== 'string') throw new TypeError('String protocol fields required');
    const bean = new ProtoBuf().putVarint(1, 1077940818).putVarint(2, 2).putVarint(3, randField)
      .putUtf8(4, String(integer(aid) === 0n ? 1967n : integer(aid))).putUtf8(5, deviceId)
      .putUtf8(6, String(integer(licenseId) === 0n ? LICENSE_ID : integer(licenseId)))
      .putUtf8(7, queryParam(query, 'version_name') || '').putUtf8(8, 'v04.04.05-ov-android')
      .putVarint(9, 134744640).putBytes(10, Buffer.alloc(8)).putVarint(11, 0).putVarint(12, integer(ts) << 1n)
      .putBytes(13, Argus.bodyHash(stubHex)).putBytes(14, Argus.queryHash(query))
      .putProtobuf(15, new ProtoBuf().putVarint(1, 1).putVarint(2, 1).putVarint(3, 1).putVarint(7, 0xc792eccc))
      .putUtf8(16, installId).putUtf8(20, 'none').putVarint(21, 738)
      .putProtobuf(23, new ProtoBuf().putUtf8(1, 'NX551J').putVarint(2, 8196).putVarint(4, 0x80e0d800)).putVarint(25, 2);
    const protobuf = pad16(bean.toBuf()), key = Array.from({ length: 4 }, (_, i) => SIGN_KEY.readBigUInt64LE(i * 8));
    const blocks = [];
    for (let at = 0; at < protobuf.length; at += 16) {
      const encrypted = Simon.encrypt(protobuf.readBigUInt64LE(at), protobuf.readBigUInt64LE(at + 8), key);
      blocks.push(le64(encrypted[0]), le64(encrypted[1]));
    }
    const framed = Buffer.concat([MAGIC8, ...blocks, TAIL9]);
    for (let i = 8; i < framed.length; i++) framed[i] ^= MAGIC8[i % 8];
    const padded = pad16(Buffer.concat([framed.reverse(), Buffer.from('ao', 'ascii')]));
    const cipher = crypto.createCipheriv('aes-128-cbc', AES_KEY, AES_IV);
    cipher.setAutoPadding(false);
    return Buffer.concat([Buffer.from('f281', 'hex'), cipher.update(padded), cipher.final()]).toString('base64');
  },
};
const Ladon = {
  encrypt(ts, licenseId, aid, randomBytes) {
    if (!Buffer.isBuffer(randomBytes) || randomBytes.length !== 4) throw new TypeError('Four Ladon random bytes required');
    const aidText = integer(aid).toString();
    const digest = crypto.createHash('md5').update(Buffer.concat([randomBytes, Buffer.from(aidText)])).digest('hex');
    const ascii = Buffer.from(digest, 'ascii'), words = Array.from({ length: 4 }, (_, i) => ascii.readBigUInt64LE(i * 8));
    const table = [words[0]], queue = words.slice(2);
    let b0 = words[0], b8 = words[1];
    for (let i = 0; i < 34; i++) {
      let x8 = u64(ror64(b8, 8) + b0) ^ BigInt(i);
      queue.push(x8);
      x8 ^= rol64(b0, 3);
      table.push(u64(x8)); b0 = u64(x8); b8 = queue.shift();
    }
    const input = pad16(Buffer.from(`${integer(ts)}-${integer(licenseId)}-${aidText}`, 'ascii')), out = Buffer.alloc(input.length);
    for (let at = 0; at < input.length; at += 16) {
      let a = input.readBigUInt64LE(at), b = input.readBigUInt64LE(at + 8);
      for (let i = 0; i < 34; i++) { b = table[i] ^ u64(a + ror64(b, 8)); a = b ^ rol64(a, 3); }
      out.writeBigUInt64LE(u64(a), at); out.writeBigUInt64LE(u64(b), at + 8);
    }
    return Buffer.concat([randomBytes, out]).toString('base64');
  },
};
function signPlayer({ query, body = null, ts, randField, ladonRandom }) {
  if (typeof query !== 'string' || body !== null && !Buffer.isBuffer(body)) throw new TypeError('Final query string and raw Buffer body required');
  const aidValue = queryParam(query, 'aid');
  let aid = 1967n;
  if (/^[+-]?\d+$/.test(aidValue || '')) {
    const candidate = BigInt(aidValue);
    if (candidate >= -(1n << 63n) && candidate < 1n << 63n) aid = candidate;
  }
  const timestamp = integer(ts), stub = body?.length ? crypto.createHash('md5').update(body).digest('hex') : '';
  if (randField === undefined) randField = crypto.randomBytes(4).readInt32LE();
  if (ladonRandom === undefined) ladonRandom = crypto.randomBytes(4);
  const headers = { 'x-ss-req-ticket': String(timestamp * 1000n), 'x-khronos': String(timestamp),
    'x-ladon': Ladon.encrypt(timestamp, LICENSE_ID, aid, ladonRandom),
    'x-argus': Argus.sign(query, stub, timestamp, aid, LICENSE_ID, queryParam(query, 'device_id') || '', '', randField) };
  if (stub) headers['x-ss-stub'] = stub;
  return headers;
}
module.exports = { signPlayer, Argus, Ladon, ProtoBuf, Simon };

  });

  // ---- module: playback-v5.js ----
  global.__registerModule("playback-v5.js", function (require, module, exports) {
// SPDX-License-Identifier: GPL-3.0-only
// Port of N3urda/hongguoTV 18c37c2afd0567520135abcae312352542f09083:
// Signer.kt, AesV3.kt, V5Constants.kt; originally drpys 22261ad (GPL-3.0).
// Public wire constants, no captured sessions, SDK, VM or PolyForm implementation.
'use strict';

const crypto = require('node:crypto');
const { gunzipSync } = require('node:zlib');
const sm3 = require('./sm3');
const PROCESS_NONCE = crypto.randomBytes(18).toString('base64url');
const PROCESS_STARTED = Date.now();
const MAGIC = Buffer.from('2d4b4fca49750d433fb5ae2c226dcc56', 'hex');
const SIGN_KEY = Buffer.from('b23c2a470a20d105dc3f8c4438f8272ed46d6c89ffdcdedd5108698d26e9489d', 'hex');
const SBOX = Buffer.from('53290fe9e51f316f90f74a7e034d367784ab49237cd0135cdc632c322fd3be0e2624a417ecd9151a7ff64f60730a87f9445ec6ada2f865d22b696c4188f24c0df37b75510b939f6bc2fe6883e68bc8c722181ba0bdb08c9871b50c9a16b46eea8eed20ba4b8a14e0fcf1468dbbef05a93e5a9d7dcf06898635c1fd99f5de287a80c594daaab19b6279fbd75070cb52eb2555c456e39e7839853874e2f0013ac0b64742d8ca10e4b79c955de8b843ce4ed464a6a72ed508091c92e7b3eedd1e1dd12afac321618fa3d65f9167c982f43d66a53c6a1997585b346dbf9672ff37cdbc073b2dae11453304df00815476b2a13fccdb30b957a8acafe127400248591238922563e36406d37a24100b7902a028044e218453c2a399199c9d13dc40c55ba67e502273850ebdc1a2e2188b8f2d9e3cb909b8c46a2a9f4a6dd93007eafa65b7b3a881aa908cc74f0ad76bbbb58617c37012ca05a469fd44e62eecf1e4272ce860c0ae5eadf99b20d8f0234174006f3f110d7657d01645d4eff8f71471cbfe1cb2f52648727bf3c9de55153e031b4d61757db63dbf7782eeafe9018a8891362fb14759ac32bab03b349aeb5a377c5156be4c8dfbe13a684bda39cf836697c894545fe0f2491acea9fc6252f4ff1e0fe72bd2df6e67a7f635e5bcc6d1a5dd951d89960887a18eb40c785cdb1f80ed42299333ab98cdd67f316cd54346585dccd759fb722789b08807cc0fda293f7e5e1819bb0353517020b31d3d00374952bea2c421e862040a9ec892a05b266b7a0d0cc316f483b81af39715657ffe32ad8de0c13077646035236ee5363e5f900e9a7cf850a81cd9960b6df73317226f99eaa6fff15cec34acb98246639b918ab2851466a7cdfc4ad1b52c2ae95a58d3734e47ddd5b7560193f644ef9c408b7dee39b4d6aabf4de761e3252d4c7ba3843187745d55e6a5db05d42b45caed43c0c5d0b64bfa9d94a4a9d8f2f0e1a108dcfd288fd2bc1fc7bd675412138169cb09249875ba3b68cfb11180afae104fc9789571c6dfce02413886796ae21e3c488cc21b9f423a066c2eabf98e2fdeeb5776e4f5d09a515ba58cbbab3e37b09fd4f6d9244df80512e84cd7956be301cf64f1429d58577cc241f3a2c655144f81aaf95a4e108da894b38970561ae9002619fbbac91fa922ed202bfc62cb08e0de2a7f3631435f8b47c8a3c563b4db4071ce74c46da6fa696a9e282d1e825d663b93bfd56c48dce1884bb10fccea063929f746443fd830a4232e53da21a1f2d1bdfebc3a02c10a1b8ad31d04fd616590d272ac737e98eb33af60528716bee78ec0ee8699031177277d9cff32542c67caf5f44591681335ae0e178f3409a7803db83892dde5b9b7f0c750e24aef077badd678a09b850b84ec1597e4963cb5e675df1c0d6fb618496ecd76c35c798325590c2fb27a5e', 'hex');
const HASH_TABLE = [0xebb64faf,0x7aadcc2,0xcf3187bf,0xe01138ff,0x6d0bfcff,0x5a30a3be,0xb41ad638,0x34180eb8,0xf233eb6f,0xb1a584cc,0xccc30dc7,0x47d1db51,0xd55653de,0x70a84fa1,0x57473c12,0xf76f0288,0x2c077f0a,0xda0dcad0,0xfbb86f6c,0xfdc4cf00,0x688a020d,0xe676c6a6,0x8cd6338b,0x1a3c8d0e,0xcce8b06b,0x6ad0ed0b,0xa0522717,0xdc71ac83,0x2285db71,0xd5b4dda6,0x736f8650,0x6560306c,0x617ce2a6,0xe423417e,0xa40e143,0x544e4032,0x88dffb2a,0x716c1ae0,0x4c467a88,0x5b23bb3,0xe1d0b866,0xbaa3dcb8,0xae3374d3,0xc3381a50,0x1702f75b,0xfe6da368,0xf0b4cf48,0x4e0ffbb8,0x72aad10d,0x26c53a3d,0xf2bce0f6,0xb4557581,0x4a257fdd,0x8c3182a2,0xab0b3b86,0x3d5dfb14,0x4f103634,0xd37b52d7,0x444eff16,0xeb0a33d1,0x6ca86f6e,0x284ba7,0x8387cfa,0x5fb37586];
const md5 = value => crypto.createHash('md5').update(value).digest();
const random32 = () => crypto.randomBytes(4).readUInt32LE();
const rol32 = (value, count) => ((value << (count & 31)) | (value >>> ((32 - count) & 31))) >>> 0;
const ror32 = (value, count) => rol32(value, -count);
const u64 = value => BigInt.asUintN(64, value);
const ror64 = (value, count) => u64((value >> BigInt(count)) | (value << BigInt(64 - count)));
function le32(value) { const out = Buffer.alloc(4); out.writeUInt32LE(value >>> 0); return out; }
function xor(a, b) { return Buffer.from(a.map((value, i) => value ^ b[i])); }
function varint(value) {
  let n = BigInt(value);
  const out = [];
  while (n > 127n) { out.push(Number(n & 127n) | 128); n >>= 7n; }
  out.push(Number(n));
  return Buffer.from(out);
}
function proto(fields) {
  return Buffer.concat(fields.map(([tag, value, type]) => {
    if (type === 'sint') {
      const n = BigInt(value);
      return Buffer.concat([varint(tag * 8), varint(n < 0n ? -n * 2n - 1n : n * 2n)]);
    }
    const bytes = Buffer.isBuffer(value) ? value : Buffer.from(value);
    return bytes.length ? Buffer.concat([varint(tag * 8 + 2), varint(bytes.length), bytes]) : Buffer.alloc(0);
  }));
}
function getIv(initial, bytes) {
  let value = initial;
  for (let i = 0; i < bytes.length; i++) value = (i & 1) === 0
    ? (value >>> 4) ^ value ^ (value << 6) ^ bytes[i]
    : ~((value >>> 7) ^ value ^ (bytes[i] | (value << 12)));
  return value >>> 0;
}
function branch(query, body, ts) { return getIv(getIv(getIv(0x20230928, query), body), le32(ts)) & 15; }
function sumMd5(bytes) {
  let check = 0x20220420;
  for (let i = 0; i < 12; i++) {
    const temp = (check >>> ((i & 1) === 0 ? 3 : 5)) ^ check;
    check = ((i & 1) === 0 ? bytes[i] ^ (check << 7) : ~(bytes[i] | (check << 11))) ^ temp;
  }
  return ((check | 4) ^ 0x1000000) >>> 0;
}

function hashF13(query, body, ts) {
  if (branch(query, body, ts) !== 12) throw new Error('Unsupported v5 hash branch');
  const seed = 0x9d4a97c2, count = (seed + ts) >>> 0;
  const table = HASH_TABLE.map(value => ror32(value, count + 1));
  const shift = (count + 2) & 7;
  const pad = Buffer.from([0xfa, 0x45, 0x61, 0xd7].map(value => ((value | (value << 8)) >>> shift) & 255));
  const data = Buffer.concat([query, body, le32(ts), pad, Buffer.from('00000000000001a0', 'hex')]);
  const schedule = [];
  for (let i = 0; i < data.length; i += 4) schedule.push(data.readUInt32BE(i));
  for (let i = 0; i < 112; i++) {
    const x = schedule[i + 1], y = schedule[i + 14];
    schedule.push((schedule[i] + schedule[i + 9] + (rol32(x, 14) ^ rol32(x, 25) ^ (x >>> 3))
      + (rol32(y, 13) ^ rol32(y, 15) ^ (y >>> 10))) >>> 0);
  }
  const initial = [0x7aba4fc8, 0x67166507, 0x6403fa00, 0x340f512f, 984304912, 3005047866, 2874125293, 2152413264]
    .map(value => ror32(value, count));
  const state = initial.slice();
  // v5 branch 12 state selection: (1,3,4,0,6,5,2,0,7,7), exactly 96 rounds.
  for (let i = 0; i < 96; i++) {
    const base = seed + i;
    const n1 = ((state[4] ^ state[0]) & state[1]) ^ state[4];
    const n2 = rol32(state[1], 26) ^ rol32(state[1], 21) ^ rol32(state[1], 7);
    const n4 = (schedule[base & 127] + n1 + n2 + table[base & 63] + state[6]) >>> 0;
    const n5 = rol32(state[3], 30) ^ rol32(state[3], 19) ^ rol32(state[3], 10);
    const n6 = (state[3] & state[5]) | ((state[3] | state[5]) & state[2]);
    const old = state[7];
    state.unshift(state.pop());
    state[7] = (n5 + n6 + n4) >>> 0;
    state[0] = (old + n4) >>> 0;
  }
  const output = Buffer.alloc(32);
  for (let i = 0; i < 8; i++) output.writeUInt32BE((state[i] + initial[i]) >>> 0, i * 4);
  const folded = xor(output.subarray(0, 16), output.subarray(16));
  return Buffer.concat([folded, le32(sumMd5(folded) | 0x20)]);
}

// Protocol-specific two-round carrier; this is not standard AES.
class CarrierV5 {
  constructor(key, ts) {
    const word = ts & 3;
    this.box = SBOX.subarray(word * 256, (word + 1) * 256);
    this.con = [[2,0,3,1], [1,3,2,0], [3,2,1,0], [2,3,1,0]][word];
    this.order = [
      [0,9,14,15,4,13,2,7,8,1,6,3,12,5,10,11],
      [0,9,14,11,4,13,2,3,8,1,6,15,12,5,10,7],
      [0,9,14,3,4,13,2,15,8,1,6,11,12,5,10,7],
      [0,9,14,15,4,13,2,3,8,1,6,11,12,5,10,7],
    ][word];
    const initial = [0xbbb5de72, 0xd4638d5b, 0x92a5f73b, 0x89f8a1c9][word];
    const expanded = Buffer.concat([xor(Buffer.concat(Array.from({ length: 4 }, () => le32(initial))), key), Buffer.alloc(32)]);
    let rounds = 8;
    for (let i = 4; i < 12; i++) {
      const at = 4 * (i - 1);
      let a = expanded[at], b = expanded[at + 1], c = expanded[at + 2], d = expanded[at + 3];
      if ((i & 3) === 0) {
        const temp = ((initial >> (rounds & 24)) ^ this.box[b]) & 255;
        b = this.box[c]; c = this.box[d]; d = this.box[a]; a = temp;
      }
      rounds += 2;
      expanded[at + 4] = a ^ expanded[at - 12]; expanded[at + 5] = b ^ expanded[at - 11];
      expanded[at + 6] = c ^ expanded[at - 10]; expanded[at + 7] = d ^ expanded[at - 9];
    }
    this.keys = Array.from({ length: 12 }, (_, i) => expanded.subarray(i * 4, i * 4 + 4));
  }
  block(value) {
    let rows = Array.from({ length: 4 }, (_, i) => Array.from(value.subarray(i * 4, i * 4 + 4)));
    const add = offset => {
      for (let i = 0; i < 4; i++) for (let j = 0; j < 4; j++) rows[i][j] ^= this.keys[offset + i][this.con[j]];
    };
    add(0);
    for (let round = 1; round <= 2; round++) {
      const before = rows.map(row => row.map(value => this.box[value]));
      const flat = this.con.flatMap(i => before[i]);
      rows = Array.from({ length: 4 }, (_, i) => this.order.slice(i * 4, i * 4 + 4).map(at => flat[at]));
      if (round === 1) {
        rows = rows.map(row => this.con.map(at => row[at]));
        const xt = x => ((x << 1) ^ ((x & 128) ? 0x1b : 0)) & 255;
        for (let i = 0; i < 4; i++) {
          const t = rows[0][i] ^ rows[1][i] ^ rows[2][i] ^ rows[3][i], u = rows[0][i];
          rows[0][i] ^= t ^ xt(rows[0][i] ^ rows[1][i]);
          rows[1][i] ^= t ^ xt(rows[1][i] ^ rows[2][i]);
          rows[2][i] ^= t ^ xt(rows[2][i] ^ rows[3][i]);
          rows[3][i] ^= t ^ xt(rows[3][i] ^ u);
        }
      }
      add(round * 4);
    }
    for (let i = 0; i < 4; i++) for (let j = 0; j < 4; j++) rows[i][j] ^= this.keys[4 + i][j];
    return Buffer.from(rows.flat());
  }
  encrypt(source, iv) {
    if (source.length < 248) throw new RangeError('V5 carrier requires at least 248 bytes');
    const wire = [6,5,3,4,2,7,1,0], compact = [1,7,3,6,2,0,4,5];
    const plaintext = Buffer.alloc(32);
    for (let i = 0; i < 31; i++) for (let j = 0; j < 8; j++) {
      plaintext[i] |= ((source[i * 8 + j] >>> wire[j]) & 1) << compact[j];
    }
    plaintext[31] = 1;
    const first = this.block(xor(plaintext.subarray(0, 16), iv));
    const key = Buffer.concat([first, this.block(xor(plaintext.subarray(16), first))]);
    const output = Buffer.from(source);
    for (let i = 0; i < 31; i++) for (let j = 0; j < 8; j++) {
      const at = i * 8 + j;
      output[at] = (output[at] & ~(1 << wire[j])) | (((key[i] >>> compact[j]) & 1) << wire[j]);
    }
    return Buffer.concat([key.subarray(31), output]);
  }
}

function xmxor(data, key) {
  const encoded = Buffer.alloc(data.length);
  for (let i = 0; i < data.length; i++) {
    const at = (i * 4) & 28, d0 = key[at], d1 = key[at + 1];
    let value = (~((((data[i] << 4) | (data[i] >>> 4)) & 255) + d0)) ^ d1;
    value = (((value & 255) << 3) | ((value & 255) >>> 5)) & 255;
    encoded[data.length - i - 1] = ~(((value + d1) & 255) ^ d0) & 255;
  }
  const last = encoded.at(-1) ^ encoded.at(-2), first = encoded[0];
  encoded[0] = (~last + first) & 255;
  encoded[1] = ((encoded[0] ^ encoded.at(-1) ^ 254) + encoded[1]) & 255;
  encoded[2] = (encoded[2] + ((last - first) ^ (((encoded[1] << 3) | (encoded[1] >>> 5)) & 255) ^ 2)) & 255;
  for (let i = 0; i < encoded.length - 4; i++) {
    const temp = (((encoded[i + 2] << 3) | (encoded[i + 2] >>> 5)) & 255) ^ encoded[i + 1] ^ (i + 3);
    encoded[i + 3] = (~temp + encoded[i + 3]) & 255;
  }
  encoded[encoded.length - 1] ^= encoded.at(-2);
  let sum = 0;
  for (let i = 1; i < encoded.length; i++) sum += encoded[i];
  encoded[0] = ((encoded[0] ^ encoded[1]) + sum) & 255;
  return encoded;
}

function medusa(query, f13, ts, who, field21 = 377) {
  const flags = Buffer.alloc(8);
  const device = proto([[1,1,'sint'], [2,2,'sint'], [3,'8662'], [4,who.device_id],
    [5,PROCESS_NONCE], [6,'!noperm!'], [12,'Asia/Shanghai,8'], [13,'zh_CN'],
    [22,who.os_version], [25,PROCESS_STARTED,'sint'], [30,who.device_type], [31,'HONOR'],
    [32,who.device_type], [34,'HONOR']]);
  const env = proto([[6,'v04.10.03.04-bugfix'], [8,who.channel], [12,device], [14,who.version_name]]);
  const message = proto([[1,MAGIC], [2,5,'sint'], [3,random32(),'sint'], [4,'8662'], [5,who.device_id],
    [6,'646637794'], [7,who.version_name], [8,'v04.10.03-ml-android'], [9,0x040a0300,'sint'],
    [10,flags], [12,ts,'sint'], [13,f13], [14,query.subarray(0,6)],
    [15,proto([[1,1,'sint'], [2,1,'sint'], [3,1,'sint'], [5,1,'sint']])],
    [17,ts,'sint'], [20,'none'], [21,field21,'sint'], [23,env],
    [24,'{"cmr":16777216,"cmr2":16777216,"un_h":11,"vpn":0,"kd":0,"dyn":"","do":1,"tk":true}']]);
  const nonce = random32(), high = (nonce >>> 16) & 255;
  const hash = sm3(Buffer.concat([SIGN_KEY, le32(nonce), SIGN_KEY]));
  const seed = le32(~(((high << 11) | (nonce >>> 24)) ^ (high >>> 5) ^ high));
  const transformed = Buffer.concat([flags, xmxor(message, hash)]).reverse();
  for (let i = 0; i < transformed.length; i++) transformed[i] ^= seed[(~i) & 3];
  const check = 0x18000001 | ((query[0] & 63) << 14) | ((f13[0] & 63) << 8);
  const packed = Buffer.concat([Buffer.from([0xca]), le32(random32()), le32(check), transformed,
    Buffer.from([nonce >>> 16, nonce >>> 24])]);
  const encrypted = new CarrierV5(md5(SIGN_KEY.subarray(0,16)), ts).encrypt(packed, md5(SIGN_KEY.subarray(16)));
  const prefix = Buffer.concat([le32(5), MAGIC]), time = le32(ts);
  for (let i = 0; i < prefix.length; i++) prefix[i] ^= time[i & 3];
  return Buffer.concat([prefix, Buffer.from([nonce, nonce >>> 8, 0, 1]), encrypted]).toString('base64');
}

function helios(ts) {
  const nonce = le32(random32());
  const ascii = Buffer.from(md5(Buffer.concat([nonce, Buffer.from('8662')])).toString('hex'));
  const words = Array.from({ length: 4 }, (_, i) => ascii.readBigUInt64LE(i * 8));
  const table = [words[0]];
  let b0 = words.shift(), b8 = words.shift();
  for (let i = 0; i < 34; i++) {
    let value = u64(ror64(b8, 8) + b0) ^ BigInt(i);
    words.push(value); value = u64(value ^ ror64(b0, 61));
    table.push(value); b0 = value; b8 = words.shift();
  }
  const text = Buffer.from(`${ts}-646637794-8662`);
  const padding = 16 - text.length % 16;
  const data = Buffer.concat([text, Buffer.alloc(padding, padding)]), output = Buffer.alloc(data.length);
  for (let at = 0; at < data.length; at += 16) {
    let a = data.readBigUInt64LE(at), b = data.readBigUInt64LE(at + 8);
    for (let i = 0; i < 34; i++) { b = u64(table[i] ^ (a + ror64(b, 8))); a = u64(b ^ ror64(a, 61)); }
    output.writeBigUInt64LE(a, at); output.writeBigUInt64LE(b, at + 8);
  }
  return Buffer.concat([nonce, output]).toString('base64');
}

function plainObject(value) {
  if (!value || typeof value !== 'object') return false;
  const prototype = Object.getPrototypeOf(value);
  return prototype === null || Object.getPrototypeOf(prototype) === null;
}
function encode(value) {
  // Match upstream URLEncoder: spaces are %20, '*' and '~' stay literal.
  return encodeURIComponent(value).replace(/[!'()]/g, ch => `%${ch.charCodeAt(0).toString(16).toUpperCase()}`);
}
function validatedValues(values) {
  if (!plainObject(values) || Object.getOwnPropertySymbols(values).length) throw new TypeError('V5 values must be a plain string record');
  const result = Object.create(null), entries = Object.entries(Object.getOwnPropertyDescriptors(values));
  if (entries.length > 128) throw new RangeError('Too many V5 query fields');
  for (const [key, descriptor] of entries) {
    const value = descriptor.value;
    if (!descriptor.enumerable || !Object.hasOwn(descriptor, 'value') || !key || key.length > 128 ||
        typeof value !== 'string' || value.length > 8192 || /[\u0000-\u001f\u007f-\u009f]/.test(key + value)) {
      throw new TypeError('V5 query fields must be bounded strings without control characters or accessors');
    }
    try { encode(key); encode(value); } catch { throw new TypeError('V5 query fields must be valid Unicode'); }
    result[key] = value;
  }
  for (const key of ['device_id', 'iid']) {
    if (!/^[1-9]\d{0,29}$/.test(result[key] || '')) throw new TypeError(`V5 ${key} must be a positive decimal string`);
  }
  for (const key of ['cdid', 'version_name', 'channel', 'os_version', 'device_type']) {
    if (!result[key] || !result[key].trim() || result[key].length > 128) throw new TypeError(`V5 ${key} is required and must be bounded`);
  }
  if (result.aid !== undefined && result.aid !== '8662') throw new TypeError('V5 aid must be 8662');
  return result;
}

function signPlaybackV5(input) {
  if (!plainObject(input)) throw new TypeError('V5 signing options are required');
  const { base, values, body, now = Date.now(), field21 = 377 } = input;
  if (typeof base !== 'string' || base.length > 8192 || /[\s?#]/.test(base)) throw new TypeError('V5 base must be an HTTPS URL without query or fragment');
  let parsed;
  try { parsed = new URL(base); } catch { throw new TypeError('V5 base must be a valid HTTPS URL'); }
  if (parsed.protocol !== 'https:' || parsed.username || parsed.password || parsed.port && parsed.port !== '443') {
    throw new TypeError('V5 base must use HTTPS without credentials or a custom port');
  }
  if (!Number.isSafeInteger(now) || now < 0 || Math.floor(now / 1000) > 0x7fffffff) throw new RangeError('V5 now must be nonnegative integer milliseconds within signed timestamp range');
  if (!Number.isInteger(field21) || field21 < 0 || field21 > 0xffff) throw new RangeError('V5 field21 must be an unsigned 16-bit integer');
  const who = validatedValues(values);
  if (body !== null && !Buffer.isBuffer(body)) throw new TypeError('V5 body must be the original gzip Buffer');
  const hasBody = body !== null;
  if (hasBody && (body.length < 18 || body.length > 2 * 1024 * 1024 || body[0] !== 0x1f || body[1] !== 0x8b || body[2] !== 8)) {
    throw new TypeError('V5 body must be a bounded gzip Buffer');
  }
  if (hasBody) try { gunzipSync(body, { maxOutputLength: 2 * 1024 * 1024 }); } catch { throw new TypeError('V5 body must contain valid bounded gzip data'); }
  const ts = Math.floor(now / 1000), bodyHash = hasBody ? md5(body) : md5(Buffer.alloc(0));
  if (Object.hasOwn(who, 'ts')) who.ts = String(ts);
  for (let offset = 0; offset < 1024; offset++) {
    const ticket = String(now + offset);
    const query = Object.entries({ ...who, _rticket: ticket }).map(([key, value]) => `${encode(key)}=${encode(value)}`).join('&');
    const queryHash = sm3(Buffer.from(query));
    if (branch(queryHash, bodyHash, ts) !== 12) continue;
    const f13 = hashF13(queryHash, bodyHash, ts);
    return { url: `${parsed.href}?${query}`, headers: {
      'x-khronos': String(ts), 'x-helios': helios(ts), 'x-medusa': medusa(queryHash, f13, ts, who, field21),
      ...(hasBody ? { 'x-ss-stub': bodyHash.toString('hex').toUpperCase() } : {}),
    } };
  }
  throw new Error('Unable to select V5 playback signature branch within 1024 tickets');
}

module.exports = { signPlaybackV5 };

  });

  // ---- module: playback-v5-expanded.js ----
  global.__registerModule("playback-v5-expanded.js", function (require, module, exports) {
// SPDX-License-Identifier: GPL-3.0-only
// Based on jackotom/hongguo-drama v8.4.0 src/native/playback-v5.js (commit 6816bf56f6)
// with Medusa v5 expanded 36-field device envelope from N3urda/hongguoTV
// commit 69f219ef9c (2026-11-25, fix(signing): expand Medusa v5 device envelope for 0.16.15).
// Public wire constants, no captured sessions, SDK, VM or PolyForm implementation.
'use strict';

const crypto = require('node:crypto');
const { gunzipSync } = require('node:zlib');
const sm3 = require('./sm3');
const PROCESS_NONCE = crypto.randomBytes(18).toString('base64url');
const DEVICE_TOKEN = 'A' + (PROCESS_NONCE + 'AAAAAAAAAAAAAAAAAAAAAAAA').slice(0, 24);
const PROCESS_STARTED = Date.now();
const MAGIC = Buffer.from('2d4b4fca49750d433fb5ae2c226dcc56', 'hex');
const SIGN_KEY = Buffer.from('b23c2a470a20d105dc3f8c4438f8272ed46d6c89ffdcdedd5108698d26e9489d', 'hex');
const SBOX = Buffer.from('53290fe9e51f316f90f74a7e034d367784ab49237cd0135cdc632c322fd3be0e2624a417ecd9151a7ff64f60730a87f9445ec6ada2f865d22b696c4188f24c0df37b75510b939f6bc2fe6883e68bc8c722181ba0bdb08c9871b50c9a16b46eea8eed20ba4b8a14e0fcf1468dbbef05a93e5a9d7dcf06898635c1fd99f5de287a80c594daaab19b6279fbd75070cb52eb2555c456e39e7839853874e2f0013ac0b64742d8ca10e4b79c955de8b843ce4ed464a6a72ed508091c92e7b3eedd1e1dd12afac321618fa3d65f9167c982f43d66a53c6a1997585b346dbf9672ff37cdbc073b2dae11453304df00815476b2a13fccdb30b957a8acafe127400248591238922563e36406d37a24100b7902a028044e218453c2a399199c9d13dc40c55ba67e502273850ebdc1a2e2188b8f2d9e3cb909b8c46a2a9f4a6dd93007eafa65b7b3a881aa908cc74f0ad76bbbb58617c37012ca05a469fd44e62eecf1e4272ce860c0ae5eadf99b20d8f0234174006f3f110d7657d01645d4eff8f71471cbfe1cb2f52648727bf3c9de55153e031b4d61757db63dbf7782eeafe9018a8891362fb14759ac32bab03b349aeb5a377c5156be4c8dfbe13a684bda39cf836697c894545fe0f2491acea9fc6252f4ff1e0fe72bd2df6e67a7f635e5bcc6d1a5dd951d89960887a18eb40c785cdb1f80ed42299333ab98cdd67f316cd54346585dccd759fb722789b08807cc0fda293f7e5e1819bb0353517020b31d3d00374952bea2c421e862040a9ec892a05b266b7a0d0cc316f483b81af39715657ffe32ad8de0c13077646035236ee5363e5f900e9a7cf850a81cd9960b6df73317226f99eaa6fff15cec34acb98246639b918ab2851466a7cdfc4ad1b52c2ae95a58d3734e47ddd5b7560193f644ef9c408b7dee39b4d6aabf4de761e3252d4c7ba3843187745d55e6a5db05d42b45caed43c0c5d0b64bfa9d94a4a9d8f2f0e1a108dcfd288fd2bc1fc7bd675412138169cb09249875ba3b68cfb11180afae104fc9789571c6dfce02413886796ae21e3c488cc21b9f423a066c2eabf98e2fdeeb5776e4f5d09a515ba58cbbab3e37b09fd4f6d9244df80512e84cd7956be301cf64f1429d58577cc241f3a2c655144f81aaf95a4e108da894b38970561ae9002619fbbac91fa922ed202bfc62cb08e0de2a7f3631435f8b47c8a3c563b4db4071ce74c46da6fa696a9e282d1e825d663b93bfd56c48dce1884bb10fccea063929f746443fd830a4232e53da21a1f2d1bdfebc3a02c10a1b8ad31d04fd616590d272ac737e98eb33af60528716bee78ec0ee8699031177277d9cff32542c67caf5f44591681335ae0e178f3409a7803db83892dde5b9b7f0c750e24aef077badd678a09b850b84ec1597e4963cb5e675df1c0d6fb618496ecd76c35c798325590c2fb27a5e', 'hex');
const HASH_TABLE = [0xebb64faf,0x7aadcc2,0xcf3187bf,0xe01138ff,0x6d0bfcff,0x5a30a3be,0xb41ad638,0x34180eb8,0xf233eb6f,0xb1a584cc,0xccc30dc7,0x47d1db51,0xd55653de,0x70a84fa1,0x57473c12,0xf76f0288,0x2c077f0a,0xda0dcad0,0xfbb86f6c,0xfdc4cf00,0x688a020d,0xe676c6a6,0x8cd6338b,0x1a3c8d0e,0xcce8b06b,0x6ad0ed0b,0xa0522717,0xdc71ac83,0x2285db71,0xd5b4dda6,0x736f8650,0x6560306c,0x617ce2a6,0xe423417e,0xa40e143,0x544e4032,0x88dffb2a,0x716c1ae0,0x4c467a88,0x5b23bb3,0xe1d0b866,0xbaa3dcb8,0xae3374d3,0xc3381a50,0x1702f75b,0xfe6da368,0xf0b4cf48,0x4e0ffbb8,0x72aad10d,0x26c53a3d,0xf2bce0f6,0xb4557581,0x4a257fdd,0x8c3182a2,0xab0b3b86,0x3d5dfb14,0x4f103634,0xd37b52d7,0x444eff16,0xeb0a33d1,0x6ca86f6e,0x284ba7,0x8387cfa,0x5fb37586];
const md5 = value => crypto.createHash('md5').update(value).digest();
const random32 = () => crypto.randomBytes(4).readUInt32LE();
const rol32 = (value, count) => ((value << (count & 31)) | (value >>> ((32 - count) & 31))) >>> 0;
const ror32 = (value, count) => rol32(value, -count);
const u64 = value => BigInt.asUintN(64, value);
const ror64 = (value, count) => u64((value >> BigInt(count)) | (value << BigInt(64 - count)));
function le32(value) { const out = Buffer.alloc(4); out.writeUInt32LE(value >>> 0); return out; }
function xor(a, b) { return Buffer.from(a.map((value, i) => value ^ b[i])); }
function varint(value) {
  let n = BigInt(value);
  const out = [];
  while (n > 127n) { out.push(Number(n & 127n) | 128); n >>= 7n; }
  out.push(Number(n));
  return Buffer.from(out);
}
function proto(fields) {
  return Buffer.concat(fields.map(([tag, value, type]) => {
    if (type === 'sint') {
      const n = BigInt(value);
      return Buffer.concat([varint(tag * 8), varint(n < 0n ? -n * 2n - 1n : n * 2n)]);
    }
    if (type === 'float') {
      const body = Buffer.alloc(4);
      body.writeFloatLE(Number(value));
      return Buffer.concat([varint(tag * 8 + 5), body]);
    }
    const bytes = Buffer.isBuffer(value) ? value : Buffer.from(value);
    return bytes.length ? Buffer.concat([varint(tag * 8 + 2), varint(bytes.length), bytes]) : Buffer.alloc(0);
  }));
}
function getIv(initial, bytes) {
  let value = initial;
  for (let i = 0; i < bytes.length; i++) value = (i & 1) === 0
    ? (value >>> 4) ^ value ^ (value << 6) ^ bytes[i]
    : ~((value >>> 7) ^ value ^ (bytes[i] | (value << 12)));
  return value >>> 0;
}
function branch(query, body, ts) { return getIv(getIv(getIv(0x20230928, query), body), le32(ts)) & 15; }
function sumMd5(bytes) {
  let check = 0x20220420;
  for (let i = 0; i < 12; i++) {
    const temp = (check >>> ((i & 1) === 0 ? 3 : 5)) ^ check;
    check = ((i & 1) === 0 ? bytes[i] ^ (check << 7) : ~(bytes[i] | (check << 11))) ^ temp;
  }
  return ((check | 4) ^ 0x1000000) >>> 0;
}

function hashF13(query, body, ts) {
  if (branch(query, body, ts) !== 12) throw new Error('Unsupported v5 hash branch');
  const seed = 0x9d4a97c2, count = (seed + ts) >>> 0;
  const table = HASH_TABLE.map(value => ror32(value, count + 1));
  const shift = (count + 2) & 7;
  const pad = Buffer.from([0xfa, 0x45, 0x61, 0xd7].map(value => ((value | (value << 8)) >>> shift) & 255));
  const data = Buffer.concat([query, body, le32(ts), pad, Buffer.from('00000000000001a0', 'hex')]);
  const schedule = [];
  for (let i = 0; i < data.length; i += 4) schedule.push(data.readUInt32BE(i));
  for (let i = 0; i < 112; i++) {
    const x = schedule[i + 1], y = schedule[i + 14];
    schedule.push((schedule[i] + schedule[i + 9] + (rol32(x, 14) ^ rol32(x, 25) ^ (x >>> 3))
      + (rol32(y, 13) ^ rol32(y, 15) ^ (y >>> 10))) >>> 0);
  }
  const initial = [0x7aba4fc8, 0x67166507, 0x6403fa00, 0x340f512f, 984304912, 3005047866, 2874125293, 2152413264]
    .map(value => ror32(value, count));
  const state = initial.slice();
  for (let i = 0; i < 96; i++) {
    const base = seed + i;
    const n1 = ((state[4] ^ state[0]) & state[1]) ^ state[4];
    const n2 = rol32(state[1], 26) ^ rol32(state[1], 21) ^ rol32(state[1], 7);
    const n4 = (schedule[base & 127] + n1 + n2 + table[base & 63] + state[6]) >>> 0;
    const n5 = rol32(state[3], 30) ^ rol32(state[3], 19) ^ rol32(state[3], 10);
    const n6 = (state[3] & state[5]) | ((state[3] | state[5]) & state[2]);
    const old = state[7];
    state.unshift(state.pop());
    state[7] = (n5 + n6 + n4) >>> 0;
    state[0] = (old + n4) >>> 0;
  }
  const output = Buffer.alloc(32);
  for (let i = 0; i < 8; i++) output.writeUInt32BE((state[i] + initial[i]) >>> 0, i * 4);
  const folded = xor(output.subarray(0, 16), output.subarray(16));
  return Buffer.concat([folded, le32(sumMd5(folded) | 0x20)]);
}

class CarrierV5 {
  constructor(key, ts) {
    const word = ts & 3;
    this.box = SBOX.subarray(word * 256, (word + 1) * 256);
    this.con = [[2,0,3,1], [1,3,2,0], [3,2,1,0], [2,3,1,0]][word];
    this.order = [
      [0,9,14,15,4,13,2,7,8,1,6,3,12,5,10,11],
      [0,9,14,11,4,13,2,3,8,1,6,15,12,5,10,7],
      [0,9,14,3,4,13,2,15,8,1,6,11,12,5,10,7],
      [0,9,14,15,4,13,2,3,8,1,6,11,12,5,10,7],
    ][word];
    const initial = [0xbbb5de72, 0xd4638d5b, 0x92a5f73b, 0x89f8a1c9][word];
    const expanded = Buffer.concat([xor(Buffer.concat(Array.from({ length: 4 }, () => le32(initial))), key), Buffer.alloc(32)]);
    let rounds = 8;
    for (let i = 4; i < 12; i++) {
      const at = 4 * (i - 1);
      let a = expanded[at], b = expanded[at + 1], c = expanded[at + 2], d = expanded[at + 3];
      if ((i & 3) === 0) {
        const temp = ((initial >> (rounds & 24)) ^ this.box[b]) & 255;
        b = this.box[c]; c = this.box[d]; d = this.box[a]; a = temp;
      }
      rounds += 2;
      expanded[at + 4] = a ^ expanded[at - 12]; expanded[at + 5] = b ^ expanded[at - 11];
      expanded[at + 6] = c ^ expanded[at - 10]; expanded[at + 7] = d ^ expanded[at - 9];
    }
    this.keys = Array.from({ length: 12 }, (_, i) => expanded.subarray(i * 4, i * 4 + 4));
  }
  block(value) {
    let rows = Array.from({ length: 4 }, (_, i) => Array.from(value.subarray(i * 4, i * 4 + 4)));
    const add = offset => {
      for (let i = 0; i < 4; i++) for (let j = 0; j < 4; j++) rows[i][j] ^= this.keys[offset + i][this.con[j]];
    };
    add(0);
    for (let round = 1; round <= 2; round++) {
      const before = rows.map(row => row.map(value => this.box[value]));
      const flat = this.con.flatMap(i => before[i]);
      rows = Array.from({ length: 4 }, (_, i) => this.order.slice(i * 4, i * 4 + 4).map(at => flat[at]));
      if (round === 1) {
        rows = rows.map(row => this.con.map(at => row[at]));
        const xt = x => ((x << 1) ^ ((x & 128) ? 0x1b : 0)) & 255;
        for (let i = 0; i < 4; i++) {
          const t = rows[0][i] ^ rows[1][i] ^ rows[2][i] ^ rows[3][i], u = rows[0][i];
          rows[0][i] ^= t ^ xt(rows[0][i] ^ rows[1][i]);
          rows[1][i] ^= t ^ xt(rows[1][i] ^ rows[2][i]);
          rows[2][i] ^= t ^ xt(rows[2][i] ^ rows[3][i]);
          rows[3][i] ^= t ^ xt(rows[3][i] ^ u);
        }
      }
      add(round * 4);
    }
    for (let i = 0; i < 4; i++) for (let j = 0; j < 4; j++) rows[i][j] ^= this.keys[4 + i][j];
    return Buffer.from(rows.flat());
  }
  encrypt(source, iv) {
    if (source.length < 248) throw new RangeError('V5 carrier requires at least 248 bytes');
    const wire = [6,5,3,4,2,7,1,0], compact = [1,7,3,6,2,0,4,5];
    const plaintext = Buffer.alloc(32);
    for (let i = 0; i < 31; i++) for (let j = 0; j < 8; j++) {
      plaintext[i] |= ((source[i * 8 + j] >>> wire[j]) & 1) << compact[j];
    }
    plaintext[31] = 1;
    const first = this.block(xor(plaintext.subarray(0, 16), iv));
    const key = Buffer.concat([first, this.block(xor(plaintext.subarray(16), first))]);
    const output = Buffer.from(source);
    for (let i = 0; i < 31; i++) for (let j = 0; j < 8; j++) {
      const at = i * 8 + j;
      output[at] = (output[at] & ~(1 << wire[j])) | (((key[i] >>> compact[j]) & 1) << wire[j]);
    }
    return Buffer.concat([key.subarray(31), output]);
  }
}

function xmxor(data, key) {
  const encoded = Buffer.alloc(data.length);
  for (let i = 0; i < data.length; i++) {
    const at = (i * 4) & 28, d0 = key[at], d1 = key[at + 1];
    let value = (~((((data[i] << 4) | (data[i] >>> 4)) & 255) + d0)) ^ d1;
    value = (((value & 255) << 3) | ((value & 255) >>> 5)) & 255;
    encoded[data.length - i - 1] = ~(((value + d1) & 255) ^ d0) & 255;
  }
  const last = encoded.at(-1) ^ encoded.at(-2), first = encoded[0];
  encoded[0] = (~last + first) & 255;
  encoded[1] = ((encoded[0] ^ encoded.at(-1) ^ 254) + encoded[1]) & 255;
  encoded[2] = (encoded[2] + ((last - first) ^ (((encoded[1] << 3) | (encoded[1] >>> 5)) & 255) ^ 2)) & 255;
  for (let i = 0; i < encoded.length - 4; i++) {
    const temp = (((encoded[i + 2] << 3) | (encoded[i + 2] >>> 5)) & 255) ^ encoded[i + 1] ^ (i + 3);
    encoded[i + 3] = (~temp + encoded[i + 3]) & 255;
  }
  encoded[encoded.length - 1] ^= encoded.at(-2);
  let sum = 0;
  for (let i = 1; i < encoded.length; i++) sum += encoded[i];
  encoded[0] = ((encoded[0] ^ encoded[1]) + sum) & 255;
  return encoded;
}

function medusa(query, f13, ts, who, field21 = 312, nowMs = Date.now()) {
  const flags = Buffer.from('4480000000000000', 'hex');
  const brand = (who.device_brand && who.device_brand.trim()) ? who.device_brand : 'HONOR';
  const type = who.device_type;
  const envLaunch = Math.floor(Math.random() * 21) + 100;
  const envPid = Math.floor(Math.random() * 2000) + 10001;
  const device = proto([
    [1, 1, 'sint'], [2, 2, 'sint'], [3, '8662'], [4, who.device_id],
    [5, DEVICE_TOKEN], [6, '!noperm!'],
    [7, -888888, 'sint'], [8, -888888, 'sint'], [9, 3, 'sint'], [10, -888888, 'sint'],
    [11, '!notset!'], [12, 'Asia/Shanghai,8'], [13, 'zh_CN'], [14, 4, 'sint'],
    [16, 0, 'float'], [17, 0, 'float'], [18, 0, 'float'],
    [19, 0, 'float'], [20, 0, 'float'], [21, 0, 'float'],
    [22, who.os_version], [23, 41, 'sint'], [24, 36, 'sint'],
    [25, PROCESS_STARTED, 'sint'], [26, PROCESS_STARTED, 'sint'],
    [27, PROCESS_STARTED, 'sint'], [28, nowMs, 'sint'],
    [29, -1, 'sint'], [30, type], [31, brand], [32, type], [33, type],
    [34, brand], [35, brand], [36, brand], [38, 31, 'sint'],
  ]);
  const env = proto([
    [1, envLaunch, 'sint'], [2, 247235599, 'sint'], [3, 247235596, 'sint'],
    [5, 7, 'sint'], [6, 'v04.10.03.04-bugfix'], [7, envPid, 'sint'],
    [8, who.channel], [12, device],
    [13, proto([[1, ts, 'sint'], [2, -2, 'sint'], [4, 200, 'sint']])],
    [14, who.version_name],
  ]);
  const message = proto([
    [1, MAGIC], [2, 5, 'sint'], [3, random32(), 'sint'], [4, '8662'], [5, who.device_id],
    [6, '646637794'], [7, who.version_name], [8, 'v04.10.03-ml-android'], [9, 0x040a0300, 'sint'],
    [10, flags], [12, ts, 'sint'], [13, f13], [14, query.subarray(0, 6)],
    [15, proto([[1, 305, 'sint'], [2, 4, 'sint'], [3, 694367, 'sint'], [5, 1621072674, 'sint']])],
    [16, DEVICE_TOKEN],
    [17, ts, 'sint'], [20, 'none'], [21, field21, 'sint'], [23, env],
    [24, '{"cmr":16777216,"cmr2":16777216,"un_h":11,"vpn":0,"kd":0,"dyn":"","do":1,"tk":true}'],
  ]);
  const nonce = random32(), high = (nonce >>> 16) & 255;
  const hash = sm3(Buffer.concat([SIGN_KEY, le32(nonce), SIGN_KEY]));
  const seed = le32(~(((high << 11) | (nonce >>> 24)) ^ (high >>> 5) ^ high));
  const transformed = Buffer.concat([flags, xmxor(message, hash)]).reverse();
  for (let i = 0; i < transformed.length; i++) transformed[i] ^= seed[(~i) & 3];
  const check = 0x18000001 | ((query[0] & 63) << 14) | ((f13[0] & 63) << 8);
  const packed = Buffer.concat([Buffer.from([0xca]), le32(random32()), le32(check), transformed,
    Buffer.from([nonce >>> 16, nonce >>> 24])]);
  const encrypted = new CarrierV5(md5(SIGN_KEY.subarray(0, 16)), ts).encrypt(packed, md5(SIGN_KEY.subarray(16)));
  const prefix = Buffer.concat([le32(5), MAGIC]), time = le32(ts);
  for (let i = 0; i < prefix.length; i++) prefix[i] ^= time[i & 3];
  return Buffer.concat([prefix, Buffer.from([nonce, nonce >>> 8, 0, 1]), encrypted]).toString('base64');
}

function helios(ts) {
  const nonce = le32(random32());
  const ascii = Buffer.from(md5(Buffer.concat([nonce, Buffer.from('8662')])).toString('hex'));
  const words = Array.from({ length: 4 }, (_, i) => ascii.readBigUInt64LE(i * 8));
  const table = [words[0]];
  let b0 = words.shift(), b8 = words.shift();
  for (let i = 0; i < 34; i++) {
    let value = u64(ror64(b8, 8) + b0) ^ BigInt(i);
    words.push(value); value = u64(value ^ ror64(b0, 61));
    table.push(value); b0 = value; b8 = words.shift();
  }
  const text = Buffer.from(`${ts}-646637794-8662`);
  const padding = 16 - text.length % 16;
  const data = Buffer.concat([text, Buffer.alloc(padding, padding)]), output = Buffer.alloc(data.length);
  for (let at = 0; at < data.length; at += 16) {
    let a = data.readBigUInt64LE(at), b = data.readBigUInt64LE(at + 8);
    for (let i = 0; i < 34; i++) { b = u64(table[i] ^ (a + ror64(b, 8))); a = u64(b ^ ror64(a, 61)); }
    output.writeBigUInt64LE(a, at); output.writeBigUInt64LE(b, at + 8);
  }
  return Buffer.concat([nonce, output]).toString('base64');
}

function encode(value) {
  return encodeURIComponent(value).replace(/[!'()]/g, ch => `%${ch.charCodeAt(0).toString(16).toUpperCase()}`);
}

function signPlaybackV5Expanded({ base, values, body, now = Date.now(), field21 = 312 }) {
  const parsed = new URL(base);
  const who = { ...values };
  const hasBody = body !== null && body !== undefined;
  if (hasBody) gunzipSync(body);
  const ts = Math.floor(now / 1000), bodyHash = hasBody ? md5(body) : md5(Buffer.alloc(0));
  if (Object.hasOwn(who, 'ts')) who.ts = String(ts);
  for (let offset = 0; offset < 1024; offset++) {
    const ticket = String(now + offset);
    const query = Object.entries({ ...who, _rticket: ticket }).map(([key, value]) => `${encode(key)}=${encode(value)}`).join('&');
    const queryHash = sm3(Buffer.from(query));
    if (branch(queryHash, bodyHash, ts) !== 12) continue;
    const f13 = hashF13(queryHash, bodyHash, ts);
    return {
      url: `${parsed.href}?${query}`,
      headers: {
        'x-khronos': String(ts),
        'x-helios': helios(ts),
        'x-medusa': medusa(queryHash, f13, ts, who, field21, now),
        ...(hasBody ? { 'x-ss-stub': bodyHash.toString('hex').toUpperCase() } : {}),
      },
    };
  }
  throw new Error('Unable to select V5 playback signature branch within 1024 tickets');
}

module.exports = { signPlaybackV5Expanded };

  });

  // ---- module: app_source_codec.js ----
  global.__registerModule("app_source_codec.js", function (require, module, exports) {
// SPDX-License-Identifier: GPL-3.0-only
// Extracted pure codec/signing functions from jackotom/hongguo-drama v8.4.0
// commit 6816bf56f6cc692158a031724e961376a0b9cdc7 (src/native/app-source.js).
// Signing and Spade algorithms adapted from woshishiq1/drpys
// commit 22261adfa31435e3b3ef5a730b8a2a75bcaf1715, spider/js/红果果[短].js,
// via N3urda/hongguoTV eea73e6a45569a2cbbb9440f7cd5290c459b0b70.
// Crypto tables and SDK protocol constants below are not user credentials.
'use strict';

const crypto = require('node:crypto');
const sm3 = require('./sm3');

let PROCESS_NONCE = crypto.randomBytes(18).toString('base64url');
let PROCESS_STARTED = Date.now();

function setProcessContext(nonce, started) {
  PROCESS_NONCE = nonce;
  PROCESS_STARTED = started;
}

const VIDEO_API = 'https://api5-normal-sinfonlineb.fqnovel.com/novel/player/multi_video_model/v1/';
const VIDEO_TAB_API = 'https://api5-normal-sinfonlineb.fqnovel.com/reading/bookapi/video_tab/multi_video_model/v1/';
const VIDEO_UA = 'com.phoenix.read/71332 (Linux; U; Android 16; zh_CN; 25053RT47C; Build/BP2A.250605.031.A3; Cronet/TTNetVersion:04657795 2026-01-23 QuicVersion:c67e9834 2025-09-08)';
const DEVICE = {
  ac: 'wifi', channel: 'update_64', aid: '8662', app_name: 'novelread',
  version_code: '71332', version_name: '7.1.3.32', device_platform: 'android', os: 'android',
  ssmix: 'a', device_type: '25053RT47C', device_brand: 'Redmi', language: 'zh', os_api: '36',
  os_version: '16', manifest_version_code: '71332', resolution: '1280*2772', dpi: '520',
  update_version_code: '71332', host_abi: 'arm64-v8a', dragon_device_type: 'phone', pv_player: '71332',
  compliance_status: '0', need_personal_recommend: '1', player_so_load: '1', is_android_pad_screen: '0',
};

const localId = () => String(1000000000000000n + BigInt('0x' + crypto.randomBytes(6).toString('hex')));
function str(value, fallback = '') { return String(value == null ? fallback : value).trim(); }
function pythonUrlEncode(values) {
  return Object.entries(values).map(([key, value]) => {
    const encode = (item) => encodeURIComponent(String(item == null ? '' : item))
      .replace(/[!'()]/g, (ch) => `%${ch.charCodeAt(0).toString(16).toUpperCase()}`);
    return `${encode(key)}=${encode(value)}`;
  }).join('&');
}
function md5(value) { return crypto.createHash('md5').update(value).digest('hex').toUpperCase(); }
function u32(value) { return Number(value) >>> 0; }
function rol32(value, count) { const n = count & 31; const x = u32(value); return u32((x << n) | (x >>> (32 - n))); }
function ror32(value, count) { const n = count & 31; const x = u32(value); return u32((x >>> n) | (x << (32 - n))); }
function ror64(value, count) { const n = BigInt(count) & 63n; const x = BigInt.asUintN(64, BigInt(value)); return BigInt.asUintN(64, (x >> n) | (x << (64n - n))); }
function le32(value) { const b = Buffer.alloc(4); b.writeUInt32LE(u32(value)); return b; }
function be32(value) { const b = Buffer.alloc(4); b.writeUInt32BE(u32(value)); return b; }
function zigzag(value) { const n = BigInt(value); return n < 0n ? ((-n) * 2n - 1n) : n * 2n; }
function varint(value) { let n = BigInt(value); const out = []; while (n > 127n) { out.push(Number((n & 127n) | 128n)); n >>= 7n; } out.push(Number(n)); return Buffer.from(out); }
function protoField(tag, value, type = 'string') {
  if (value === undefined || value === null || value === '') return Buffer.alloc(0);
  if (type === 'bytes' || type === 'string' || type === 'message') {
    const body = type === 'bytes' ? Buffer.from(value) : type === 'message' ? value : Buffer.from(String(value));
    return Buffer.concat([varint((BigInt(tag) << 3n) | 2n), varint(body.length), body]);
  }
  if (type === 'float') { const body = Buffer.alloc(4); body.writeFloatLE(Number(value)); return Buffer.concat([varint((BigInt(tag) << 3n) | 5n), body]); }
  return Buffer.concat([varint(BigInt(tag) << 3n), varint(type === 'sint' ? zigzag(value) : value)]);
}
function proto(fields) { return Buffer.concat(fields.map(([tag, value, type]) => protoField(tag, value, type))); }
function getIv(iv, data) { let value = u32(iv); for (let i = 0; i < data.length; i += 1) { if ((i & 1) === 0) value = u32((value >>> 4) ^ value ^ (value << 6) ^ data[i]); else value = u32(~((value >>> 7) ^ value ^ (data[i] | (value << 12)))); } return value; }
function sumMd5(data) { let check = 0x20220420; for (let i = 0; i < 12; i += 1) { const temp = (i & 1) === 0 ? (check >>> 3) ^ check : (check >>> 5) ^ check; check = (i & 1) === 0 ? data[i] ^ (check << 7) : data[i] | (check << 11); if ((i & 1) !== 0) check = ~check; check = u32(check ^ temp); } return u32((check | 4) ^ 0x1000000); }
const BRANCH2_SV = [0xa7aefe20,0x7149f1d6,0x47e4ca07,0xe9b58f67,0x93b924de,0xc614d0f5,0x38afe0ef,0xb2bbad73,0xe24444c3,0x9d3aec9b,0xdf7b37e4,0xd8b16d40,0xf8ac31b8,0x76b9a90b,0x31d833ee,0x953fce64,0x353595a4,0x4609c13b,0x36925008,0x8c6d0925,0x5df5c177,0x1cfbf52b,0x8a4fa7f0,0x114ca35e,0x8193f984,0x7a7a8733,0x316ab4d5,0x3c20cfc9,0xa6d84453,0x3a18500c,0x798ec47a,0x97a76b28,0x66c4ff96,0x51716443,0xdd2fc3b,0xb5696da7,0xbbeb3ac5,0x5c53d204,0xd32608ce,0x7279b9ec,0xf4188ecf,0xf7d793db,0x332cc491,0xab76ae15,0x9bebe727,0x18a01384,0x5be9f8a7,0x5f90a754,0x39b663c0,0x36673c83,0x7c92f514,0x9d7d94d7,0xe2e8d9aa,0x5f7e9ea9,0x7abd4551,0x569e05da,0x40a25632,0x3df5a9a5,0xbab37d80,0x454286dc,0x3f5d4e78,0x3d7b75d,0xb1fe4af7,0xa5ab26a3];
const BRANCH2_ORDERS = Buffer.from('0f0704000908030a060b050d0e010c020f05080c0009020103070e060b0a0d04060500070c000a04080f010b0d09020e060b02050403080101070a000d0c090e0d070e0f0b0208030c0509010004060a0d0902060f0b0a040807000c0503010e0c090f07060f030e020d0405010b0a000c050a090e0802040407030f01060b000b0f0408020a0700090d06010e03050c0b060a0508020c03070f0e090d0001040906080f050800040a0b030d01020c0e090d0c0604070a03030f00080105020e01000d0f090a0b0e0402080703060c0501080a0c0f0905060b000304020e070d04080f000c0f0e0d0a01060207090503040205080d0b0a0606000e0f070c09030a08040f000b01060d0c0709030e05020a070b050f00020e0108030d0c0609040d070f08050f06040b0a0e0c090002030d0c020704010b0e0e08060f09050003','hex');
function md5V3Step(kind, a, b, c, d, m, shift, constant) { let f; if (kind === 0) f = (b & c) | ((~b) & d); else if (kind === 1) f = (b & d) | (c & (~d)); else if (kind === 2) f = b ^ c ^ d; else f = c ^ (b | (~d)); return u32(b + rol32(u32(a + f + m + constant), shift)); }
function md5SumV3(message, countV2, orders, countV1) {
  const sv = BRANCH2_SV.map((value) => ror32(value, countV1)); const start = [ror32(0x79e0f2fb, countV2), ror32(0xc8b52570, countV2), ror32(0xebc2f8cd, countV2), ror32(0x7c104d93, countV2)]; const endCount = (countV2 + 6) & 255; const end = [ror32(0x19be4866, endCount), ror32(0xe85986b4, endCount), ror32(0xe19b326e, endCount), ror32(0x71d1d7d4, endCount)]; const m = []; for (let i = 0; i < 16; i += 1) m.push(message.readUInt32LE(i * 4)); let [a,b,c,d] = start;
  const run = (kind, order, shifts, offset) => { for (let i = 0; i < 16; i += 1) { const phase = i & 3; const next = phase === 0 ? md5V3Step(kind,a,b,c,d,m[orders[offset + i]],shifts[i],sv[offset + i]) : phase === 1 ? md5V3Step(kind,d,a,b,c,m[orders[offset + i]],shifts[i],sv[offset + i]) : phase === 2 ? md5V3Step(kind,c,d,a,b,m[orders[offset + i]],shifts[i],sv[offset + i]) : md5V3Step(kind,b,c,d,a,m[orders[offset + i]],shifts[i],sv[offset + i]); if (phase === 0) a = next; else if (phase === 1) d = next; else if (phase === 2) c = next; else b = next; } };
  run(0, orders, [7,12,17,22,7,12,17,22,7,12,17,22,7,12,17,22], 0);
  run(1, orders, [5,9,14,20,5,9,14,20,5,9,14,20,5,9,14,20], 16);
  run(2, orders, [4,11,16,23,4,11,16,23,4,11,16,23,4,11,16,23], 32);
  run(3, orders, [6,10,15,21,6,10,15,21,6,10,15,21,6,10,15,21], 48);
  const ret = Buffer.alloc(16); ret.writeUInt32LE(u32((start[0] + a) ^ end[0]), 0); ret.writeUInt32LE(u32((start[1] + b) ^ end[1]), 4); ret.writeUInt32LE(u32((start[2] + c) ^ end[2]), 8); ret.writeUInt32LE(u32((start[3] + d) ^ end[3]), 12); return Buffer.concat([ret, le32(sumMd5(ret))]);
}
function branch2F13(iv, querySm3, bodyMd5, tsBytes, khronos) { const v = (iv & 13) * 86; const ivV0 = ((v >>> 15) & 255) + ((v >>> 8) & 255); const n1 = [0x8980f29b,0xeb549c7f,0xb08726db,0xd40cb5e6,0xe8f559e4][ivV0]; const countV1 = (n1 + khronos + 1) & 255; const countV2 = u32(n1 + khronos); const shift = (countV2 + 5) & 7; const seed = [0x84,0x96,0x77,0x9d,0xd4,0x15,0x0b,0xf8]; const pad = Buffer.from(seed.map((value) => ((value | (value << 8)) >> shift) & 255)); const input = Buffer.concat([querySm3,bodyMd5,tsBytes,pad,Buffer.from('a0010000','hex')]); return md5SumV3(input,countV2,BRANCH2_ORDERS.subarray(ivV0 << 6,(ivV0 + 1) << 6),countV1); }
function bxor(a, b) { const out = Buffer.alloc(Math.min(a.length, b.length)); for (let i = 0; i < out.length; i += 1) out[i] = a[i] ^ b[i]; return out; }
function hashF13(querySm3, bodyMd5, tsBytes, khronos) {
  const iv = getIv(getIv(getIv(0x20230928, querySm3), bodyMd5), tsBytes); const low = iv & 15; const ivV0 = (low * 171) >> 9; const branch = low - ivV0 * 3;
  if (branch === 2) return branch2F13(iv, querySm3, bodyMd5, tsBytes, khronos);
  if (branch !== 0) return Buffer.concat([querySm3.subarray(0, 16), bodyMd5, le32(sumMd5(Buffer.concat([querySm3, bodyMd5]))) ]);
  const ivV1List = [0xc4a78580, 0xb3c0fd39, 0xc58c5686, 0xc9aa3ba7, 0xf5a7adf2, 0x963c2ed1]; const ivV1 = ivV1List[ivV0]; const countV1 = (ivV1 + khronos + 1) & 255; const countV2 = u32(ivV1 + khronos);
  const tt02 = [0xebb64faf,0x7aadcc2,0xcf3187bf,0xe01138ff,0x6d0bfcff,0x5a30a3be,0xb41ad638,0x34180eb8,0xf233eb6f,0xb1a584cc,0xccc30dc7,0x47d1db51,0xd55653de,0x70a84fa1,0x57473c12,0xf76f0288,0x2c077f0a,0xda0dcad0,0xfbb86f6c,0xfdc4cf00,0x688a020d,0xe676c6a6,0x8cd6338b,0x1a3c8d0e,0xcce8b06b,0x6ad0ed0b,0xa0522717,0xdc71ac83,0x2285db71,0xd5b4dda6,0x736f8650,0x6560306c,0x617ce2a6,0xe423417e,0xa40e143,0x544e4032,0x88dffb2a,0x716c1ae0,0x4c467a88,0x5b23bb3,0xe1d0b866,0xbaa3dcb8,0xae3374d3,0xc3381a50,0x1702f75b,0xfe6da368,0xf0b4cf48,0x4e0ffbb8,0x72aad10d,0x26c53a3d,0xf2bce0f6,0xb4557581,0x4a257fdd,0x8c3182a2,0xab0b3b86,0x3d5dfb14,0x4f103634,0xd37b52d7,0x444eff16,0xeb0a33d1,0x6ca86f6e,0x284ba7,0x8387cfa,0x5fb37586];
  const tt = tt02.map((value) => ror32(value, countV1)); const n0 = (countV2 + 2) & 7; const seed = [0xfa,0x45,0x61,0xd7]; const pad = Buffer.from(seed.map((value) => ((value | (value << 8)) >> n0) & 255));
  const data = Buffer.concat([querySm3, bodyMd5, tsBytes, pad, Buffer.from('00000000000001a0','hex')]); const di = []; for (let i = 0; i < data.length; i += 4) di.push(data.readUInt32BE(i)); let di0 = di[0]; for (let i = 0; i < 112; i += 1) { const di1 = di[i + 1]; const di14 = di[i + 14]; const r1 = rol32(di1, 14) ^ rol32(di1, 25) ^ (di1 >>> 3); const r2 = rol32(di14, 13) ^ rol32(di14, 15) ^ (di14 >>> 10); di.push(u32(di0 + di[i + 9] + r1 + r2)); di0 = di1; }
  const init = [0x7aba4fc8,0x67166507,0x6403fa00,0x340f512f,984304912,3005047866,2874125293,2152413264].map((v) => ror32(v, countV2 & 31)); const chosen = [[101,5,7,6,3,2,1,0,5,4,3],[96,0,6,7,5,3,2,1,5,4,4],[96,7,6,2,1,4,0,5,4,3,5],[99,3,6,2,4,5,1,0,0,7,6],[96,0,5,6,7,3,1,2,5,4,4],[100,2,0,3,5,4,6,7,2,1,5]][ivV0]; let d = init.slice(); for (let i = 0; i < chosen[0]; i += 1) { const base = ivV1 + i; const n0v = di[base & 127]; const n1 = ((d[chosen[3]] ^ d[chosen[4]]) & d[chosen[1]]) ^ d[chosen[3]]; const n2 = rol32(d[chosen[1]],26)^rol32(d[chosen[1]],21)^rol32(d[chosen[1]],7); const n4 = u32(n0v+n1+n2+tt[base&63]+d[chosen[5]]); const n5=rol32(d[chosen[2]],30)^rol32(d[chosen[2]],19)^rol32(d[chosen[2]],10); const n6=(d[chosen[2]]&d[chosen[6]])|((d[chosen[2]]|d[chosen[6]])&d[chosen[7]]); const n7=u32(n5+n6); const old=d[chosen[9]]; d.unshift(d.pop()); d[chosen[10]]=u32(n7+n4); d[chosen[8]]=u32(old+n4); }
  const ret = Buffer.alloc(32); for (let i = 0; i < 8; i += 1) ret.writeUInt32BE(u32(d[i]+init[i]), i*4); const folded = bxor(ret.subarray(0,16), ret.subarray(16)); folded.copy(ret,0); return Buffer.concat([ret.subarray(0,16), le32(sumMd5(ret.subarray(0,16)))]);
}
function reverseBits(value) { let result = 0; for (let i = 0; i < 8; i += 1) result = (result << 1) | ((value >> i) & 1); return result; }
function rc4Gorgon(data, key) {
  const s = Array.from({ length: 256 }, (_v, i) => i); let j = 0;
  for (let i = 0; i < 256; i += 1) { j = (j + s[i] + key[i % key.length]) & 255; s[i] = s[j]; }
  let i = 0; j = 0;
  return Buffer.from(data.map((value) => { i += 1; const x = s[i]; j += x; const y = s[j & 255]; s[i] = y; return value ^ s[(y + y) & 255]; }));
}
function xGorgon(query, body, timestamp, random) {
  const sdk = Buffer.alloc(4); sdk.writeUInt32LE(67503104);
  const input = Buffer.concat([crypto.createHash('md5').update(query).digest().subarray(0, 4), body ? crypto.createHash('md5').update(body).digest().subarray(0, 4) : Buffer.alloc(4), Buffer.alloc(4), sdk, be32(timestamp)]);
  const key = [0x4a, 0x40, 0x16, (random >> 8) & 255, 0x47, 0x6c, 0x01, random & 255]; const out = rc4Gorgon([...input], key);
  for (let i = 0; i < out.length; i += 1) { let value = out[i]; value = ((value >> 4) | (value << 4)) & 255; const next = i + 1 < out.length ? out[i + 1] : out[0]; out[i] = (~(reverseBits((next ^ value) & 255) ^ 20)) & 255; }
  return Buffer.concat([Buffer.from('8404', 'hex'), Buffer.from([random & 255, (random >> 8) & 255, 0x40, 0x01]), out]).toString('hex');
}
function deviceProto(deviceId) { return proto([[1,1,'sint'],[2,2,'sint'],[3,'8662'],[4,deviceId],[5,PROCESS_NONCE],[6,'!noperm!'],[7,-888888,'sint'],[8,-888888,'sint'],[9,3,'sint'],[10,-888888,'sint'],[11,'!notset!'],[12,'Asia/Shanghai,8'],[13,'zh_CN'],[14,4,'sint'],[16,0,'float'],[17,0,'float'],[18,0,'float'],[19,0,'float'],[20,0,'float'],[21,0,'float'],[22,'16'],[23,41,'sint'],[24,36,'sint'],[25,PROCESS_STARTED,'sint'],[26,PROCESS_STARTED,'sint'],[27,PROCESS_STARTED,'sint'],[28,PROCESS_STARTED,'sint'],[29,-1,'sint'],[30,'25053RT47C'],[31,'Redmi'],[32,'25053RT47C'],[33,'25053RT47C'],[34,'Xiaomi'],[35,'Redmi'],[36,'Redmi'],[38,31,'sint']]); }
const SBOX = Buffer.from('+n0Ia5xZs0sEXznQOEqRmQBnpiCf9U2Ccybu3xhmgzOAAxn72f6uqqmwUsYL83klTni0NqxdGieeiNu9PGPsSRXBMB/cuFbUbM3KCUPINaPvHvSW0vwOcnuUhNHqRVpiAj/TEoE0K91+5ijypUYTATsh9mE3KSoN7Yyvv51cuyR2D3XkU4nhmI2xmmVwT1RMWKtub4sjxAcRDLrPoKSO2AU9FLLadMPX577Wf95IFj6FkKFVt3dCIsmGUC4X+WQxLJvxbRxEaOPpqJOXyzJX6+Vxaq3AzMfF/WAdoi1Hp+JRaV56zgpBtpWP97mH4DoGEIq1+FvV8LyS/3wvwugbQOwb2r26mJEMsiuDQTRn+wrYdrVGBVlhI3WQhyrjUBVMrLF5667llUcEaPCGPVGLD8qO5LlO8hKCvA7V9+8oJc9bXelqVQLhM76T5/WtnT45JKji+hdX0HoNCDDWuKON/QeaxB5uImSX0h2wv0VmP2zd2yeApxHcpsVS+MC2yFwAc2B7oBkTqsk1SEvTpM2fmfMQREBUfin0Bh+iq6EvPPavhWI2IX9e3yAas7Tm/3KEj2UmlFp36kN4x0rMLBRrxuh0U/zUHM4xcAMYjJY4MonxOl/X+alpt2M3WMI7w3HLnpIBigtNiJu7T21v4P6lSd5WFgntnMEt7oF92XzRLkJbTcGmXepE/UVOG6E/0YnhfS+q26utWcuxzpooyeD2cDlK1/8w9d28VzsRjbLuALbmGlp8+d7EzS6Au7lMpZ+ECMZvQmzwJ+eLOpxR+2chdUExp8ogQyq3v9l68rX4jCwjg0+PYKAEEzcU4wHFY2ZcdIHfWL1okD3SszT0GZMyKdZJrg1L2AeerB4tC0C4crp2EHGo5FYdSP7lwkeR2ocmnR+Ia8CYviUJlzOjhRZef9xuVOn3qcjow3fQgivsAmKKkg4+sA8F8/GWeDiGNhg8JM8KtFPMYWWkx5TVFX5t73kiNRJqjlIGVXtGZFCV4gzt0xcDopuZ6xz8r9Rzafpf9ywev8jh8592gHFIqpStZPuJxmDDMrNN0uBE3V+oscdoIzTJbRJ/t+sVvqnReJOgDJKk10fjisJwqyZBmnmn2BSFj8BvVtCMEbkuPOKdzw7eA11GPs04Qw8zWtkaZWwiO/wwpojqN6K0jY5RnNZA7vn4hPSul+nKCkVnVwQvg1zVxcSCtqORmB9KrJaBbssbCQivGJVJfVTt+hYxOtq4ZvWl8f4QAQZ0zGPffCgl9s6yT4vlvIdpu4YhBwA25wtQWZsc6GJYGWHyvSdeuh3mmUI9DSq13Fsp8C1MU3tqc04/df9LoTUXVXI5INOw/e8C7Hd+5CvbkMEFnnrUUmskEw==','base64');
function xorBytes(a, b) { const out = Buffer.from(a); for (let i = 0; i < out.length; i += 1) out[i] ^= b[i % b.length]; return out; }
function matrix(bytes) { return Array.from({ length: 4 }, (_v, i) => Array.from(bytes.subarray(i * 4, i * 4 + 4))); }
function flat(rows) { return Buffer.from(rows.flat()); }
function aesMix(rows) { for (let i = 0; i < 4; i += 1) { const t=rows[0][i]^rows[1][i]^rows[2][i]^rows[3][i]; const u=rows[0][i]; const xt=(x)=>((x<<1)^((x&128)?0x1b:0))&255; rows[0][i]^=t^xt(rows[0][i]^rows[1][i]); rows[1][i]^=t^xt(rows[1][i]^rows[2][i]); rows[2][i]^=t^xt(rows[2][i]^rows[3][i]); rows[3][i]^=t^xt(rows[3][i]^u); } }
class AesV3 {
  constructor(key, khronos) { this.wordSize=khronos&3; this.box=SBOX.subarray(this.wordSize*256,(this.wordSize+1)*256); this.con=[[1,0,2,3],[1,3,0,2],[0,1,3,2],[1,0,2,3]][this.wordSize]; this.con2=[[1,0,2,3],[2,0,3,1],[0,1,3,2],[1,0,2,3]][this.wordSize]; this.order=[[0,9,14,11,4,13,2,7,8,1,6,15,12,5,10,3],[0,9,14,15,4,13,2,7,8,1,6,3,12,5,10,11],[0,9,14,7,4,13,2,11,8,1,6,3,12,5,10,15],[0,9,14,11,4,13,2,7,8,1,6,15,12,5,10,3]][this.wordSize]; const init=[0xca025ddc,0x823dc546,0xc9420583,0xc298225f][this.wordSize]; const initial=Buffer.alloc(16); for(let i=0;i<4;i+=1)initial.writeUInt32LE(init,i*4); const mk=xorBytes(initial,key); const expanded=Buffer.concat([mk,Buffer.alloc(32)]); let rounds=8; for(let i=4;i<12;i+=1){let at=4*(i-1);let a=expanded[at],b=expanded[at+1],c=expanded[at+2],d=expanded[at+3];if((i&3)===0){const t=(u32(init>>((rounds&24)))^this.box[b])&255;b=this.box[c];c=this.box[d];d=this.box[a];a=t;}rounds+=2;expanded[at+4]=a^expanded[at-12];expanded[at+5]=b^expanded[at-11];expanded[at+6]=c^expanded[at-10];expanded[at+7]=d^expanded[at-9];} this.keys=Array.from({length:12},(_v,i)=>Array.from(expanded.subarray(i*4,i*4+4))); }
  add(rows,key) { for(let i=0;i<4;i+=1) for(let j=0;j<4;j+=1) rows[i][j]^=key[i][j]; }
  addCon(rows, keys) { for(let i=0;i<4;i+=1) for(let j=0;j<4;j+=1) rows[i][j]^=keys[i][this.con2[j]]; }
  sub(rows) { for(let i=0;i<4;i+=1) for(let j=0;j<4;j+=1) rows[i][j]=this.box[rows[i][j]]; const old=rows.map((x)=>x.slice()); for(let i=0;i<4;i+=1) rows[i]=old[this.con2[i]]; }
  shift(rows) { const b=flat(rows); for(let i=0;i<16;i+=1) rows[Math.floor(i/4)][i%4]=b[this.order[i]]; }
  shiftCon(rows) { const old=rows.map((x)=>x.slice()); for(let i=0;i<4;i+=1) rows[i]=this.con2.map((x)=>old[i][x]); }
  block(value) { const rows=matrix(value); this.addCon(rows,this.keys.slice(0,4)); for(let i=1;i<3;i+=1){this.sub(rows);this.shift(rows);if(i===1){this.shiftCon(rows);aesMix(rows);}this.addCon(rows,this.keys.slice(i*4));}this.add(rows,this.keys.slice(4));return flat(rows); }
  encrypt(data, iv) { const source=Buffer.from(data); const plaintext=Buffer.alloc(32); for(let i=0;i<31;i+=1){const at=i*8;const n0=(source[at]>>4)&2;const n1=n0|(source[at+1]&64);const n2=n1|((source[at+2]>>2)&1);const n3=n2|((source[at+3]<<3)&128);const n4=n3|((source[at+4]>>1)&4);const n5=n4|((source[at+5]<<3)&16);const n6=n5|((source[at+6]<<5)&32);plaintext[i]=n6|((source[at+7]>>4)&8);} plaintext[31]=1; const blocks=[]; let previous=Buffer.from(iv); for(let i=0;i<plaintext.length;i+=16){const value=this.block(xorBytes(plaintext.subarray(i,i+16),previous));blocks.push(value);previous=value;} const key=Buffer.concat(blocks); const out=Buffer.from(source); for(let i=0;i<31;i+=1){const at=i*8; const k=key[i]; out[at]&=0xdf;out[at]|=(k<<4)&32;out[at+1]&=0xbf;out[at+1]|=k&64;out[at+2]&=0xfb;out[at+2]|=(k<<2)&4;out[at+3]&=0xef;out[at+3]|=(k>>3)&16;out[at+4]&=0xf7;out[at+4]|=(k+k)&8;out[at+5]&=0xfd;out[at+5]|=(k>>3)&2;out[at+6]&=0xfe;out[at+6]|=(k>>5)&1;out[at+7]&=0x7f;out[at+7]|=(k<<4)&128;} return Buffer.concat([key.subarray(-1),out]); }
}
function xmxor(data, key) { const encoded=Buffer.alloc(data.length); for(let i=0;i<data.length;i+=1){const at=(i*4)&28;const d0=key[at],d1=key[at+1];let d2=((((data[i]<<4)|(data[i]>>>4))&255)+d0);d2=(~d2)^d1;d2=((((d2&255)<<3)|((d2&255)>>>5))&255);d2=(d2+d1)&255;d2=(d2^d0)&255;encoded[data.length-i-1]=(~d2)&255;} let last=encoded[encoded.length-1]^encoded[encoded.length-2];const first=encoded[0];encoded[0]=(~last+first)&255;encoded[1]=((encoded[0]^encoded[encoded.length-1]^254)+encoded[1])&255;encoded[2]=(encoded[2]+((last-first)^(((encoded[1]<<3)|(encoded[1]>>>5))&255)^2))&255;for(let i=0;i<encoded.length-4;i+=1){const temp=(((encoded[i+2]<<3)|(encoded[i+2]>>>5))&255)^encoded[i+1]^(i+3);encoded[i+3]=(~temp+encoded[i+3])&255;}encoded[encoded.length-1]^=encoded[encoded.length-2];let sum=0;for(let i=0;i<encoded.length-1;i+=1)sum+=encoded[i+1];encoded[0]=((encoded[0]^encoded[1])+sum)&255;return encoded; }
function keyHash(signKey, random) { const input=Buffer.concat([signKey,le32(random),signKey]); const hash=sm3(input); const d1=(random>>16)&255; let d2=((d1<<11)|(random>>>24))^(d1>>5)^d1; d2=(~d2)>>>0; return [hash,le32(d2)]; }
function buildMedusa(url, body, khronos, device) {
  const bodyMd5=body?crypto.createHash('md5').update(body).digest():Buffer.alloc(16); const querySm3=sm3(url.split('?')[1]); const ts=le32(khronos); const queryBodyTs=hashF13(querySm3,bodyMd5,ts,khronos); const nested=proto([[1,111,'sint'],[2,10,'sint'],[3,694367,'sint'],[5,586952199,'sint']]); const messageRand=Math.floor(Math.random()*0x100000000); const envLaunch=Math.floor(Math.random()*21)+100; const envPid=Math.floor(Math.random()*2000)+10001; const env=proto([[1,envLaunch,'sint'],[2,146331399,'sint'],[3,146331396,'sint'],[5,7,'sint'],[6,'v04.06.04.03-bugfix'],[7,envPid,'sint'],[12,deviceProto(device.device_id),'message'],[13,proto([[1,Math.floor(Date.now()/1000),'sint'],[2,-2,'sint'],[4,200,'sint']]),'message'],[14,device.version_name]]); const queryHash=sm3(Buffer.concat([Buffer.from(url.split('?')[1]),bodyMd5,Buffer.from('none')])); const message=proto([[1,Buffer.from('f7e85ffad7d7dc3bd62ac87057cf6118','hex'),'bytes'],[2,3,'sint'],[3,messageRand,'sint'],[4,'8662'],[5,device.device_id],[6,'1588093228'],[7,device.version_name],[8,'v04.06.04-ml-android'],[9,67503104,'sint'],[10,Buffer.from('4001000000000000','hex'),'bytes'],[12,khronos,'sint'],[13,queryBodyTs,'bytes'],[14,querySm3.subarray(0,6),'bytes'],[15,nested,'message'],[16,PROCESS_NONCE],[17,khronos,'sint'],[19,queryHash,'bytes'],[20,'none'],[21,312,'sint'],[23,env,'message'],[24,'{\"cmr\":16777216,\"cmr2\":16777216,\"un_h\":1879194040,\"vpn\":0,\"kd\":0,\"fkd\":3672518972,\"pd\":-1872573247,\"dyn\":\"\",\"do\":0,\"tk\":true}']]); const random=Math.floor(Math.random()*0x100000000); const [hash,seed]=keyHash(Buffer.from('8ebdfa3806ecc5cee79423e6029ed82540bc2218bb7eae f71cb691f7aa8aa2f5'.replace(/ /g,''),'hex'),random); let transformed=xmxor(message,hash); transformed=Buffer.concat([Buffer.from('4001000000000000','hex'),transformed]).reverse(); for(let i=0;i<transformed.length;i+=1)transformed[i]^=seed[(~i)&3]; const check=((querySm3[0]&63)<<14)|0x18000001|((queryBodyTs[0]&63)<<8); const xmRand=Math.floor(Math.random()*0x100000000); const packed=Buffer.concat([Buffer.from([0x35]),le32(xmRand),le32(check),transformed,Buffer.from([random>>16,random>>24])]); const encrypted=new AesV3(Buffer.from('f1593376766ea98d34f31b057a9d5be4','hex'),khronos).encrypt(packed,Buffer.from('1fe109a4125283f418de9e051a969e12','hex')); const version=Buffer.from('03000000f7e85ffad7d7dc3bd62ac87057cf6118','hex'); const prefix=Buffer.alloc(20); for(let i=0;i<20;i+=4) prefix.writeUInt32LE(u32(version.readUInt32LE(i)^khronos),i); return Buffer.concat([prefix,Buffer.from([random&255,(random>>8)&255,0,1]),encrypted]).toString('base64');
}
function helios(khronos) {
  const random = Math.floor(Math.random() * 0x100000000); const data = Buffer.concat([le32(random), Buffer.from('8662')]); const digest = crypto.createHash('md5').update(data).digest(); const ascii = Buffer.from(digest.toString('hex'), 'ascii'); const words = [];
  for (let i = 0; i < 4; i += 1) words.push(ascii.readBigUInt64LE(i * 8)); const table = [words[0]]; let b0 = words[0]; let b8 = words[1]; words.splice(0, 2);
  for (let i = 0; i < 34; i += 1) { let x8 = BigInt.asUintN(64, ror64(b8, 8) + b0); x8 = BigInt.asUintN(64, x8 ^ BigInt(i)); words.push(x8); x8 = BigInt.asUintN(64, x8 ^ ror64(b0, 61)); table.push(x8); b0 = x8; b8 = words.shift(); }
  const text = Buffer.from(`${khronos}-1588093228-8662`); const pad = Buffer.alloc(Math.ceil((text.length + 1) / 16) * 16, 16 - (text.length % 16)); text.copy(pad); const output = [];
  for (let at = 0; at < pad.length; at += 16) { let a = pad.readBigUInt64LE(at); let b = pad.readBigUInt64LE(at + 8); for (let i = 0; i < 34; i += 1) { b = BigInt.asUintN(64, table[i] ^ (a + ror64(b, 8))); a = BigInt.asUintN(64, b ^ ror64(a, 61)); } const block = Buffer.alloc(16); block.writeBigUInt64LE(a); block.writeBigUInt64LE(b, 8); output.push(block); }
  return Buffer.concat([le32(random), ...output]).toString('base64');
}
function branchOf(url, body, khronos) { const bodyMd5 = body ? crypto.createHash('md5').update(body).digest() : Buffer.alloc(16); const q = sm3(url.split('?')[1]); const iv = getIv(getIv(getIv(0x20230928, q), bodyMd5), le32(khronos)); const low = iv & 15; return low - (((low * 171) >> 9) * 3); }

function signedVideoRequest(payload) {
  const device = { ...DEVICE, iid: localId(), device_id: localId() };
  const khronos = Math.floor(Date.now() / 1000);
  const ticketBase = Date.now();
  const body = Buffer.from(payload, 'utf8');
  let query = '', url = '', requestTicket = ticketBase;
  for (let offset = 0; offset < 32; offset += 1) {
    requestTicket = ticketBase + offset;
    query = pythonUrlEncode({ ...device, ts: String(khronos), _rticket: String(requestTicket) });
    url = `${VIDEO_API}?${query}`;
    if (branchOf(url, body, khronos) !== 1) break;
  }
  const random = Math.floor(Math.random() * 65536);
  const headers = {
    'User-Agent': VIDEO_UA,
    'Accept': 'application/json; charset=utf-8,application/x-protobuf',
    'Content-Type': 'application/json; charset=UTF-8',
    'x-xs-from-web': '0',
    'x-ss-req-ticket': String(requestTicket),
    'x-tt-request-tag': 't=0;n=0',
    'sdk-version': '2',
    'passport-sdk-version': '50561',
    'x-vc-bdturing-sdk-version': '3.7.2.cn',
    'x-ss-stub': md5(body),
    'x-gorgon': xGorgon(query, body, khronos, random),
    'x-khronos': String(khronos),
    'x-ladon': be32(khronos).toString('base64'),
    'x-argus': le32(khronos).toString('base64'),
    'x-helios': helios(khronos),
    'x-medusa': buildMedusa(url, body, khronos, device),
    'x-tt-dt': '',
  };
  return { url, headers, body };
}

function signedVideoTabLegacyRequest(identity, videoId) {
  const device = {
    ...DEVICE, version_code: '73932', version_name: '7.3.9.32',
    manifest_version_code: '73932', update_version_code: '73932', pv_player: '73932',
    device_id: identity.device_id, iid: identity.iid, cdid: identity.cdid,
  };
  const khronos = Math.floor(Date.now() / 1000);
  const ticketBase = Date.now();
  let query = '', url = '', requestTicket = ticketBase;
  for (let offset = 0; offset < 128; offset += 1) {
    requestTicket = ticketBase + offset;
    query = pythonUrlEncode({
      ...device, video_id: String(videoId), video_id_type: '0', device_level: '1',
      need_all_video_definition: '1', need_mp4_align: '0', use_os_player: '0',
      video_platform: '1024', source: '0', from_video_id: '',
      ts: String(khronos), _rticket: String(requestTicket),
    });
    url = `${VIDEO_TAB_API}?${query}`;
    if (branchOf(url, null, khronos) === 0) break;
  }
  const random = Math.floor(Math.random() * 65536);
  const headers = {
    'User-Agent': VIDEO_UA.replace('71332', '73932'),
    'Accept': 'application/json; charset=utf-8,application/x-protobuf',
    'x-ss-req-ticket': String(requestTicket),
    'sdk-version': '2',
    'x-xs-from-web': '0',
    'passport-sdk-version': '50561',
    'x-ss-dp': '8662',
    'x-khronos': String(khronos),
    'x-gorgon': xGorgon(query, null, khronos, random),
    'x-ladon': be32(khronos).toString('base64'),
    'x-argus': le32(khronos).toString('base64'),
    'x-helios': helios(khronos),
    'x-medusa': buildMedusa(url, null, khronos, device),
    'x-tt-dt': '',
    'x-tt-store-region': 'cn',
    'x-tt-store-region-src': 'did',
    'x-tt-request-tag': 't=0;n=0',
  };
  return { url, headers, method: 'GET', body: null };
}

function deriveContentKey(value) {
  const raw = Buffer.from(str(value).replace(/-/g, '+').replace(/_/g, '/'), 'base64');
  if (raw.length < 3) throw new Error('spade_a too short');
  let v8 = raw.length - (raw[0] ^ raw[1] ^ raw[2]) + 47;
  v8 = Math.min(v8, raw.length - 1);
  if (v8 < 33) throw new Error('spade_a key length invalid');
  const work = Buffer.from(raw.subarray(1, 1 + v8)); let a = 85; let b = 246;
  for (let i = 0; i < v8; i += 1) {
    const old = work[i]; const previous = i & 1 ? a : b;
    if (i & 1) a = old; else b = old;
    const pop = i.toString(2).split('1').length - 1;
    work[i] = (-21 - pop + (previous ^ old)) & 255;
  }
  const hex = work.subarray(1, 33).toString('ascii');
  if (!/^[0-9a-f]{32}$/i.test(hex)) throw new Error('App 视频密钥格式无效');
  return Buffer.from(hex, 'hex');
}

function decryptSpadeUrl(value, seed) {
  const encoded = str(value); if (!encoded) return '';
  const raw = Buffer.from(encoded, 'base64');
  if (raw.length < 5) throw new Error('spade URL ciphertext too short');
  if (raw[0] !== 0xa8 || raw[2] !== 0x01 || raw[3] !== 0x00) throw new Error('spade URL header format error');
  const cipherLength = Math.floor((raw.length - 4) / 16) * 16;
  if (!cipherLength) throw new Error('spade URL ciphertext has no complete block');
  const constants = Buffer.from('4dd4c2e6b83162090e52b3c7a6733ba41cb2462b829ab58a196b39db57177524f49baf7f08e8d68d26a72e37c1a95a2f1f05a51892aef2949732b62a38aadd58', 'hex');
  const h1 = crypto.createHash('sha512').update(seed).digest(); const h2 = crypto.createHash('sha512').update(Buffer.concat([h1, constants])).digest();
  const decipher = crypto.createDecipheriv('aes-128-cbc', h2.subarray(0, 16), h2.subarray(16, 32));
  decipher.setAutoPadding(false);
  let plaintext = Buffer.concat([decipher.update(raw.subarray(4, 4 + cipherLength)), decipher.final()]);
  if (plaintext.length) {
    const padding = plaintext[plaintext.length - 1];
    if (padding >= 1 && padding <= 16 && padding <= plaintext.length) plaintext = plaintext.subarray(0, plaintext.length - padding);
  }
  while (plaintext.length && plaintext[plaintext.length - 1] === 0) plaintext = plaintext.subarray(0, plaintext.length - 1);
  return plaintext.toString('utf8');
}

module.exports = {
  setProcessContext,
  pythonUrlEncode,
  xGorgon,
  branchOf,
  helios,
  hashF13,
  AesV3,
  xmxor,
  buildMedusa,
  deriveContentKey,
  decryptSpadeUrl,
  signedVideoRequest,
  signedVideoTabLegacyRequest,
};

  });

  // ---- module: json_int64.js ----
  global.__registerModule("json_int64.js", function (require, module, exports) {
// SPDX-License-Identifier: GPL-3.0-only
// Adapted from jackotom/hongguo-drama v8.5 (commit 94423cb3fb31b71c92fc30fa723cf98c01a506f9):
// src/native/app-source.js preserveLargeJsonIntegers, extended with a string-aware
// JSON lexical scanner so 64-bit integer IDs (19-digit series_id / vid / item_id /
// video_id / book_id / device_id / install_id) never lose precision in IEEE-754 Number,
// while string literals containing JSON-like text remain untouched.
'use strict';

const MAX_SAFE_ABS_BIGINT = 9007199254740991n;

function isUnsafeIntegerLiteral(token) {
  const digits = token[0] === '-' ? token.slice(1) : token;
  if (digits.length < 16) return false;
  if (digits.length > 16) return true;
  try {
    return BigInt(digits) > MAX_SAFE_ABS_BIGINT;
  } catch (_) {
    return true;
  }
}

function unescapeJsonKey(rawQuoted) {
  try {
    return JSON.parse(rawQuoted);
  } catch (_) {
    return rawQuoted.slice(1, -1);
  }
}

/**
 * 在 JSON.parse 之前将超出 JS Number 安全整数范围（> 2^53 - 1）的整数字面量包裹为字符串。
 *
 * - 不传 `fields`（或传空）时，默认保护 JSON 中所有超出安全整数范围的整数字面量（含对象字段与数组元素）；
 * - 传入非空 `fields` 数组时，仅保护键名命中 `fields` 的对象属性值；
 * - 完整跳过 JSON 字符串字面量内部字符，绝不误改简介/标题中的数字文本。
 */
function preserveLargeJsonIntegers(raw, fields) {
  if (typeof raw !== 'string' || raw.length === 0) return '';
  const fieldSet = Array.isArray(fields) && fields.length > 0
    ? new Set(fields.map(f => String(f)))
    : null;

  const len = raw.length;
  let out = '';
  let cursor = 0;
  let i = 0;
  let pendingKey = null;

  while (i < len) {
    const ch = raw.charCodeAt(i);

    // 1. JSON 字符串字面量：完整扫描到闭合引号
    if (ch === 0x22 /* " */) {
      const strStart = i;
      i++;
      while (i < len) {
        const c = raw.charCodeAt(i);
        if (c === 0x5c /* \ */) {
          i += 2;
          continue;
        }
        if (c === 0x22 /* " */) {
          i++;
          break;
        }
        i++;
      }
      const strEnd = i;
      let j = strEnd;
      while (j < len) {
        const ws = raw.charCodeAt(j);
        if (ws === 0x20 || ws === 0x09 || ws === 0x0a || ws === 0x0d) {
          j++;
        } else {
          break;
        }
      }
      if (j < len && raw.charCodeAt(j) === 0x3a /* : */) {
        if (fieldSet !== null) {
          pendingKey = unescapeJsonKey(raw.slice(strStart, strEnd));
        }
      } else {
        pendingKey = null;
      }
      continue;
    }

    // 2. 分隔符维护当前键值上下文
    if (ch === 0x2c /* , */ || ch === 0x7d /* } */ || ch === 0x5d /* ] */ || ch === 0x7b /* { */ || ch === 0x5b /* [ */) {
      pendingKey = null;
      i++;
      continue;
    }

    // 3. 数字字面量（仅匹配纯十进制整数，排除浮点数与科学计数法）
    if (ch === 0x2d /* - */ || (ch >= 0x30 && ch <= 0x39)) {
      const numStart = i;
      if (ch === 0x2d) i++;
      const digitStart = i;
      while (i < len) {
        const d = raw.charCodeAt(i);
        if (d >= 0x30 && d <= 0x39) {
          i++;
        } else {
          break;
        }
      }
      let isFloat = false;
      if (i < len) {
        const next = raw.charCodeAt(i);
        if (next === 0x2e /* . */ || next === 0x65 /* e */ || next === 0x45 /* E */) {
          isFloat = true;
          i++;
          while (i < len) {
            const fc = raw.charCodeAt(i);
            if (
              (fc >= 0x30 && fc <= 0x39) ||
              fc === 0x2b /* + */ ||
              fc === 0x2d /* - */ ||
              fc === 0x2e /* . */ ||
              fc === 0x65 /* e */ ||
              fc === 0x45 /* E */
            ) {
              i++;
            } else {
              break;
            }
          }
        }
      }

      const digitCount = i - digitStart;
      if (!isFloat && digitCount >= 16) {
        const token = raw.slice(numStart, i);
        const keyAllowed = fieldSet === null || (pendingKey !== null && fieldSet.has(pendingKey));
        if (keyAllowed && isUnsafeIntegerLiteral(token)) {
          out += raw.slice(cursor, numStart) + '"' + token + '"';
          cursor = i;
        }
      }
      pendingKey = null;
      continue;
    }

    i++;
  }

  if (cursor === 0) return raw;
  return out + raw.slice(cursor);
}

function parseJsonSafe(raw, fields) {
  if (typeof raw !== 'string' || !raw.trim()) return null;
  try {
    return JSON.parse(preserveLargeJsonIntegers(raw, fields));
  } catch (_) {
    return null;
  }
}

module.exports = {
  preserveLargeJsonIntegers,
  parseJsonSafe,
};

  });

  // ---- module: episode_list_resolver.js ----
  global.__registerModule("episode_list_resolver.js", function (require, module, exports) {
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

  });

  // ---- module: playback_resolver.js ----
  global.__registerModule("playback_resolver.js", function (require, module, exports) {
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

  });

  var __resolver = global.require("./playback_resolver");
  global.__shortplayBundle = {
    version: "2.0.0",
    contractVersion: 2,
    capabilities: ["resolve", "fetchEpisodeList"],
    resolver: __resolver,
    resolve: __resolver.resolve,
    fetchEpisodeList: __resolver.fetchEpisodeList,
  };
})(globalThis);

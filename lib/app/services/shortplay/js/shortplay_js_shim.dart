// 面向 QuickJS（third_party/jsf）的最小 Node.js 兼容层。
// 通过 Dart 宿主注册的同步函数桥接 crypto、zlib 与安全随机原语。

/// QuickJS 宿主桥接初始化脚本。
const String shortplayJsRuntimeShim = r'''
(function (global) {
  'use strict';

  // 修复 QuickJS 2026-06-04 中 BigInt.asUintN(64, x) 在 bit63=1 时返回负值的缺陷。
  if (typeof BigInt === 'function' && typeof BigInt.asUintN === 'function') {
    var __u64Max = (BigInt(1) << BigInt(64)) - BigInt(1);
    if (BigInt.asUintN(64, __u64Max) < BigInt(0)) {
      BigInt.asUintN = function (bits, value) {
        var n = BigInt(bits);
        var v = BigInt(value);
        if (n <= BigInt(0)) return BigInt(0);
        return v & ((BigInt(1) << n) - BigInt(1));
      };
    }
  }

  // ---- UTF-8 / Base64 / Hex helpers ----
  function hexToBytes(hex) {
    var clean = String(hex || '').replace(/\s+/g, '');
    var len = Math.floor(clean.length / 2);
    var out = new Uint8Array(len);
    for (var i = 0; i < len; i++) {
      out[i] = parseInt(clean.substr(i * 2, 2), 16) & 255;
    }
    return out;
  }

  function bytesToHex(bytes) {
    var out = '';
    for (var i = 0; i < bytes.length; i++) {
      var h = (bytes[i] & 255).toString(16);
      out += h.length === 1 ? '0' + h : h;
    }
    return out;
  }

  var B64_CHARS = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/';
  var B64_LOOKUP = new Int16Array(128).fill(-1);
  for (var bi = 0; bi < B64_CHARS.length; bi++) {
    B64_LOOKUP[B64_CHARS.charCodeAt(bi)] = bi;
  }

  function bytesToBase64(bytes, urlSafe) {
    var out = '';
    var i = 0;
    var len = bytes.length;
    while (i < len) {
      var b0 = bytes[i++];
      var has1 = i < len;
      var b1 = has1 ? bytes[i++] : 0;
      var has2 = i < len;
      var b2 = has2 ? bytes[i++] : 0;
      var triple = (b0 << 16) | (b1 << 8) | b2;
      out += B64_CHARS[(triple >> 18) & 63];
      out += B64_CHARS[(triple >> 12) & 63];
      out += has1 ? B64_CHARS[(triple >> 6) & 63] : (urlSafe ? '' : '=');
      out += has2 ? B64_CHARS[triple & 63] : (urlSafe ? '' : '=');
    }
    if (urlSafe) {
      return out.replace(/\+/g, '-').replace(/\//g, '_');
    }
    return out;
  }

  function base64ToBytes(str) {
    var clean = String(str || '').replace(/-/g, '+').replace(/_/g, '/').replace(/[^A-Za-z0-9+/]/g, '');
    var len = clean.length;
    var outLen = Math.floor((len * 3) / 4);
    var out = new Uint8Array(outLen);
    var p = 0;
    for (var i = 0; i < len; i += 4) {
      var c0 = B64_LOOKUP[clean.charCodeAt(i)];
      var c1 = i + 1 < len ? B64_LOOKUP[clean.charCodeAt(i + 1)] : 0;
      var c2 = i + 2 < len ? B64_LOOKUP[clean.charCodeAt(i + 2)] : -1;
      var c3 = i + 3 < len ? B64_LOOKUP[clean.charCodeAt(i + 3)] : -1;
      out[p++] = ((c0 << 2) | (c1 >> 4)) & 255;
      if (c2 >= 0 && p < outLen) out[p++] = (((c1 & 15) << 4) | (c2 >> 2)) & 255;
      if (c3 >= 0 && p < outLen) out[p++] = (((c2 & 3) << 6) | c3) & 255;
    }
    return out.subarray(0, p);
  }

  function utf8ToBytes(str) {
    var s = String(str);
    var out = [];
    for (var i = 0; i < s.length; i++) {
      var cp = s.charCodeAt(i);
      if (cp >= 0xd800 && cp <= 0xdbff && i + 1 < s.length) {
        var lo = s.charCodeAt(i + 1);
        if (lo >= 0xdc00 && lo <= 0xdfff) {
          cp = 0x10000 + ((cp - 0xd800) << 10) + (lo - 0xdc00);
          i++;
        }
      }
      if (cp < 0x80) {
        out.push(cp);
      } else if (cp < 0x800) {
        out.push(0xc0 | (cp >> 6), 0x80 | (cp & 63));
      } else if (cp < 0x10000) {
        out.push(0xe0 | (cp >> 12), 0x80 | ((cp >> 6) & 63), 0x80 | (cp & 63));
      } else {
        out.push(
          0xf0 | (cp >> 18),
          0x80 | ((cp >> 12) & 63),
          0x80 | ((cp >> 6) & 63),
          0x80 | (cp & 63)
        );
      }
    }
    return new Uint8Array(out);
  }

  function bytesToUtf8(bytes) {
    var out = '';
    var i = 0;
    var len = bytes.length;
    while (i < len) {
      var b0 = bytes[i++];
      if (b0 < 0x80) {
        out += String.fromCharCode(b0);
      } else if ((b0 & 0xe0) === 0xc0 && i < len) {
        var b1 = bytes[i++];
        out += String.fromCharCode(((b0 & 0x1f) << 6) | (b1 & 0x3f));
      } else if ((b0 & 0xf0) === 0xe0 && i + 1 < len) {
        var b1e = bytes[i++];
        var b2e = bytes[i++];
        out += String.fromCharCode(((b0 & 0x0f) << 12) | ((b1e & 0x3f) << 6) | (b2e & 0x3f));
      } else if ((b0 & 0xf8) === 0xf0 && i + 2 < len) {
        var b1f = bytes[i++];
        var b2f = bytes[i++];
        var b3f = bytes[i++];
        var cp = (((b0 & 0x07) << 18) | ((b1f & 0x3f) << 12) | ((b2f & 0x3f) << 6) | (b3f & 0x3f)) - 0x10000;
        out += String.fromCharCode(0xd800 + (cp >> 10), 0xdc00 + (cp & 0x3ff));
      } else {
        out += '\ufffd';
      }
    }
    return out;
  }

  function bytesToAscii(bytes) {
    var out = '';
    for (var i = 0; i < bytes.length; i++) {
      out += String.fromCharCode(bytes[i] & 0x7f);
    }
    return out;
  }

  // ---- Minimal Buffer implementation ----
  function decorateBuffer(arr) {
    arr._isBuffer = true;
    Object.setPrototypeOf(arr, BufferProto);
    return arr;
  }

  var BufferProto = Object.create(Uint8Array.prototype);

  BufferProto.toString = function (encoding) {
    var enc = (encoding || 'utf8').toLowerCase();
    if (enc === 'hex') return bytesToHex(this);
    if (enc === 'base64') return bytesToBase64(this, false);
    if (enc === 'base64url') return bytesToBase64(this, true);
    if (enc === 'ascii' || enc === 'latin1') return bytesToAscii(this);
    return bytesToUtf8(this);
  };

  BufferProto.subarray = function (start, end) {
    return decorateBuffer(Uint8Array.prototype.subarray.call(this, start, end));
  };

  BufferProto.slice = function (start, end) {
    return decorateBuffer(Uint8Array.prototype.subarray.call(this, start, end));
  };

  BufferProto.copy = function (target, targetStart, sourceStart, sourceEnd) {
    var tStart = targetStart || 0;
    var sStart = sourceStart || 0;
    var sEnd = sourceEnd === undefined ? this.length : sourceEnd;
    var count = Math.min(sEnd - sStart, target.length - tStart);
    for (var i = 0; i < count; i++) {
      target[tStart + i] = this[sStart + i];
    }
    return count;
  };

  BufferProto.equals = function (other) {
    if (!other || this.length !== other.length) return false;
    for (var i = 0; i < this.length; i++) {
      if (this[i] !== other[i]) return false;
    }
    return true;
  };

  BufferProto.at = function (index) {
    var idx = index < 0 ? this.length + index : index;
    return idx >= 0 && idx < this.length ? this[idx] : undefined;
  };

  BufferProto.readUInt32LE = function (offset) {
    var o = offset || 0;
    return ((this[o]) | (this[o + 1] << 8) | (this[o + 2] << 16) | (this[o + 3] << 24)) >>> 0;
  };

  BufferProto.readInt32LE = function (offset) {
    var o = offset || 0;
    return (this[o]) | (this[o + 1] << 8) | (this[o + 2] << 16) | (this[o + 3] << 24);
  };

  BufferProto.readUInt32BE = function (offset) {
    var o = offset || 0;
    return ((this[o] << 24) | (this[o + 1] << 16) | (this[o + 2] << 8) | this[o + 3]) >>> 0;
  };

  BufferProto.writeUInt32LE = function (value, offset) {
    var o = offset || 0;
    var v = value >>> 0;
    this[o] = v & 255;
    this[o + 1] = (v >>> 8) & 255;
    this[o + 2] = (v >>> 16) & 255;
    this[o + 3] = (v >>> 24) & 255;
    return o + 4;
  };

  BufferProto.writeUInt32BE = function (value, offset) {
    var o = offset || 0;
    var v = value >>> 0;
    this[o] = (v >>> 24) & 255;
    this[o + 1] = (v >>> 16) & 255;
    this[o + 2] = (v >>> 8) & 255;
    this[o + 3] = v & 255;
    return o + 4;
  };

  BufferProto.writeFloatLE = function (value, offset) {
    var o = offset || 0;
    var dv = new DataView(this.buffer, this.byteOffset + o, 4);
    dv.setFloat32(0, value, true);
    return o + 4;
  };

  BufferProto.readBigUInt64LE = function (offset) {
    var o = offset || 0;
    var lo = BigInt(this.readUInt32LE(o));
    var hi = BigInt(this.readUInt32LE(o + 4));
    return (hi << BigInt(32)) | lo;
  };

  BufferProto.writeBigUInt64LE = function (value, offset) {
    var o = offset || 0;
    var v = BigInt.asUintN(64, value);
    var lo = Number(v & BigInt(0xffffffff));
    var hi = Number((v >> BigInt(32)) & BigInt(0xffffffff));
    this.writeUInt32LE(lo, o);
    this.writeUInt32LE(hi, o + 4);
    return o + 8;
  };

  BufferProto.writeBigUInt64BE = function (value, offset) {
    var o = offset || 0;
    var v = BigInt.asUintN(64, value);
    var lo = Number(v & BigInt(0xffffffff));
    var hi = Number((v >> BigInt(32)) & BigInt(0xffffffff));
    this.writeUInt32BE(hi, o);
    this.writeUInt32BE(lo, o + 4);
    return o + 8;
  };

  var Buffer = {
    isBuffer: function (obj) {
      return Boolean(obj && obj._isBuffer);
    },
    alloc: function (size, fill) {
      var arr = new Uint8Array(size);
      if (fill !== undefined) {
        arr.fill(typeof fill === 'number' ? fill & 255 : 0);
      }
      return decorateBuffer(arr);
    },
    from: function (value, encoding) {
      if (typeof value === 'string') {
        var enc = (encoding || 'utf8').toLowerCase();
        if (enc === 'hex') return decorateBuffer(hexToBytes(value));
        if (enc === 'base64' || enc === 'base64url') return decorateBuffer(base64ToBytes(value));
        if (enc === 'ascii' || enc === 'latin1') {
          var a = new Uint8Array(value.length);
          for (var i = 0; i < value.length; i++) a[i] = value.charCodeAt(i) & 255;
          return decorateBuffer(a);
        }
        return decorateBuffer(utf8ToBytes(value));
      }
      if (value instanceof Uint8Array) {
        return decorateBuffer(new Uint8Array(value));
      }
      if (Array.isArray(value)) {
        return decorateBuffer(Uint8Array.from(value));
      }
      if (value && typeof value.length === 'number') {
        return decorateBuffer(Uint8Array.from(value));
      }
      return decorateBuffer(new Uint8Array(0));
    },
    concat: function (list) {
      var total = 0;
      for (var i = 0; i < list.length; i++) total += list[i].length;
      var out = new Uint8Array(total);
      var offset = 0;
      for (var j = 0; j < list.length; j++) {
        out.set(list[j], offset);
        offset += list[j].length;
      }
      return decorateBuffer(out);
    }
  };

  global.Buffer = Buffer;

  // ---- Minimal URL polyfill if absent ----
  if (typeof global.URL === 'undefined') {
    global.URL = function URL(input) {
      var s = String(input);
      var m = /^(https?):\/\/([^\/?#]+)([^?#]*)(\?[^#]*)?(#.*)?$/i.exec(s);
      if (!m) throw new TypeError('Invalid URL: ' + s);
      this.protocol = m[1].toLowerCase() + ':';
      var authority = m[2];
      var atIdx = authority.indexOf('@');
      this.username = '';
      this.password = '';
      var hostPort = authority;
      if (atIdx >= 0) {
        var creds = authority.slice(0, atIdx);
        hostPort = authority.slice(atIdx + 1);
        var colon = creds.indexOf(':');
        if (colon >= 0) {
          this.username = creds.slice(0, colon);
          this.password = creds.slice(colon + 1);
        } else {
          this.username = creds;
        }
      }
      var portIdx = hostPort.lastIndexOf(':');
      if (portIdx >= 0) {
        this.hostname = hostPort.slice(0, portIdx).toLowerCase();
        this.port = hostPort.slice(portIdx + 1);
      } else {
        this.hostname = hostPort.toLowerCase();
        this.port = '';
      }
      this.host = this.port ? (this.hostname + ':' + this.port) : this.hostname;
      this.pathname = m[3] || '/';
      this.search = m[4] || '';
      this.hash = m[5] || '';
      this.origin = this.protocol + '//' + this.host;
      this.href = this.origin + this.pathname + this.search + this.hash;
    };
  }

  if (typeof Object.hasOwn !== 'function') {
    Object.hasOwn = function (obj, prop) {
      return Object.prototype.hasOwnProperty.call(obj, prop);
    };
  }

  // ---- Node built-in bridges (jsf Dart host functions) ----
  var nodeCrypto = {
    createHash: function (alg) {
      var chunks = [];
      return {
        update: function (data, enc) {
          var buf = Buffer.isBuffer(data) ? data : Buffer.from(data, enc);
          chunks.push(buf);
          return this;
        },
        digest: function (encoding) {
          var all = Buffer.concat(chunks);
          var hex = global.__zhHostHash(String(alg), all.toString('hex'));
          var out = Buffer.from(hex, 'hex');
          return encoding ? out.toString(encoding) : out;
        }
      };
    },
    createCipheriv: function (alg, key, iv) {
      var autoPadding = true;
      var chunks = [];
      return {
        setAutoPadding: function (flag) {
          autoPadding = Boolean(flag);
        },
        update: function (data) {
          chunks.push(Buffer.isBuffer(data) ? data : Buffer.from(data));
          return Buffer.alloc(0);
        },
        final: function () {
          var all = Buffer.concat(chunks);
          var hex = global.__zhHostAesEncrypt(
            String(alg),
            Buffer.from(key).toString('hex'),
            Buffer.from(iv).toString('hex'),
            all.toString('hex'),
            autoPadding
          );
          return Buffer.from(hex, 'hex');
        }
      };
    },
    createDecipheriv: function (alg, key, iv) {
      var autoPadding = true;
      var chunks = [];
      return {
        setAutoPadding: function (flag) {
          autoPadding = Boolean(flag);
        },
        update: function (data) {
          chunks.push(Buffer.isBuffer(data) ? data : Buffer.from(data));
          return Buffer.alloc(0);
        },
        final: function () {
          var all = Buffer.concat(chunks);
          var hex = global.__zhHostAesDecrypt(
            String(alg),
            Buffer.from(key).toString('hex'),
            Buffer.from(iv).toString('hex'),
            all.toString('hex'),
            autoPadding
          );
          return Buffer.from(hex, 'hex');
        }
      };
    },
    randomBytes: function (n) {
      var hex = global.__zhHostRandomBytes(Number(n));
      return Buffer.from(hex, 'hex');
    },
    randomUUID: function () {
      return global.__zhHostRandomUuid();
    }
  };

  var nodeZlib = {
    gzipSync: function (buf) {
      var input = Buffer.isBuffer(buf) ? buf : Buffer.from(buf);
      var hex = global.__zhHostGzip(input.toString('hex'));
      return Buffer.from(hex, 'hex');
    },
    gunzipSync: function (buf) {
      var input = Buffer.isBuffer(buf) ? buf : Buffer.from(buf);
      var hex = global.__zhHostGunzip(input.toString('hex'));
      return Buffer.from(hex, 'hex');
    }
  };

  // ---- Simple CommonJS module registry ----
  var modules = new Map();
  var factories = new Map();
  modules.set('node:crypto', { exports: nodeCrypto });
  modules.set('crypto', { exports: nodeCrypto });
  modules.set('node:zlib', { exports: nodeZlib });
  modules.set('zlib', { exports: nodeZlib });

  global.__registerModule = function (id, factory) {
    factories.set(String(id), factory);
    modules.delete(String(id));
  };

  global.require = function (id) {
    var key = String(id);
    if (key.indexOf('./') === 0) key = key.slice(2);
    if (!modules.has(key) && !factories.has(key) && key.indexOf('.js') === -1) {
      if (factories.has(key + '.js')) key = key + '.js';
    }
    if (modules.has(key)) return modules.get(key).exports;
    if (!factories.has(key)) {
      throw new Error('Module not found: ' + id);
    }
    var mod = { exports: {} };
    modules.set(key, mod);
    try {
      factories.get(key)(global.require, mod, mod.exports);
    } catch (e) {
      if (e && typeof e === 'object') {
        e.stack = String(e) + '\n' + (e.stack || '');
      }
      throw e;
    }
    return mod.exports;
  };
})(globalThis);
''';

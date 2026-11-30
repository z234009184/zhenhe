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

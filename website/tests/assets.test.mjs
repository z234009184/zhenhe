import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync, existsSync } from 'node:fs';
import { resolve } from 'node:path';
import { downloadUrl } from '../dist/invite/registration.js';
const root = resolve(import.meta.dirname, '../dist');
const html = readFileSync(`${root}/invite/index.html`, 'utf8');
test('注册页资源与模块依赖都在发布目录', () => {
  for (const match of html.matchAll(/(?:src|href)="([^"#]+)"/g)) {
    if (/^https:/.test(match[1])) continue;
    const local = match[1].split(/[?#]/)[0];
    assert.ok(existsSync(resolve(root, local.startsWith('/') ? `.${local}` : `invite/${local}`)), local);
  }
  const page = readFileSync(`${root}/invite/page.js`, 'utf8');
  for (const match of page.matchAll(/from '(\.\/[^']+)'/g)) assert.ok(existsSync(resolve(root, 'invite', match[1].split('?')[0])));
});
test('固定下载入口、隐私和表单保护已启用', () => {
  assert.equal(downloadUrl, 'https://zhenhewenyin.top/#download');
  assert.match(html, /name="referrer" content="no-referrer"/);
  assert.match(html, /name="robots" content="noindex,nofollow"/);
  assert.match(html, /form-action 'none'/);
  assert.match(html, /<fieldset id="fields" disabled>/);
  assert.match(html, /<noscript>/);
  assert.match(readFileSync(`${root}/index.html`, 'utf8'), /id="download"/);
  for (const file of ['page.js', 'registration.js']) {
    assert.doesNotMatch(readFileSync(`${root}/invite/${file}`, 'utf8'), /localStorage|sessionStorage|console\./);
  }
});
test('公开配置限定 anon 角色，发布清单包含邀请页且不包含测试和 QA', () => {
  const config = readFileSync(`${root}/invite/public-config.js`, 'utf8');
  const token = JSON.parse(config.match(/anonKey = ("[^"]+")/)[1]);
  assert.equal(JSON.parse(Buffer.from(token.split('.')[1], 'base64url')).role, 'anon');
  const script = readFileSync(resolve(root, '../deploy/publish.sh'), 'utf8');
  assert.match(script, /sitemap.xml assets invite/);
  assert.doesNotMatch(script, /tar.*(?:tests|qa)/);
});
test('回滚降级页直接显示安全解析的邀请码且不调用注册接口', () => {
  const fallback = readFileSync(resolve(root, '../deploy/invite-fallback.html'), 'utf8');
  assert.match(fallback, /id="fallback-code"/);
  const script = readFileSync(`${root}/invite/fallback.js`, 'utf8');
  assert.match(script, /textContent/);
  assert.doesNotMatch(script, /fetch|innerHTML|signUp|anonKey/);
});

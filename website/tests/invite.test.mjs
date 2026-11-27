import test from 'node:test';
import assert from 'node:assert/strict';
import { parseInvite, validateForm, Registration, createApi, ApiError } from '../dist/invite/registration.js';

const form = { email: ' guest@example.com ', password: 'test-password', confirmPassword: 'test-password', consent: true };
const session = { access_token: 'test-session', user: { id: 'test-user' } };
const deferred = () => { let resolve; const promise = new Promise(r => { resolve = r; }); return { promise, resolve }; };
function setup(overrides = {}) {
  const calls = [];
  const api = {
    checkCode: async code => { calls.push(['check', code]); return true; },
    signUp: async input => { calls.push(['signup', input]); return session; },
    wallet: async token => { calls.push(['wallet', token]); return [{ has_inviter: true }]; },
    ...overrides,
  };
  const states = [];
  const registration = new Registration(api, state => states.push(state));
  registration.setCode('AB23CD');
  return { registration, states, calls };
}

test('邀请码来自当前 URL，规范化并拒绝冲突和非法字符', () => {
  assert.deepEqual(parseInvite('?code=%20ab23cd%20'), { code: 'AB23CD', error: '' });
  assert.deepEqual(parseInvite(''), { code: '', error: '' });
  assert.equal(parseInvite('?code=AB23CD&code=EF45GH').error, '邀请链接包含不同的邀请码，请向好友确认');
  assert.ok(parseInvite('?code=%3Cscript%3E').error);
  assert.ok(parseInvite('?code=IO01LL').error);
  assert.equal(parseInvite('?code=ab23cd&code=AB23CD').error, '');
});

test('表单校验邮箱、密码、确认密码和隐私同意', () => {
  assert.deepEqual(validateForm(form), {});
  assert.ok(validateForm({ ...form, email: 'broken' }).email);
  assert.ok(validateForm({ ...form, password: '123' }).password);
  assert.ok(validateForm({ ...form, confirmPassword: 'different' }).confirmPassword);
  assert.ok(validateForm({ ...form, consent: false }).consent);
});

test('提交携带规范化邀请码，核对后才显示完成且状态不包含会话', async () => {
  const { registration: r, states, calls } = setup();
  await r.submit(form);
  assert.equal(r.state.phase, 'complete');
  assert.equal(r.state.linked, true);
  assert.deepEqual(calls[1], ['signup', { email: 'guest@example.com', password: form.password, code: 'AB23CD' }]);
  assert.equal(JSON.stringify(states).includes('test-session'), false);
  assert.equal(JSON.stringify(states).includes(form.password), false);
  await r.submit(form);
  assert.equal(calls.filter(c => c[0] === 'signup').length, 1);
});

test('普通注册不虚构邀请关系，仍初始化资料', async () => {
  const { registration: r, calls } = setup({ wallet: async () => [{ has_inviter: false }] });
  r.setCode('');
  await r.submit(form);
  assert.equal(r.state.phase, 'complete');
  assert.equal(r.state.linked, false);
  assert.equal(calls[0][1].code, '');
});

test('无效邀请码和校验失败不发起注册', async () => {
  for (const checkCode of [async () => false, async () => { throw new Error('network'); }]) {
    const { registration: r, calls } = setup({ checkCode });
    await r.submit(form);
    assert.equal(r.state.phase, 'editing');
    assert.ok(r.state.codeError);
    assert.equal(calls.length, 0);
  }
});

test('查询失败只重试核对，不重试注册', async () => {
  let attempts = 0;
  const { registration: r, calls } = setup({ wallet: async () => {
    if (++attempts === 1) throw new Error('offline');
    return [{ has_inviter: true }];
  } });
  await r.submit(form);
  assert.equal(r.state.phase, 'registered_pending_check');
  await r.retryVerification();
  assert.equal(r.state.phase, 'complete');
  assert.equal(calls.filter(c => c[0] === 'signup').length, 1);
});

test('服务端未绑定时不报关联成功', async () => {
  const { registration: r } = setup({ wallet: async () => [{ has_inviter: false }] });
  await r.submit(form);
  assert.equal(r.state.phase, 'registered_unbound');
});

test('无会话或隐藏重复身份的响应保持待确认', async () => {
  for (const response of [{ id: 'waiting' }, { user: { identities: [] } }]) {
    const { registration: r, calls } = setup({ signUp: async () => response });
    await r.submit(form);
    assert.equal(r.state.phase, 'awaiting_email');
    assert.equal(calls.some(c => c[0] === 'wallet'), false);
  }
});

test('重复账号与限流可反馈，网络或服务端不确定结果禁止自动重发', async () => {
  for (const [error, phase] of [
    [new ApiError(422, 'user_already_exists'), 'editing'],
    [new ApiError(429, 'over_request_rate_limit'), 'editing'],
    [new Error('network'), 'registration_unknown'],
    [new ApiError(500, 'unexpected_failure'), 'registration_unknown'],
  ]) {
    let count = 0;
    const { registration: r } = setup({ signUp: async () => { ++count; throw error; } });
    await r.submit(form);
    assert.equal(r.state.phase, phase);
    assert.ok(r.state.message);
    if (phase === 'registration_unknown') { await r.submit(form); assert.equal(count, 1); }
  }
});

test('重复点击只发一次注册，提交期间邀请码不能变化', async () => {
  const pending = deferred();
  let count = 0;
  const { registration: r } = setup({ signUp: async () => { ++count; return pending.promise; } });
  const first = r.submit(form);
  await Promise.resolve();
  assert.equal(r.setCode('EF45GH'), false);
  await r.submit(form);
  pending.resolve(session);
  await first;
  assert.equal(count, 1);
  assert.equal(r.state.code, 'AB23CD');
});

test('旧校验响应不覆盖新邀请码', async () => {
  const pending = deferred();
  const { registration: r } = setup({ checkCode: code => code === 'AB23CD' ? pending.promise : Promise.resolve(false) });
  const old = r.checkCode();
  r.setCode('EF45GH');
  await r.checkCode();
  pending.resolve(true);
  await old;
  assert.equal(r.state.code, 'EF45GH');
  assert.ok(r.state.codeError);
});

test('页面销毁后不再更新状态或发钱包请求', async () => {
  const pending = deferred();
  const { registration: r, states, calls } = setup({ signUp: async () => pending.promise });
  const work = r.submit(form);
  await Promise.resolve();
  r.dispose();
  const count = states.length;
  pending.resolve(session);
  await work;
  assert.equal(states.length, count);
  assert.equal(calls.some(c => c[0] === 'wallet'), false);
});

test('HTTP 契约：metadata、认证头和固定端点', async () => {
  const requests = [];
  const api = createApi({ anonKey: 'test-public-key', fetchImpl: async (url, options) => {
    requests.push({ url, options });
    return new Response(JSON.stringify(url.includes('check_invite') ? true : url.includes('get_my_wallet') ? [{ has_inviter: true }] : session), { status: 200 });
  } });
  await api.checkCode('AB23CD');
  await api.signUp({ email: form.email.trim(), password: form.password, code: 'AB23CD' });
  await api.wallet('test-session');
  assert.ok(requests.every(r => r.url.startsWith('https://supabase.zhenhewenyin.top/')));
  assert.deepEqual(JSON.parse(requests[1].options.body).data, { invite_code: 'AB23CD' });
  assert.equal(requests[2].options.headers.Authorization, 'Bearer test-session');
  assert.equal(requests[1].options.credentials, 'omit');
  assert.equal(requests[1].options.referrerPolicy, 'no-referrer');
});

test('HTTP 超时和非 JSON 响应安全失败，不回显响应体', async () => {
  const api = createApi({ anonKey: 'test-key', timeoutMs: 5, fetchImpl: (_url, { signal }) => new Promise((_resolve, reject) => signal.addEventListener('abort', () => reject(new Error('aborted')))) });
  await assert.rejects(api.checkCode('AB23CD'));
  const invalid = createApi({ anonKey: 'test-key', fetchImpl: async () => new Response('private response', { status: 502 }) });
  await assert.rejects(invalid.signUp({}), e => !e.message.includes('private response'));
});

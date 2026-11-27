// 注册逻辑与页面渲染分离；账号及邀请关系始终以后端为准。
const codePattern = /^[ABCDEFGHJKMNPQRSTUVWXYZ23456789]{6}$/;
export const downloadUrl = 'https://zhenhewenyin.top/#download';
export const normalizeCode = value => String(value ?? '').trim().toUpperCase();
export const codeError = code => code && !codePattern.test(code) ? '邀请码应为 6 位字母或数字，请检查好友发来的链接' : '';
export function parseInvite(search) {
  const codes = new URLSearchParams(search).getAll('code').map(normalizeCode);
  const code = codes[0] ?? '';
  return { code, error: new Set(codes).size > 1 ? '邀请链接包含不同的邀请码，请向好友确认' : codeError(code) };
}
export function validateForm({ email = '', password = '', confirmPassword = '', consent }) {
  const errors = {};
  if (email.trim().length > 254 || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email.trim())) errors.email = '请输入有效的邮箱地址';
  if (password.length < 6) errors.password = '密码至少需要 6 位';
  if (!confirmPassword || password !== confirmPassword) errors.confirmPassword = '两次输入的密码不一致';
  if (!consent) errors.consent = '请先阅读并同意隐私政策';
  return errors;
}
export class ApiError extends Error {
  constructor(status, code = '') { super('请求未完成'); this.status = status; this.code = code; }
}
function errorMessage(error) {
  if (error.status === 429) return '操作过于频繁，请稍后重试';
  if (['user_already_exists', 'email_exists'].includes(error.code)) return '此邮箱已注册，请下载 App 后直接登录';
  if (['weak_password', 'validation_failed'].includes(error.code)) return '请检查邮箱和密码，密码至少需要 6 位';
  if (error.code === 'signup_disabled') return '注册暂未开放，请稍后再试';
  if (error.code === 'email_address_invalid' || error.code === 'email_address_not_authorized') return '请使用可接收邮件的有效邮箱';
  return '暂时无法注册，请稍后重试';
}
export function createApi({ anonKey, fetchImpl = globalThis.fetch, timeoutMs = 15000 }) {
  const requests = new Set();
  async function request(path, body, token = anonKey) {
    const controller = new AbortController();
    requests.add(controller);
    const timer = setTimeout(() => controller.abort(), timeoutMs);
    try {
      const response = await fetchImpl(`https://supabase.zhenhewenyin.top${path}`, {
        method: 'POST', credentials: 'omit', cache: 'no-store', referrerPolicy: 'no-referrer',
        headers: { apikey: anonKey, Authorization: `Bearer ${token}`, 'Content-Type': 'application/json' },
        body: JSON.stringify(body), signal: controller.signal,
      });
      let payload;
      try { payload = await response.json(); } catch { throw new ApiError(response.ok ? 0 : response.status, 'invalid_response'); }
      if (!response.ok) throw new ApiError(response.status, payload?.error_code ?? payload?.code ?? '');
      return payload;
    } finally { clearTimeout(timer); requests.delete(controller); }
  }
  return {
    async checkCode(code) {
      const data = await request('/rest/v1/rpc/check_invite_code', { p_code: code });
      if (typeof data !== 'boolean') throw new ApiError(0, 'invalid_response');
      return data;
    },
    signUp: ({ email, password, code }) => request('/auth/v1/signup', { email, password, data: code ? { invite_code: code } : {} }),
    wallet: token => request('/rest/v1/rpc/get_my_wallet', {}, token),
    dispose() { for (const controller of requests) controller.abort(); requests.clear(); },
  };
}
export class Registration {
  #api; #notify; #generation = 0; #disposed = false; #token = null;
  state = { phase: 'editing', code: '', codeError: '', codeValid: false, checking: false, errors: {}, message: '', linked: false };
  constructor(api, onState = () => {}) { this.#api = api; this.#notify = onState; }
  #update(values) {
    if (this.#disposed) return;
    this.state = { ...this.state, ...values };
    this.#notify(this.state);
  }
  setCode(value, error = '') {
    if (this.#disposed || this.state.phase !== 'editing') return false;
    ++this.#generation;
    const code = normalizeCode(value);
    this.#update({ code, codeError: error || codeError(code), codeValid: false, checking: false, message: '' });
    return true;
  }
  async checkCode() {
    if (this.#disposed) return false;
    const generation = ++this.#generation;
    const code = this.state.code;
    const formatError = codeError(code);
    if (this.state.codeError && !formatError && !this.state.codeValid && this.state.codeError.includes('链接包含')) return false;
    if (!code || formatError) {
      this.#update({ codeError: formatError, codeValid: !code, checking: false });
      return !code;
    }
    this.#update({ checking: true, codeError: '', codeValid: false });
    try {
      const valid = await this.#api.checkCode(code);
      if (this.#disposed || generation !== this.#generation) return false;
      this.#update({ codeValid: valid, codeError: valid ? '' : '邀请码无效，请确认后重试，或选择不使用邀请' });
      return valid;
    } catch {
      if (!this.#disposed && generation === this.#generation) this.#update({ codeError: '邀请码校验失败，请检查网络后重试' });
      return false;
    } finally {
      if (!this.#disposed && generation === this.#generation) this.#update({ checking: false });
    }
  }
  async submit(form) {
    if (this.#disposed || this.state.phase !== 'editing') return;
    const errors = validateForm(form);
    this.#update({ errors, message: '' });
    if (Object.keys(errors).length) return;
    this.#update({ phase: 'validating' });
    if (!await this.checkCode()) { this.#update({ phase: 'editing' }); return; }
    if (this.#disposed) return;
    this.#update({ phase: 'submitting' });
    let response;
    try {
      response = await this.#api.signUp({ email: form.email.trim(), password: form.password, code: this.state.code });
    } catch (error) {
      const definiteFailure = error instanceof ApiError && error.status >= 400 && error.status < 500;
      this.#update({ phase: definiteFailure ? 'editing' : 'registration_unknown', message: definiteFailure ? errorMessage(error) : '暂时无法确认注册结果。请勿重复注册，可下载 App 尝试登录；如需验证，请检查邮箱。' });
      return;
    }
    if (this.#disposed) return;
    if (!response || typeof response !== 'object') {
      this.#update({ phase: 'registration_unknown', message: '暂时无法确认注册结果，请下载 App 尝试登录。' });
      return;
    }
    if (!response.access_token || !response.user?.id) {
      this.#update({ phase: 'awaiting_email', message: '请检查邮箱中的验证邮件；如果你已注册，请直接在 App 登录。邀请关系尚未确认。' });
      return;
    }
    this.#token = response.access_token;
    response = null;
    await this.#verify();
  }
  async #verify() {
    this.#update({ phase: 'verifying_binding', message: '' });
    try {
      const rows = await this.#api.wallet(this.#token);
      if (this.#disposed) return;
      const wallet = Array.isArray(rows) && rows.length === 1 ? rows[0] : null;
      if (typeof wallet?.has_inviter !== 'boolean') throw new ApiError(0, 'invalid_response');
      const linked = Boolean(this.state.code) && wallet.has_inviter;
      this.#token = null;
      this.#update({ phase: this.state.code && !linked ? 'registered_unbound' : 'complete', linked });
    } catch {
      this.#update({ phase: 'registered_pending_check', message: '账号已创建，暂时无法确认邀请关联。可重试核对，无需重新注册。' });
    }
  }
  async retryVerification() {
    if (this.#disposed || this.state.phase !== 'registered_pending_check' || !this.#token) return;
    await this.#verify();
  }
  dispose() { this.#disposed = true; ++this.#generation; this.#token = null; this.#api.dispose?.(); }
}

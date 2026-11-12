import { Registration, createApi, parseInvite, downloadUrl } from './registration.js?v=20261111-1';
import { anonKey } from './public-config.js?v=20261111-1';

const $ = id => document.getElementById(id);
const inputIds = { email: 'email', password: 'password', confirmPassword: 'confirm-password', consent: 'consent' };
const finalPhases = new Set(['complete', 'registered_unbound', 'registered_pending_check', 'awaiting_email', 'registration_unknown']);
let previousPhase;
function render(state) {
  const finished = finalPhases.has(state.phase);
  const busy = !finished && state.phase !== 'editing';
  $('fields').disabled = busy;
  $('register-form').setAttribute('aria-busy', String(busy));
  $('editor').hidden = finished;
  $('result').hidden = !finished;
  $('invite-error').textContent = state.codeError;
  $('invite-code').setAttribute('aria-invalid', String(Boolean(state.codeError)));
  $('invite-status').textContent = state.checking ? '正在核对邀请码…' : state.codeError ? '请确认邀请码后再注册' : !state.code ? '本次注册没有邀请人，可填写邀请码' : state.codeValid ? '邀请码有效，注册时将自动关联' : '已从链接带入邀请码，注册前将自动核对';
  $('invite-status').classList.toggle('valid', Boolean(state.code && state.codeValid));
  $('clear-code').hidden = !state.code;
  $('check-code').disabled = state.checking;
  $('submit-button').textContent = busy ? '正在处理，请稍候…' : state.code ? '注册并接受邀请 ↗' : '创建账号 ↗';
  $('form-message').textContent = finished ? '' : state.message;
  $('progress').textContent = state.phase === 'verifying_binding' ? '账号已创建，正在核对邀请关联…' : state.phase === 'submitting' ? '正在创建账号，请不要重复提交…' : state.phase === 'validating' ? '正在核对注册信息…' : '';
  for (const [field, id] of Object.entries(inputIds)) {
    $(`${field}-error`).textContent = state.errors[field] ?? '';
    $(id).setAttribute('aria-invalid', String(Boolean(state.errors[field])));
  }
  if (state.phase === 'verifying_binding' || finished) {
    $('password').value = '';
    $('confirm-password').value = '';
  }
  if (finished) {
    const descriptions = {
      complete: [state.linked ? '注册成功，邀请已关联' : '注册成功', state.linked ? '好友的邀请已与你的账号关联。现在下载 App，用同一个账号开启你的好时光。' : '你的账号已准备好。现在下载 App，用刚注册的邮箱和密码登录。'],
      registered_unbound: ['账号已创建，邀请未关联', '本次邀请未能关联成功，注册后无法补绑。你仍可使用此账号登录 App，无需再次注册。'],
      registered_pending_check: ['账号已创建，关联待确认', state.message],
      awaiting_email: ['请检查邮箱或登录', state.message],
      registration_unknown: ['注册结果待确认', state.message],
    };
    const [title, message] = descriptions[state.phase];
    $('result-title').textContent = title;
    $('result-message').textContent = message;
    $('result-mark').textContent = state.phase === 'complete' ? '✓' : 'i';
    $('retry-check').hidden = state.phase !== 'registered_pending_check';
    if (previousPhase !== state.phase) $('result-title').focus();
  }
  previousPhase = state.phase;
}
const registration = new Registration(createApi({ anonKey }), render);
const initial = parseInvite(location.search);
$('invite-code').value = initial.code;
registration.setCode(initial.code, initial.error);
$('download-app').href = downloadUrl;
const listeners = new AbortController();
const listen = (id, event, callback) => $(id).addEventListener(event, callback, { signal: listeners.signal });
listen('invite-code', 'input', () => registration.setCode($('invite-code').value));
listen('invite-code', 'blur', () => { $('invite-code').value = registration.state.code; void registration.checkCode(); });
listen('check-code', 'click', () => { void registration.checkCode(); });
listen('clear-code', 'click', () => { $('invite-code').value = ''; registration.setCode(''); });
listen('register-form', 'submit', async event => {
  event.preventDefault();
  await registration.submit({ email: $('email').value, password: $('password').value, confirmPassword: $('confirm-password').value, consent: $('consent').checked });
  if (registration.state.phase === 'editing') {
    const first = Object.keys(registration.state.errors)[0];
    if (first) $(inputIds[first]).focus();
    else if (registration.state.codeError) $('invite-code').focus();
  }
});
listen('retry-check', 'click', () => { void registration.retryVerification(); });
window.addEventListener('pagehide', () => { registration.dispose(); listeners.abort(); $('password').value = ''; $('confirm-password').value = ''; }, { once: true });
// 从浏览器前进/后退缓存返回时重新初始化，避免恢复已销毁的控制器或密码。
window.addEventListener('pageshow', event => { if (event.persisted) location.reload(); });
if (initial.code && !initial.error) void registration.checkCode();

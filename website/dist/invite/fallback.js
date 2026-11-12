import { parseInvite } from './registration.js?v=20261111-1';
const invite = parseInvite(location.search);
document.getElementById('fallback-code').textContent = invite.error || invite.code || '此链接未包含邀请码';

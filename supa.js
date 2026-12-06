(function (root) {
'use strict';
const C = root.KAS_CONFIG || {}, LS = 'hapia-kas-ses';
const aktif = /^https:\/\/[a-z0-9-]+\.supabase\.co$/.test(C.url || '') && typeof C.anonKey === 'string' && C.anonKey.length > 20;
let ses = null; try { ses = JSON.parse(localStorage.getItem(LS)); } catch { /* belum masuk */ }
const simpanSes = s => { ses = s; try { s ? localStorage.setItem(LS, JSON.stringify(s)) : localStorage.removeItem(LS); } catch { /* abaikan */ } };
const pesan = async r => { try { const j = await r.json(); return j.message || j.msg || j.error_description || j.error || 'HTTP ' + r.status; } catch { return 'HTTP ' + r.status; } };
const ubah = j => ({ access_token: j.access_token, refresh_token: j.refresh_token, expires_at: Math.floor(Date.now() / 1000) + (j.expires_in || 3600), user: { id: j.user && j.user.id, email: j.user && j.user.email } });
const auth = (grant, body) => fetch(C.url + '/auth/v1/token?grant_type=' + grant, { method: 'POST', headers: { apikey: C.anonKey, 'Content-Type': 'application/json' }, body: JSON.stringify(body) });
async function signIn(email, password) { const r = await auth('password', { email, password }); if (!r.ok) throw new Error(await pesan(r)); simpanSes(ubah(await r.json())); return ses.user; }
async function refresh() {
  if (!ses) throw new Error('Belum masuk');
  const r = await auth('refresh_token', { refresh_token: ses.refresh_token });
  if (!r.ok) { simpanSes(null); throw new Error('Sesi berakhir, silakan masuk lagi'); }
  simpanSes(ubah(await r.json()));
}
async function token() { if (!ses) throw new Error('Belum masuk'); if (ses.expires_at - 60 < Date.now() / 1000) await refresh(); return ses.access_token; }
async function req(path, { method = 'GET', body, headers = {} } = {}) {
  const t = await token();
  const r = await fetch(C.url + path, { method, headers: { apikey: C.anonKey, Authorization: 'Bearer ' + t, 'Content-Type': 'application/json', ...headers }, body: body === undefined ? undefined : JSON.stringify(body) });
  if (!r.ok) throw new Error(await pesan(r));
  return r;
}
const rpc = async (n, a) => { const tx = await (await req('/rest/v1/rpc/' + n, { method: 'POST', body: a || {} })).text(); return tx ? JSON.parse(tx) : null; };
const select = async (tbl, q) => (await req('/rest/v1/' + tbl + '?' + q)).json();
const count = async (tbl, f) => { const r = await req('/rest/v1/' + tbl + '?select=id&' + (f || ''), { headers: { Prefer: 'count=exact', 'Range-Unit': 'items', Range: '0-0' } }); return +(r.headers.get('content-range') || '').split('/')[1] || 0; };
const signOut = async () => { try { if (ses) await fetch(C.url + '/auth/v1/logout', { method: 'POST', headers: { apikey: C.anonKey, Authorization: 'Bearer ' + ses.access_token } }); } catch { /* abaikan */ } simpanSes(null); };
const api = { aktif, user: () => ses && ses.user, signIn, signOut, rpc, select, count };
if (typeof module !== 'undefined') module.exports = api; else root.KasSB = api;
})(typeof window !== 'undefined' ? window : globalThis);

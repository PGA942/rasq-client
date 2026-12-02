// 生成物(tools/build-safari.mjs)。手で直さない。元は src/background.js と src/lib/*.js。
'use strict';
// ── src/lib/settings.js
const __m1 = (() => {
// 設定の既定値と、読み込んだ値の検め。設定は chrome.storage.local に置く(sync は使わない: 「このサイトでは止める」の
// 一覧はどのサイトを見ているかの手がかりになるので、Google のアカウントへ同期しない)。

const SNS_KINDS = ['misskey', 'mastodon', 'bluesky', 'x'];
const MODES = ['redirect', 'banner', 'off'];
const OPEN_IN = ['web', 'webClient', 'app'];
const DEFAULT_CENTRAL_URL = 'https://astell.rasq.jp';

const DEFAULTS = Object.freeze({
  enabled: true,
  /** アカウントのページを開いたとき: すぐ飛ばす。 */
  accountMode: 'redirect',
  /** 投稿を開いたときは元のページにボタンを出す。 */
  postMode: 'banner',
  /** 飛ばす先: Web のアカウントページ(`/@handle`)。アプリが無くても開け、ページの上から「アプリで開く」も選べる。 */
  openIn: 'web',
  kinds: Object.freeze({ misskey: true, mastodon: true, bluesky: true, x: true }),
  postOpenIn: 'app',
  centralUrl: DEFAULT_CENTRAL_URL,
  /** 飛ばさないサイト(ホスト名、小文字)。 */
  excludedHosts: Object.freeze([]),
});

const HOST = /^(?=.{1,253}$)(?:[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\.)*[a-z0-9-]{1,63}$/;

/** Central の URL として受けるか: https(手元の試験だけ http://localhost / 127.0.0.1 も)。末尾の / は落とす。 */
function normalizeCentralUrl(raw) {
  if (typeof raw !== 'string') return null;
  let u;
  try { u = new URL(raw.trim()); } catch { return null; }
  const local = u.hostname === 'localhost' || u.hostname === '127.0.0.1' || u.hostname === '[::1]';
  if (!(u.protocol === 'https:' || (u.protocol === 'http:' && local))) return null;
  if (u.username || u.password || u.search || u.hash) return null;
  return `${u.origin}${u.pathname.replace(/\/+$/, '')}`;
}

function normalizeHost(raw) {
  if (typeof raw !== 'string') return null;
  const h = raw.trim().toLowerCase().replace(/^https?:\/\//, '').replace(/\/.*$/, '');
  return HOST.test(h) ? h : null;
}

/** 保存されていた値(壊れているかもしれない)→ 使える設定。知らない値は既定に戻す。 */
function normalizeSettings(raw) {
  const r = raw && typeof raw === 'object' ? raw : {};
  const pick = (v, allowed, d) => (allowed.includes(v) ? v : d);
  const kinds = {};
  for (const k of SNS_KINDS) kinds[k] = typeof r.kinds?.[k] === 'boolean' ? r.kinds[k] : DEFAULTS.kinds[k];
  const hosts = Array.isArray(r.excludedHosts) ? [...new Set(r.excludedHosts.map(normalizeHost).filter(Boolean))].slice(0, 500) : [];
  return {
    enabled: typeof r.enabled === 'boolean' ? r.enabled : DEFAULTS.enabled,
    accountMode: pick(r.accountMode, MODES, DEFAULTS.accountMode),
    postMode: pick(r.postMode, MODES, DEFAULTS.postMode),
    openIn: pick(r.openIn, OPEN_IN, DEFAULTS.openIn),
    kinds,
    postOpenIn: pick(r.postOpenIn, ['webClient', 'app'], r.openIn === 'webClient' ? 'webClient' : DEFAULTS.postOpenIn),
    centralUrl: normalizeCentralUrl(r.centralUrl) ?? DEFAULTS.centralUrl,
    excludedHosts: hosts,
  };
}

/** 一部だけ変える(オプション画面から)。 */
function updateSettings(current, patch) {
  const c = normalizeSettings(current);
  const p = patch && typeof patch === 'object' ? patch : {};
  return normalizeSettings({ ...c, ...p, kinds: { ...c.kinds, ...(p.kinds ?? {}) } });
}

/** 対応表の中身の kind(misskey / mastodon / bluesky / x)を、その設定で飛ばしてよいか。 */
function kindEnabled(settings, kind) {
  return settings.kinds[kind] === true;
}

/** URL から分かる段階の種類(fedi は Misskey か Mastodon のどちらか)で、引く価値があるか。 */
function urlKindMaybeEnabled(settings, urlKind) {
  if (urlKind === 'fedi') return settings.kinds.misskey || settings.kinds.mastodon;
  return settings.kinds[urlKind] === true;
}

return { SNS_KINDS, MODES, OPEN_IN, DEFAULT_CENTRAL_URL, DEFAULTS, normalizeCentralUrl, normalizeHost, normalizeSettings, updateSettings, kindEnabled, urlKindMaybeEnabled };
})();
// ── src/lib/index-crypto.js
const __m3 = (() => {
// 対応表の 1 行の暗号(docs/SERVER_API.md の「対応表の 1 行」)。
//
// - 引くための値: lookup = SHA-256("rasq-redirect/v1/lookup\n" + cid) の先頭 16 バイト(16 進 32 桁)。
// - 中身の鍵:    key    = SHA-256("rasq-redirect/v1/key\n" + cid)(AES-256-GCM、AAD = lookup の 16 進)。
//
// cid を知っている人(= そのページを見ている人)だけが中身(RASQ のハンドル)を読める。対応表を丸ごと取っても、
// SNS のアカウントを 1 つずつ当ててみない限り、誰がどの RASQ アカウントかは分からない(`GET /accounts/by-sns` と
// 同じだけしか出さない)。暗号化(encryptEntry)はサーバーの参考実装と、テスト用の偽サーバーのためにここに置く。

const enc = new TextEncoder();
const dec = new TextDecoder();
const subtle = globalThis.crypto.subtle;

const LOOKUP_LABEL = 'rasq-redirect/v1/lookup\n';
const KEY_LABEL = 'rasq-redirect/v1/key\n';
const LOOKUP_HEX_LEN = 32;

function hex(buf) {
  return [...new Uint8Array(buf)].map((b) => b.toString(16).padStart(2, '0')).join('');
}

function b64url(bytes) {
  let s = '';
  for (const b of bytes) s += String.fromCharCode(b);
  return btoa(s).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
}

function fromB64url(s) {
  if (typeof s !== 'string' || !/^[A-Za-z0-9_-]*$/.test(s)) throw new Error('bad base64url');
  const pad = s.replace(/-/g, '+').replace(/_/g, '/') + '==='.slice((s.length + 3) % 4);
  const bin = atob(pad);
  const out = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) out[i] = bin.charCodeAt(i);
  return out;
}

/** cid → 引くための値(16 進 32 桁)。 */
async function lookupHash(cid) {
  const d = await subtle.digest('SHA-256', enc.encode(LOOKUP_LABEL + cid.normalize('NFC')));
  return hex(d).slice(0, LOOKUP_HEX_LEN);
}

async function entryKey(cid, usage) {
  const raw = await subtle.digest('SHA-256', enc.encode(KEY_LABEL + cid.normalize('NFC')));
  return subtle.importKey('raw', raw, { name: 'AES-GCM' }, false, [usage]);
}

/** サーバー側の参考実装: cid と中身 → `{ h, iv, ct }`。 */
async function encryptEntry(cid, payload) {
  const h = await lookupHash(cid);
  const iv = globalThis.crypto.getRandomValues(new Uint8Array(12));
  const key = await entryKey(cid, 'encrypt');
  const ct = await subtle.encrypt({ name: 'AES-GCM', iv, additionalData: enc.encode(h) }, key, enc.encode(JSON.stringify(payload)));
  return { h, iv: b64url(iv), ct: b64url(new Uint8Array(ct)) };
}

/** 1 行を cid で開く。鍵が合わない / 壊れている → null。 */
async function decryptEntry(cid, entry) {
  try {
    const key = await entryKey(cid, 'decrypt');
    const iv = fromB64url(entry.iv);
    if (iv.length !== 12) return null;
    const pt = await subtle.decrypt({ name: 'AES-GCM', iv, additionalData: enc.encode(entry.h) }, key, fromB64url(entry.ct));
    return JSON.parse(dec.decode(pt));
  } catch {
    return null;
  }
}

return { LOOKUP_LABEL, KEY_LABEL, LOOKUP_HEX_LEN, b64url, fromB64url, lookupHash, encryptEntry, decryptEntry };
})();
// ── src/lib/redirect-index.js
const __m2 = (() => {
// 対応表(SNS アカウント → RASQ のハンドル)を手元に持ち、引く。
//
// 2 つの持ち方(どちらにするかはサーバーが `GET /api/v1/redirect-index` の `mode` で決める。docs/SERVER_API.md):
// - full:   表を丸ごと取って手元に置く。閲覧のたびの通信は無い(取りに行くのは決まった間隔だけ)。
// - prefix: 表が大きくなったら、引くための値の**先頭 4 桁(16 進)**だけを送り、その桶の行を受け取って手元で照らす。
//           サーバーに分かるのは「65536 の桶のどれか」だけで、桶ごとに覚えておく(同じ桶は期限まで聞き直さない)。
//
// どちらでも、要求に Cookie・Referer・アカウントのトークンは付けない。

const { lookupHash, decryptEntry, LOOKUP_HEX_LEN } = __m3;

const INDEX_PATH = '/api/v1/redirect-index';
const META_KEY = 'redirectIndex.meta';
const ENTRIES_KEY = 'redirectIndex.entries';
const BUCKETS_KEY = 'redirectIndex.buckets';
const DEFAULT_TTL_SEC = 6 * 60 * 60;
const MAX_BUCKETS = 512;
const MIN_TTL_SEC = 5 * 60;
const MAX_TTL_SEC = 7 * 24 * 60 * 60;
const MAX_ENTRIES = 200_000;
const RETRY_AFTER_ERROR_MS = 10 * 60 * 1000;

const ENTRY_H = new RegExp(`^[0-9a-f]{${LOOKUP_HEX_LEN}}$`);
const RASQ_HANDLE = /^[A-Za-z0-9_.-]{1,64}$/;
const PAYLOAD_KINDS = new Set(['misskey', 'mastodon', 'bluesky', 'x']);

const clampTtl = (t) => (Number.isFinite(t) ? Math.min(MAX_TTL_SEC, Math.max(MIN_TTL_SEC, Math.floor(t))) : DEFAULT_TTL_SEC);

function validEntries(list) {
  if (!Array.isArray(list)) return [];
  const out = [];
  for (const e of list.slice(0, MAX_ENTRIES)) {
    if (e && typeof e.h === 'string' && ENTRY_H.test(e.h) && typeof e.iv === 'string' && typeof e.ct === 'string' && e.ct.length <= 4096) {
      out.push({ h: e.h, iv: e.iv, ct: e.ct });
    }
  }
  return out;
}

/** 中身(暗号を開いたもの)として受けるか。サーバーから来た値でも、行き先の URL に使う前に確かめる。 */
function validPayload(p) {
  return !!p && p.v === 1 && PAYLOAD_KINDS.has(p.kind) && typeof p.handle === 'string' && RASQ_HANDLE.test(p.handle);
}

class RedirectIndex {
  /**
   * @param {object} o
   * @param {{get(k:string):Promise<any>, set(k:string,v:any):Promise<void>, remove?(k:string):Promise<void>}} o.storage
   * @param {typeof fetch} [o.fetch]
   * @param {() => number} [o.now] ミリ秒
   * @param {() => string} o.centralUrl
   */
  constructor({ storage, fetch: fetchFn = globalThis.fetch?.bind(globalThis), now = () => Date.now(), centralUrl }) {
    this.storage = storage;
    this.fetch = fetchFn;
    this.now = now;
    this.centralUrl = centralUrl;
    this._syncing = null;
  }

  _url(path) {
    return `${this.centralUrl()}${path}`;
  }

  async _get(path, etag) {
    const headers = { accept: 'application/json' };
    if (etag) headers['if-none-match'] = etag;
    const controller = new AbortController();
    const deadline = setTimeout(() => controller.abort(), 5000);
    try {
      return await this.fetch(this._url(path), { method: 'GET', headers, credentials: 'omit', referrerPolicy: 'no-referrer', cache: 'no-store', signal: controller.signal });
    } finally {
      clearTimeout(deadline);
    }
  }

  async meta() {
    return (await this.storage.get(META_KEY)) ?? null;
  }

  /** 期限が来ていれば(または force)表を取り直す。同時に呼ばれても 1 回だけ取る。 */
  async sync({ force = false } = {}) {
    if (this._syncing) return this._syncing;
    this._syncing = (async () => {
      const meta = await this.meta();
      const central = this.centralUrl();
      const fresh = meta && meta.central === central && this.now() < meta.fetchedAt + meta.ttl * 1000;
      if (fresh && !force) return { status: 'fresh', mode: meta.mode };
      const sameServer = meta && meta.central === central;
      // 失敗した直後は聞き直さない(つながらない間、閲覧のたびに要求が出ないように)。
      if (!force && meta?.lastError && meta.errorCentral === central && this.now() < (meta.lastTriedAt ?? 0) + RETRY_AFTER_ERROR_MS) {
        return { status: 'error', error: meta.lastError };
      }
      let res;
      try {
        res = await this._get(INDEX_PATH, sameServer ? meta.etag : undefined);
      } catch (e) {
        await this.storage.set(META_KEY, { ...(meta ?? {}), lastError: String(e?.message ?? e), lastTriedAt: this.now(), errorCentral: central });
        return { status: 'error', error: String(e?.message ?? e) };
      }
      if (res.status === 304 && sameServer) {
        await this.storage.set(META_KEY, { ...meta, fetchedAt: this.now(), lastError: null });
        return { status: 'not-modified', mode: meta.mode };
      }
      if (!res.ok) {
        await this.storage.set(META_KEY, { ...(meta ?? {}), lastError: `HTTP ${res.status}`, lastTriedAt: this.now(), errorCentral: central });
        return { status: 'error', error: `HTTP ${res.status}` };
      }
      const j = await res.json();
      if (j?.v !== 1 || (j.mode !== 'full' && j.mode !== 'prefix')) {
        await this.storage.set(META_KEY, { ...(meta ?? {}), lastError: 'unknown index format', lastTriedAt: this.now(), errorCentral: central });
        return { status: 'error', error: 'unknown index format' };
      }
      const ttl = clampTtl(j.ttl);
      const base = { central, mode: j.mode, ttl, fetchedAt: this.now(), etag: res.headers.get('etag') ?? null, generatedAt: j.generatedAt ?? null, lastError: null };
      if (j.mode === 'full') {
        const entries = validEntries(j.entries);
        await this.storage.set(ENTRIES_KEY, entries);
        await this.storage.set(BUCKETS_KEY, {});
        await this.storage.set(META_KEY, { ...base, count: entries.length });
      } else {
        const prefixHex = Number.isInteger(j.prefixHex) && j.prefixHex >= 2 && j.prefixHex <= 6 ? j.prefixHex : 4;
        await this.storage.set(ENTRIES_KEY, []);
        if (!sameServer || meta.mode !== 'prefix' || meta.prefixHex !== prefixHex) await this.storage.set(BUCKETS_KEY, {});
        await this.storage.set(META_KEY, { ...base, prefixHex });
      }
      return { status: 'updated', mode: j.mode };
    })();
    try {
      return await this._syncing;
    } finally {
      this._syncing = null;
    }
  }

  async _bucket(prefix) {
    const buckets = (await this.storage.get(BUCKETS_KEY)) ?? {};
    const b = buckets[prefix];
    if (b && this.now() < b.fetchedAt + b.ttl * 1000) return b.entries;
    let res;
    try {
      res = await this._get(`${INDEX_PATH}/b/${prefix}`);
    } catch {
      return b?.entries ?? [];
    }
    if (!res.ok) return b?.entries ?? [];
    const j = await res.json();
    const entries = validEntries(j?.entries).filter((e) => e.h.startsWith(prefix));
    buckets[prefix] = { entries, fetchedAt: this.now(), ttl: clampTtl(j?.ttl) };
    const keys = Object.keys(buckets);
    if (keys.length > MAX_BUCKETS) {
      keys.sort((a, c) => buckets[a].fetchedAt - buckets[c].fetchedAt);
      for (const k of keys.slice(0, keys.length - MAX_BUCKETS)) delete buckets[k];
    }
    await this.storage.set(BUCKETS_KEY, buckets);
    return entries;
  }

  /** cid → `{ v, kind, handle, verified? }` / 無ければ null。 */
  async lookup(cid) {
    let meta = await this.meta();
    // 期限切れの表でもそのまま引く。取り直しは決まった間隔(アラーム)だけで行い、閲覧の時刻と結びつけない。
    // 表がまだ無い(入れた直後 / 接続先を変えた直後)ときだけ、ここで取りに行く(失敗が続けば間を空ける)。
    if (!meta || meta.central !== this.centralUrl() || !meta.mode) {
      await this.sync();
      meta = await this.meta();
      if (!meta?.mode || meta.central !== this.centralUrl()) return null;
    }
    const h = await lookupHash(cid);
    let candidates;
    if (meta.mode === 'full') {
      candidates = ((await this.storage.get(ENTRIES_KEY)) ?? []).filter((e) => e.h === h);
    } else {
      candidates = (await this._bucket(h.slice(0, meta.prefixHex))).filter((e) => e.h === h);
    }
    for (const e of candidates) {
      const p = await decryptEntry(cid, e);
      if (validPayload(p)) return p;
    }
    return null;
  }

  /** 手元の表と桶を消す(オプション画面の「手元の対応表を消す」)。 */
  async clear() {
    await this.storage.set(ENTRIES_KEY, []);
    await this.storage.set(BUCKETS_KEY, {});
    await this.storage.set(META_KEY, null);
  }
}

/** chrome.storage.local をこのクラスの storage の形に。 */
function chromeStorageAdapter(area) {
  return {
    async get(k) { return (await area.get(k))[k]; },
    async set(k, v) { await area.set({ [k]: v }); },
  };
}

/** テスト用の、メモリだけの storage。 */
function memoryStorage(init = {}) {
  const m = new Map(Object.entries(init));
  return {
    map: m,
    async get(k) { return m.has(k) ? structuredClone(m.get(k)) : undefined; },
    async set(k, v) { m.set(k, structuredClone(v)); },
  };
}

return { INDEX_PATH, META_KEY, ENTRIES_KEY, BUCKETS_KEY, DEFAULT_TTL_SEC, MAX_BUCKETS, RETRY_AFTER_ERROR_MS, validPayload, RedirectIndex, chromeStorageAdapter, memoryStorage };
})();
// ── src/lib/sns-url.js
const __m5 = (() => {
// 外部 SNS の URL → 「誰のページか」の正規形(canonical id, cid)。
//
// cid はサーバーの対応表(docs/SERVER_API.md)と同じ規則で作る。ここで作った cid は**サーバーへ送らない**
// (ハッシュにして手元の対応表を引くか、ハッシュの前方 4 桁だけを送る)。
//
// - Fediverse(Misskey 系・Mastodon など): `fedi:<user>@<host>`(どちらも小文字)。URL だけでは Misskey と
//   Mastodon を区別できないので、種類(kind)は対応表の中身(暗号文)から取る。
// - Bluesky: `bluesky:<handle か did>`(PDS のホストは URL に出ないので入れない)。
// - X: `x:<screen name>`。
//
// Account pages carry a lookup ID. Supported posts carry the validated RASQ open-link fragment.

const BLUESKY_HOSTS = new Set(['bsky.app', 'staging.bsky.app', 'main.bsky.dev']);
const X_HOSTS = new Set(['x.com', 'www.x.com', 'mobile.x.com', 'twitter.com', 'www.twitter.com', 'mobile.twitter.com']);

// `/@name` の形を SNS 以外にも使うサイト(Fediverse として引かない)。
const NON_FEDI_HOSTS = new Set([
  'youtube.com', 'www.youtube.com', 'm.youtube.com', 'music.youtube.com',
  'medium.com', 'www.medium.com',
  'tiktok.com', 'www.tiktok.com', 'm.tiktok.com',
  'github.com', 'gitlab.com', 'npmjs.com', 'www.npmjs.com',
  'figma.com', 'www.figma.com', 'vimeo.com', 'www.vimeo.com',
  'note.com', 'zenn.dev', 'qiita.com', 'substack.com',
  'google.com', 'www.google.com', 'maps.google.com',
  'threads.net', 'www.threads.net', 'threads.com', 'www.threads.com',
]);

// X のパスの 1 段目で、ユーザー名ではないもの。
const X_RESERVED = new Set([
  'home', 'explore', 'notifications', 'messages', 'settings', 'i', 'search', 'compose', 'login', 'logout', 'signup',
  'tos', 'privacy', 'hashtag', 'intent', 'share', 'jobs', 'about', 'download', 'account', 'help', 'lists', 'bookmarks',
  'communities', 'premium', 'verified', 'jp', 'en', 'oauth', 'search-advanced', 'topics', 'grok',
]);

const FEDI_USER = /^[A-Za-z0-9_](?:[A-Za-z0-9_.-]{0,62}[A-Za-z0-9_])?$/;
const DOMAIN = /^(?=.{1,253}$)(?:[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z0-9-]{2,63}$/;
const DIGITS = /^[0-9]{1,30}$/;
const ALNUM = /^[A-Za-z0-9]{1,64}$/;
const X_USER = /^[A-Za-z0-9_]{1,15}$/;
const BSKY_HANDLE = /^(?=.{3,253}$)(?:[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z0-9-]{2,63}$/;
const BSKY_DID = /^did:(?:plc:[a-z2-7]{24}|web:[a-z0-9.-]{3,253})$/;
const BSKY_RKEY = /^[A-Za-z0-9_~-]{1,64}$/;

function segments(u) {
  return u.pathname.split('/').filter((s) => s.length > 0).map((s) => {
    try { return decodeURIComponent(s); } catch { return s; }
  });
}

/** `@user` / `@user@domain` → `{ user, domain }`(domain は無ければ null)。形が違えば null。 */
function parseFediAcct(seg, pageHost) {
  if (!seg.startsWith('@')) return null;
  const parts = seg.slice(1).split('@');
  if (parts.length > 2) return null;
  const [user, domain] = parts;
  if (!FEDI_USER.test(user)) return null;
  const d = (domain ?? pageHost).toLowerCase();
  if (!DOMAIN.test(d)) return null;
  return { user: user.toLowerCase(), domain: d };
}

function fediCid(user, domain) {
  return `fedi:${user.toLowerCase()}@${domain.toLowerCase()}`;
}

/** URL 文字列 → 判定の結果(上のコメント)。 */
function parseSnsUrl(url) {
  let u;
  try { u = new URL(url); } catch { return null; }
  if (u.protocol !== 'https:' && u.protocol !== 'http:') return null;
  const host = u.hostname.toLowerCase();
  if (!host || u.username || u.password || u.port) return null;
  const segs = segments(u);

  if (BLUESKY_HOSTS.has(host)) return parseBluesky(segs, host);
  if (X_HOSTS.has(host)) return parseX(segs, host);
  if (NON_FEDI_HOSTS.has(host) || !DOMAIN.test(host)) return null;
  return parseFedi(segs, host);
}

function parseBluesky(segs, host) {
  if (segs[0] !== 'profile' || segs.length < 2) return null;
  const actor = segs[1].toLowerCase();
  if (!BSKY_HANDLE.test(actor) && !BSKY_DID.test(actor)) return null;
  const cid = `bluesky:${actor}`;
  if (segs.length === 2) return { kind: 'bluesky', cid, page: 'account', host };
  if (segs.length === 4 && segs[2] === 'post' && BSKY_RKEY.test(segs[3])) return { kind: 'bluesky', cid, page: 'post', host, fragment: `p/bluesky/bsky.app/${actor}/${segs[3]}` };
  return null;
}

function parseX(segs, host) {
  if (segs.length < 1) return null;
  const name = segs[0];
  if (!X_USER.test(name) || X_RESERVED.has(name.toLowerCase())) return null;
  const cid = `x:${name.toLowerCase()}`;
  if (segs.length === 1) return { kind: 'x', cid, page: 'account', host };
  if (segs.length === 3 && segs[1] === 'status' && DIGITS.test(segs[2])) return { kind: 'x', cid, page: 'post', host };
  return null;
}

function parseFedi(segs, host) {
  // Misskey: /@user, /@user@domain, /notes/<id>
  // Mastodon: /@user, /@user@domain, /@user/<id>, /@user@domain/<id>, /users/<user>, /users/<user>/statuses/<id>
  if (segs.length >= 1 && segs[0].startsWith('@')) {
    const acct = parseFediAcct(segs[0], host);
    if (!acct) return null;
    const cid = fediCid(acct.user, acct.domain);
    if (segs.length === 1 || (segs.length === 2 && segs[1] === 'overview')) return { kind: 'fedi', cid, page: 'account', host };
    if (segs.length === 2 && DIGITS.test(segs[1])) return { kind: 'mastodon', cid, page: 'post', host, fragment: `p/mastodon/${host}/${segs[1]}/${segs[0].slice(1)}` };
    return null;
  }
  if (segs[0] === 'users' && segs.length >= 2 && FEDI_USER.test(segs[1])) {
    const cid = fediCid(segs[1], host);
    if (segs.length === 2) return { kind: 'fedi', cid, page: 'account', host };
    if (segs.length === 4 && segs[2] === 'statuses' && DIGITS.test(segs[3])) return { kind: 'mastodon', cid, page: 'post', host, fragment: `p/mastodon/${host}/${segs[3]}/${segs[1]}` };
    return null;
  }
  if (segs.length === 2 && segs[0] === 'notes' && ALNUM.test(segs[1])) {
    return { kind: 'misskey', page: 'post', host, fragment: `p/misskey/${host}/${segs[1]}` };
  }
  return null;
}

return { BLUESKY_HOSTS, X_HOSTS, NON_FEDI_HOSTS, parseFediAcct, fediCid, parseSnsUrl };
})();
// ── src/lib/decide.js
const __m4 = (() => {
// 開いた URL → どうするか(飛ばす / 帯を出す / 何もしない)。chrome.* には触れない(テストできるように)。

const { parseSnsUrl } = __m5;
const { kindEnabled, urlKindMaybeEnabled } = __m1;

const RASQ_HANDLE = /^[A-Za-z0-9_.-]{1,64}$/;

/**
 * RASQ 側の行き先(rasq-central の Web のページ / rasq-client のルート)。
 * - web:       `<central>/@<handle>`(Central の公開アカウントページ。上部に「Web クライアントで開く」「アプリで開く」)
 * - webClient: `<central>/app/rasq/<handle>`(Flutter Web のクライアントの中のアカウントページ、`Routes.rasqAccount`)
 * - app:       `rasq://account/<handle>`(アプリのディープリンク、rasq-client lib/app/rasq_links.dart)
 */
function rasqTarget(centralUrl, handle, openIn) {
  if (!RASQ_HANDLE.test(handle)) return null;
  const h = encodeURIComponent(handle);
  const origin = new URL(centralUrl).origin;
  switch (openIn) {
    case 'app': return `rasq://account/${h}`;
    case 'webClient': return `${origin}/app/rasq/${h}`;
    default: return `${origin}/@${h}`;
  }
}

/** タブごとに「元のページへ戻ったら飛ばさない」URL(戻るボタンでの行き来の輪を作らない)。比べるときは # を落とす。 */
function bypassKey(url) {
  try {
    const u = new URL(url);
    u.hash = '';
    return u.toString();
  } catch {
    return url;
  }
}

/**
 * @param {string} url 開いた URL
 * @param {object} o
 * @param {ReturnType<import('./settings.js').normalizeSettings>} o.settings
 * @param {(cid:string) => Promise<{kind:string, handle:string}|null>} o.lookup
 * @param {Set<string>|string[]} [o.bypass] このタブで飛ばさない URL(bypassKey の形)
 * @returns {Promise<{action:'none', reason:string} | {action:'redirect'|'banner', target:string, kind:string, handle:string, page:string}>}
 */
async function decide(url, { settings, lookup, bypass = [], detectFamily }) {
  const none = (reason) => ({ action: 'none', reason });
  if (!settings.enabled) return none('disabled');
  const parsed = parseSnsUrl(url);
  if (!parsed) return none('not-sns');
  let centralHost;
  try { centralHost = new URL(settings.centralUrl).hostname.toLowerCase(); } catch { return none('bad-central'); }
  if (parsed.host === centralHost) return none('rasq');
  if (settings.excludedHosts.includes(parsed.host)) return none('excluded-host');
  if (!urlKindMaybeEnabled(settings, parsed.kind)) return none('kind-off');
  const mode = parsed.page === 'post' ? settings.postMode : settings.accountMode;
  if (mode === 'off') return none('mode-off'); // 引きもしない
  const bypassed = bypass instanceof Set ? bypass.has(bypassKey(url)) : bypass.includes(bypassKey(url));

  const action = mode === 'redirect' && !bypassed ? 'redirect' : 'banner';
  if (parsed.page === 'post') {
    if (!parsed.fragment || new URL(url).protocol !== 'https:' || !/\.(?:[a-z]{2,63}|xn--[a-z0-9-]{2,59})$/.test(parsed.host)) return none('unsupported-post');
    const base = settings.postOpenIn === 'webClient'
      ? `${settings.centralUrl}/app/open` : 'rasq://open';
    return { action, target: `${base}#${parsed.fragment}`, kind: parsed.kind, page: 'post' };
  }
  let hit;
  try { hit = await lookup(parsed.cid); } catch { /* linked profiles may be offline */ }
  if (!hit) {
    if (new URL(url).protocol !== 'https:') return none('not-registered');
    let family = parsed.kind;
    let fragment;
    if (family === 'bluesky') {
      fragment = `u/bluesky/bsky.app/${parsed.cid.slice('bluesky:'.length)}`;
    } else if (family === 'fedi' && detectFamily) {
      const knownFamily = {'misskey.io':'misskey', 'mastodon.social':'mastodon'}[parsed.host];
      family = knownFamily ?? await detectFamily();
      if (family !== 'misskey' && family !== 'mastodon') return none('unidentified-profile');
      const [name, host] = parsed.cid.slice('fedi:'.length).split('@');
      if (!/\.(?:[a-z]{2,63}|xn--[a-z0-9-]{2,59})$/.test(host)) return none('unidentified-profile');
      fragment = `u/${family}/${host}/${name}`;
    } else {
      return none('not-registered');
    }
    if (!kindEnabled(settings, family)) return none('kind-off');
    // There is no Central public account page for an unlinked SNS account.
    const base = settings.openIn === 'webClient' ? `${settings.centralUrl}/app/open` : 'rasq://open';
    return { action, target: `${base}#${fragment}`, kind: family, page: 'snsProfile' };
  }
  // URL から Misskey / Mastodon は分からないので、対応表の中身の kind で切り替えを見る。
  if (!kindEnabled(settings, hit.kind)) return none('kind-off');
  if (parsed.kind === 'fedi' && hit.kind !== 'misskey' && hit.kind !== 'mastodon') return none('kind-mismatch');
  if (parsed.kind !== 'fedi' && hit.kind !== parsed.kind) return none('kind-mismatch');
  const target = rasqTarget(settings.centralUrl, hit.handle, settings.openIn);
  if (!target) return none('bad-handle');
  return { action, target, kind: hit.kind, handle: hit.handle, page: parsed.page };
}

return { rasqTarget, bypassKey, decide };
})();
// ── src/content/banner.js
const __m6 = (() => {
// ページ上部の「RASQ で開く」の帯。chrome.scripting.executeScript({ func: showRasqBanner, args: [opts] }) で
// そのタブに差し込む(関数ごと送られるので、外の変数は使わない)。ページの CSS と混ざらないよう Shadow DOM に置く。

function showRasqBanner(opts) {
  const ID = 'rasq-redirect-banner-host';
  const previous = document.getElementById(ID);
  previous?.dispatchEvent(new Event('rasq-banner-dispose'));
  previous?.remove();
  if (opts.remove) return;
  const host = document.createElement('div');
  host.id = ID;
  host.style.cssText = 'all:initial;position:fixed;top:0;left:0;right:0;z-index:2147483647;';
  const root = host.attachShadow({ mode: 'closed' });
  const style = document.createElement('style');
  style.textContent = `
    .bar{display:flex;align-items:center;flex-wrap:wrap;gap:6px 8px;padding:8px 12px;font:14px/1.4 system-ui,-apple-system,"Hiragino Sans","Noto Sans JP",sans-serif;
      background:#fff;color:#1e4c7c;border-bottom:1px solid #adc5fa;box-shadow:0 2px 6px rgba(0,0,0,.12)}
    .msg{flex:1;min-width:0;overflow:hidden;text-overflow:ellipsis;white-space:nowrap}
    a.open{display:inline-flex;align-items:center;gap:6px;background:#3274b5;color:#fff;text-decoration:none;border-radius:999px;padding:6px 14px;font-weight:700;white-space:nowrap}
    a.open:hover{background:#1e4c7c}
    .brand-icon{width:20px;height:20px;flex:none}
    button{background:none;border:0;color:inherit;cursor:pointer;font:inherit;padding:6px 8px;border-radius:6px;white-space:nowrap}
    button:hover{background:rgba(0,0,0,.06)}
    @media (prefers-color-scheme: dark){.bar{background:#0e0e10;color:#f2f2f7;border-color:#3274b5}a.open{background:#02effd;color:#1e4c7c}a.open:hover{background:#adc5fa}button:hover{background:rgba(255,255,255,.08)}}
  `;
  const bar = document.createElement('div');
  bar.className = 'bar';
  bar.setAttribute('role', 'region');
  bar.setAttribute('aria-label', opts.text.region);
  const msg = document.createElement('span');
  msg.className = 'msg';
  msg.textContent = opts.text.message;
  const open = document.createElement('a');
  open.className = 'open';
  open.href = opts.target;
  open.rel = 'noopener noreferrer';
  open.referrerPolicy = 'no-referrer';
  const icon = document.createElement('canvas');
  icon.className = 'brand-icon';
  icon.width = icon.height = 32;
  icon.setAttribute('aria-hidden', 'true');
  // packages/rasq_design/assets/brand/rasq_icon.png resized to 32 px.
  const iconPng = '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';
  const iconBytes = Uint8Array.from(atob(iconPng), (byte) => byte.charCodeAt(0));
  // Decode the packaged brand mark without loading an image from the page.
  createImageBitmap(new Blob([iconBytes], { type: 'image/png' })).then((bitmap) => {
    icon.getContext('2d')?.drawImage(bitmap, 0, 0, 32, 32);
    bitmap.close();
  }).catch(() => { icon.hidden = true; });
  open.append(icon, document.createTextNode(opts.text.open));
  const never = document.createElement('button');
  never.type = 'button';
  never.textContent = opts.text.neverHere;
  never.addEventListener('click', () => {
    try { chrome.runtime.sendMessage({ type: 'excludeHost' }); } catch { /* 拡張が更新された直後など */ }
    dispose();
  });
  const close = document.createElement('button');
  close.type = 'button';
  close.textContent = '×';
  close.setAttribute('aria-label', opts.text.close);
  close.addEventListener('click', dispose);
  bar.append(msg, open, never, close);
  root.append(style, bar);
  const page = document.documentElement;
  const reservedProperties = [];
  function reserveProperty(element, name, value) {
    reservedProperties.push({
      element,
      name,
      original: element.style.getPropertyValue(name),
      priority: element.style.getPropertyPriority(name),
      value,
      applied: '',
    });
  }
  function addInset(element, name, original) {
    const base = !original || original === 'auto' ? '0px' : original;
    reserveProperty(element, name, (height) => `calc(${base} + ${height}px)`);
  }
  const computed = getComputedStyle(page);
  for (const name of ['padding-top', 'scroll-padding-top']) {
    addInset(page, name, computed.getPropertyValue(name));
  }
  // App shells and headers fixed against the top of the viewport do not move with page padding.
  const viewportHeight = CSS.supports('height', '100dvh') ? '100dvh' : '100vh';
  const pinned = new Set();
  for (const ratio of [0.15, 0.5, 0.85]) {
    for (const element of document.elementsFromPoint(innerWidth * ratio, 1)) {
      for (let node = element; node && node !== page && !pinned.has(node); node = node.parentElement) {
        const css = getComputedStyle(node);
        if (css.position !== 'fixed' || css.top === 'auto' || node.offsetParent != null) continue;
        const rect = node.getBoundingClientRect();
        if (Math.abs(rect.top) > 1) continue;
        pinned.add(node);
        addInset(node, 'top', css.top);
        if (rect.bottom >= innerHeight - 1) {
          const max = css.maxHeight;
          reserveProperty(node, 'max-height', (height) => {
            const remaining = `calc(${viewportHeight} - ${height}px)`;
            return max === 'none' ? remaining : `min(${max}, ${remaining})`;
          });
        }
      }
    }
  }
  function reserveSpace() {
    const height = Math.ceil(bar.getBoundingClientRect().height);
    for (const entry of reservedProperties) {
      if (entry.applied && entry.element.style.getPropertyValue(entry.name) !== entry.applied) continue;
      entry.element.style.setProperty(entry.name, entry.value(height), 'important');
      entry.applied = entry.element.style.getPropertyValue(entry.name);
    }
  }
  const size = new ResizeObserver(reserveSpace);
  const removal = new MutationObserver(() => {
    if (!host.isConnected) dispose();
  });
  function dispose() {
    size.disconnect();
    removal.disconnect();
    for (const { element, name, original, priority, applied } of reservedProperties) {
      if (element.style.getPropertyValue(name) !== applied) continue;
      if (original) element.style.setProperty(name, original, priority);
      else element.style.removeProperty(name);
    }
    host.remove();
  }
  host.addEventListener('rasq-banner-dispose', dispose, { once: true });
  page.append(host);
  reserveSpace();
  size.observe(bar);
  removal.observe(page, { childList: true });
}

return { showRasqBanner };
})();
// ── src/background.js
const __m0 = (() => {
// サービスワーカー: 開いたページを見て、RASQ へ飛ばす / 帯を出す。
//
// 閲覧中の URL はどこにも送らない。手元で SNS のアカウントの正規形(cid)にして、手元の対応表を引く
// (表が大きいときだけ、ハッシュの先頭 4 桁を送る。src/lib/redirect-index.js)。

const { normalizeSettings, updateSettings, normalizeHost } = __m1;
const { RedirectIndex, chromeStorageAdapter } = __m2;
const { decide, bypassKey } = __m4;
const { showRasqBanner } = __m6;
const { parseSnsUrl } = __m5;

const SETTINGS_KEY = 'settings';
const ALARM = 'redirect-index-sync';
const BADGE_COLOR = '#3274B5';
const safari = chrome.runtime.getManifest().permissions.includes('nativeMessaging');

async function getSafariHosts() {
  if (!safari) return null;
  try {
    const response = await browser.runtime.sendNativeMessage('rasq', { type: 'getHosts' });
    return Array.isArray(response?.hosts)
      ? [...new Set(response.hosts.filter(host => typeof host === 'string' && normalizeHost(host) === host))].sort()
      : [];
  } catch {
    return [];
  }
}

async function canAccessSnsPage(url) {
  if (!safari) return true;
  const page = parseSnsUrl(url);
  if (!page || !url.startsWith('https://')) return false;
  if (!(await getSafariHosts()).includes(page.host)) return false;
  return hasSitePermission(page.host);
}

function hasSitePermission(host) {
  return chrome.permissions.contains({ origins: [`https://${host}/*`] }).catch(() => false);
}

let settingsCache = null;

async function getSettings() {
  if (!settingsCache) settingsCache = normalizeSettings((await chrome.storage.local.get(SETTINGS_KEY))[SETTINGS_KEY]);
  return settingsCache;
}

async function saveSettings(next) {
  const saved = normalizeSettings(next);
  await chrome.storage.local.set({ [SETTINGS_KEY]: saved });
  settingsCache = saved;
  return settingsCache;
}

let pendingWrite = Promise.resolve();
function patchSettings(patch) {
  const write = pendingWrite.then(async () => saveSettings(updateSettings(await getSettings(), patch)));
  pendingWrite = write.catch(() => {});
  return write;
}

chrome.storage.onChanged.addListener((changes, area) => {
  if (area === 'local' && changes[SETTINGS_KEY]) settingsCache = normalizeSettings(changes[SETTINGS_KEY].newValue);
});

const index = new RedirectIndex({
  storage: chromeStorageAdapter(chrome.storage.local),
  centralUrl: () => (settingsCache ?? normalizeSettings(null)).centralUrl,
});

// ── タブごとの状態(chrome.storage.session: ブラウザを閉じれば消える。サービスワーカーが止まっても残る)──
const tabKey = (tabId) => `tab.${tabId}`;
const bypassStoreKey = (tabId) => `bypass.${tabId}`;

// Older Safari versions have no storage.session. Keep navigation data ephemeral.
const volatileTabs = new Map();
const tabStorage = chrome.storage.session ?? {
  async get(key) { return { [key]: volatileTabs.get(key) }; },
  async set(values) { for (const [key, value] of Object.entries(values)) volatileTabs.set(key, value); },
  async remove(keys) { for (const key of [].concat(keys)) volatileTabs.delete(key); },
};

async function getBypass(tabId) {
  return (await tabStorage.get(bypassStoreKey(tabId)))[bypassStoreKey(tabId)] ?? [];
}

async function addBypass(tabId, url) {
  const list = await getBypass(tabId);
  const k = bypassKey(url);
  if (!list.includes(k)) list.push(k);
  await tabStorage.set({ [bypassStoreKey(tabId)]: list.slice(-50) });
}

async function setTabState(tabId, state) {
  if (state) await tabStorage.set({ [tabKey(tabId)]: state });
  else await tabStorage.remove(tabKey(tabId));
  try {
    await chrome.action.setBadgeText({ tabId, text: state ? 'R' : '' });
    if (state) await chrome.action.setBadgeBackgroundColor({ tabId, color: BADGE_COLOR });
  } catch { /* タブが閉じた */ }
}

async function getTabState(tabId) {
  return (await tabStorage.get(tabKey(tabId)))[tabKey(tabId)] ?? null;
}

chrome.tabs.onRemoved.addListener((tabId) => {
  tabStorage.remove([tabKey(tabId), bypassStoreKey(tabId)]).catch(() => {});
  navSeq.delete(tabId);
  lastTabUrl.delete(tabId);
});

// ── 帯 ──
function bannerText(state) {
  const m = (k, s) => chrome.i18n.getMessage(k, s) || k;
  return { region: m('bannerRegion'), message: state.page === 'post' ? m('postMatch') : state.page === 'snsProfile' ? m('snsProfileMatch') : m('bannerMessage', [state.handle]), open: m('bannerOpen'), neverHere: m('bannerNeverHere'), close: m('bannerClose') };
}

async function injectBanner(tabId, state) {
  // Safari enforces the current site's permission when executing the script.
  if (!(await canAccessSnsPage(state.url))) return false;
  try {
    await chrome.scripting.executeScript({ target: { tabId }, func: showRasqBanner, args: [{ target: state.target, text: bannerText(state) }] });
    return true;
  } catch {
    return false;
  }
}

// A banner can survive SPA navigation. Only remove it from its original site,
// and never run a cleanup script if Safari would have to ask for access.
async function removeBanner(tabId, currentUrl, originalUrl) {
  if (safari) {
    const original = new URL(originalUrl);
    if (new URL(currentUrl).origin !== original.origin || !(await hasSitePermission(original.hostname))) return;
  }
  await chrome.scripting.executeScript({ target: { tabId }, func: showRasqBanner, args: [{ remove: true }] }).catch(() => {});
}

// ── ページの移動 ──
const navSeq = new Map();
const lastTabUrl = new Map();

// Identify a federated profile from the actual page. A /@name path alone
// also occurs on unrelated sites. No request to another server is needed.
async function pageFamily(tabId, url) {
  try {
    const [frame] = await chrome.scripting.executeScript({
      target: {tabId},
      func: (expected) => {
        const url = new URL(expected);
        if (location.origin !== url.origin || location.pathname !== url.pathname) return null;
        const product = ['application-name', 'generator'].map(name =>
          document.querySelector(`meta[name="${name}"]`)?.content ?? '').join(' ');
        if (/misskey|sharkey|firefish|cherrypick|iceshrimp/i.test(product)) return 'misskey';
        if (/mastodon/i.test(product) || (document.querySelector('link[rel="alternate"][type="application/activity+json"]') &&
            document.querySelector('#initial-state, meta[property="og:site_name"][content*="mastodon" i]'))) return 'mastodon';
        return null;
      },
      args: [url],
    });
    return frame?.result;
  } catch { return null; }
}

async function onNavigate(tabId, url, kind) {
  lastTabUrl.set(tabId, url);
  const seq = (navSeq.get(tabId) ?? 0) + 1;
  navSeq.set(tabId, seq);
  const settings = await getSettings();
  let result;
  try {
    result = await canAccessSnsPage(url)
      ? await decide(url, { settings, lookup: (cid) => index.lookup(cid), bypass: await getBypass(tabId), detectFamily: () => pageFamily(tabId, url) })
      : { action: 'none' };
  } catch {
    result = { action: 'none', reason: 'error' };
  }
  if (navSeq.get(tabId) !== seq) return; // 決めている間に別のページへ移った
  if (result.action === 'none') {
    const previous = await getTabState(tabId);
    await setTabState(tabId, null);
    if (previous) await removeBanner(tabId, url, previous.url);
    return;
  }
  const state = { url, target: result.target, handle: result.handle ?? null, kind: result.kind, page: result.page };
  if (result.action === 'redirect' && kind !== 'popup') {
    await addBypass(tabId, url); // 戻るボタンで戻ってきたら、飛ばさずに帯だけ
    if (!result.target.startsWith('rasq:')) {
      await setTabState(tabId, null);
      await chrome.tabs.update(tabId, { url: result.target });
      return;
    }
    // iOS can require a user gesture for custom schemes. Keep the direct
    // link on the source page even when automatic opening is declined.
    await setTabState(tabId, state);
    await chrome.tabs.update(tabId, { url: result.target }).catch(() => {});

  } else {
    await setTabState(tabId, state);
  }
  if (kind === 'spa') {
    await injectBanner(tabId, state);
  } else {
    const tab = await chrome.tabs.get(tabId).catch(() => null);
    if (tab?.status === 'complete') await injectBanner(tabId, state); // 読み込みが先に終わっていた
  }
}

// (返す Promise は Chrome では使われない。テストで終わりを待つため)
if (chrome.webNavigation.onHistoryStateUpdated?.addListener) {
  chrome.webNavigation.onBeforeNavigate.addListener((d) => d.frameId === 0 && onNavigate(d.tabId, d.url, 'load').catch(() => {}));
  chrome.webNavigation.onHistoryStateUpdated.addListener((d) => d.frameId === 0 && onNavigate(d.tabId, d.url, 'spa').catch(() => {}));
} else {
  // Safari reports top-level URL changes (including pushState) through tabs.
  chrome.tabs.onUpdated.addListener((id, change) => {
    if (change.url) return onNavigate(id, change.url, 'load').catch(() => {});
  });
}

chrome.webNavigation.onCompleted.addListener(async (d) => {
  if (d.frameId !== 0) return;
  // Safari can omit change.url until the user grants site access. A completed
  // top-level load also wakes a freshly restarted worker.
  if (!chrome.webNavigation.onHistoryStateUpdated && lastTabUrl.get(d.tabId) !== d.url) {
    await onNavigate(d.tabId, d.url, 'load');
    return;
  }
  const state = await getTabState(d.tabId);
  if (state && bypassKey(state.url) === bypassKey(d.url)) await injectBanner(d.tabId, state);
  else if (!state && lastTabUrl.get(d.tabId) === d.url) await onNavigate(d.tabId, d.url, 'load');
});

// ── ポップアップ / オプション画面 / 帯 からの用事 ──
chrome.runtime.onMessage.addListener((msg, sender, reply) => {
  if (sender.id !== chrome.runtime.id) return false;
  handleMessage(msg, sender).then(reply, (e) => reply({ ok: false, error: String(e?.message ?? e) }));
  return true;
});

async function handleMessage(msg, sender) {
  switch (msg?.type) {
    case 'inspectTab': {
      const tab = await chrome.tabs.get(msg.tabId).catch(() => null);
      const url = tab?.url ?? (!sender.tab && typeof msg.url === 'string' ? msg.url : null);
      if (url) await onNavigate(msg.tabId, url, 'popup');
      return { ok: true, state: url ? await getTabState(msg.tabId) : null, settings: await getSettings() };
    }
    case 'getSettings':
      return { ok: true, settings: await getSettings(), safariHosts: await getSafariHosts() };
    case 'getTabState':
      return { ok: true, state: await getTabState(msg.tabId), settings: await getSettings() };
    case 'openInRasq': {
      const state = await getTabState(msg.tabId);
      if (!state || !(await canAccessSnsPage(state.url))) return { ok: false };
      await addBypass(msg.tabId, state.url);
      await chrome.tabs.update(msg.tabId, { url: state.target });
      return { ok: true };
    }
    case 'excludeHost': {
      // 帯から: 送ってきたタブのホスト(メッセージの中身は信じない)。ポップアップから: msg.host。
      const host = normalizeHost(sender.tab?.url ? new URL(sender.tab.url).hostname : msg.host);
      if (!host) return { ok: false };
      const s = await getSettings();
      await saveSettings(updateSettings(s, { excludedHosts: [...s.excludedHosts, host] }));
      if (sender.tab?.id != null) await setTabState(sender.tab.id, null);
      if (msg.tabId != null) {
        const state = await getTabState(msg.tabId);
        await setTabState(msg.tabId, null);
        if (safari && state) {
          const tab = await chrome.tabs.get(msg.tabId).catch(() => null);
          if (tab?.url) await removeBanner(msg.tabId, tab.url, state.url);
        } else if (!safari) {
          await removeBanner(msg.tabId);
        }
      }
      return { ok: true, host };
    }
    case 'setSettings':
      return { ok: true, settings: await patchSettings(msg.patch) };
    case 'syncNow':
      return { ok: true, result: await index.sync({ force: true }), meta: await index.meta() };
    case 'indexStatus':
      return { ok: true, meta: await index.meta() };
    case 'clearIndex':
      await index.clear();
      return { ok: true };
    default:
      return { ok: false, error: 'unknown message' };
  }
}

// ── 対応表の取り直し(閲覧とは関係なく、決まった間隔で)──
chrome.alarms.onAlarm.addListener((a) => {
  if (a.name === ALARM) getSettings().then(() => index.sync()).catch(() => {});
});

chrome.runtime.onInstalled.addListener(async (details) => {
  await saveSettings(await getSettings());
  await chrome.alarms.create(ALARM, { periodInMinutes: 60, delayInMinutes: 1 });
  index.sync().catch(() => {});
  if (!safari && details.reason === 'install') chrome.runtime.openOptionsPage();
});

chrome.runtime.onStartup.addListener(async () => {
  await getSettings();
  if (!(await chrome.alarms.get(ALARM))) await chrome.alarms.create(ALARM, { periodInMinutes: 60, delayInMinutes: 1 });
  index.sync().catch(() => {});
});

return {  };
})();

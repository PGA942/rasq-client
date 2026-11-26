// 対応表(SNS アカウント → RASQ のハンドル)を手元に持ち、引く。
//
// 2 つの持ち方(どちらにするかはサーバーが `GET /api/v1/redirect-index` の `mode` で決める。docs/SERVER_API.md):
// - full:   表を丸ごと取って手元に置く。閲覧のたびの通信は無い(取りに行くのは決まった間隔だけ)。
// - prefix: 表が大きくなったら、引くための値の**先頭 4 桁(16 進)**だけを送り、その桶の行を受け取って手元で照らす。
//           サーバーに分かるのは「65536 の桶のどれか」だけで、桶ごとに覚えておく(同じ桶は期限まで聞き直さない)。
//
// どちらでも、要求に Cookie・Referer・アカウントのトークンは付けない。

import { lookupHash, decryptEntry, LOOKUP_HEX_LEN } from './index-crypto.js';

export const INDEX_PATH = '/api/v1/redirect-index';
export const META_KEY = 'redirectIndex.meta';
export const ENTRIES_KEY = 'redirectIndex.entries';
export const BUCKETS_KEY = 'redirectIndex.buckets';
export const DEFAULT_TTL_SEC = 6 * 60 * 60;
export const MAX_BUCKETS = 512;
const MIN_TTL_SEC = 5 * 60;
const MAX_TTL_SEC = 7 * 24 * 60 * 60;
const MAX_ENTRIES = 200_000;
export const RETRY_AFTER_ERROR_MS = 10 * 60 * 1000;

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
export function validPayload(p) {
  return !!p && p.v === 1 && PAYLOAD_KINDS.has(p.kind) && typeof p.handle === 'string' && RASQ_HANDLE.test(p.handle);
}

export class RedirectIndex {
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
export function chromeStorageAdapter(area) {
  return {
    async get(k) { return (await area.get(k))[k]; },
    async set(k, v) { await area.set({ [k]: v }); },
  };
}

/** テスト用の、メモリだけの storage。 */
export function memoryStorage(init = {}) {
  const m = new Map(Object.entries(init));
  return {
    map: m,
    async get(k) { return m.has(k) ? structuredClone(m.get(k)) : undefined; },
    async set(k, v) { m.set(k, structuredClone(v)); },
  };
}

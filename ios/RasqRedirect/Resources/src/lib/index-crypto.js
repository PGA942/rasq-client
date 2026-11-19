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

export const LOOKUP_LABEL = 'rasq-redirect/v1/lookup\n';
export const KEY_LABEL = 'rasq-redirect/v1/key\n';
export const LOOKUP_HEX_LEN = 32;

function hex(buf) {
  return [...new Uint8Array(buf)].map((b) => b.toString(16).padStart(2, '0')).join('');
}

export function b64url(bytes) {
  let s = '';
  for (const b of bytes) s += String.fromCharCode(b);
  return btoa(s).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
}

export function fromB64url(s) {
  if (typeof s !== 'string' || !/^[A-Za-z0-9_-]*$/.test(s)) throw new Error('bad base64url');
  const pad = s.replace(/-/g, '+').replace(/_/g, '/') + '==='.slice((s.length + 3) % 4);
  const bin = atob(pad);
  const out = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) out[i] = bin.charCodeAt(i);
  return out;
}

/** cid → 引くための値(16 進 32 桁)。 */
export async function lookupHash(cid) {
  const d = await subtle.digest('SHA-256', enc.encode(LOOKUP_LABEL + cid.normalize('NFC')));
  return hex(d).slice(0, LOOKUP_HEX_LEN);
}

async function entryKey(cid, usage) {
  const raw = await subtle.digest('SHA-256', enc.encode(KEY_LABEL + cid.normalize('NFC')));
  return subtle.importKey('raw', raw, { name: 'AES-GCM' }, false, [usage]);
}

/** サーバー側の参考実装: cid と中身 → `{ h, iv, ct }`。 */
export async function encryptEntry(cid, payload) {
  const h = await lookupHash(cid);
  const iv = globalThis.crypto.getRandomValues(new Uint8Array(12));
  const key = await entryKey(cid, 'encrypt');
  const ct = await subtle.encrypt({ name: 'AES-GCM', iv, additionalData: enc.encode(h) }, key, enc.encode(JSON.stringify(payload)));
  return { h, iv: b64url(iv), ct: b64url(new Uint8Array(ct)) };
}

/** 1 行を cid で開く。鍵が合わない / 壊れている → null。 */
export async function decryptEntry(cid, entry) {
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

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
// 返り値: `{ kind, cid, page, host }` / Misskey のノート(作者が URL に無い)は `{ kind: 'fedi', page: 'post',
// host, misskeyNoteId }`(cid は無い。作者は呼び出し側がその SNS の公開 API で引く)/ 当たらなければ null。

export const BLUESKY_HOSTS = new Set(['bsky.app', 'staging.bsky.app', 'main.bsky.dev']);
export const X_HOSTS = new Set(['x.com', 'www.x.com', 'mobile.x.com', 'twitter.com', 'www.twitter.com', 'mobile.twitter.com']);

// `/@name` の形を SNS 以外にも使うサイト(Fediverse として引かない)。
export const NON_FEDI_HOSTS = new Set([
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
const ALNUM = /^[A-Za-z0-9]{1,40}$/;
const X_USER = /^[A-Za-z0-9_]{1,15}$/;
const BSKY_HANDLE = /^(?=.{3,253}$)(?:[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z0-9-]{2,63}$/;
const BSKY_DID = /^did:(?:plc:[a-z2-7]{24}|web:[a-z0-9.:-]{3,253})$/;
const BSKY_RKEY = /^[A-Za-z0-9._:~-]{1,512}$/;

function segments(u) {
  return u.pathname.split('/').filter((s) => s.length > 0).map((s) => {
    try { return decodeURIComponent(s); } catch { return s; }
  });
}

/** `@user` / `@user@domain` → `{ user, domain }`(domain は無ければ null)。形が違えば null。 */
export function parseFediAcct(seg, pageHost) {
  if (!seg.startsWith('@')) return null;
  const parts = seg.slice(1).split('@');
  if (parts.length > 2) return null;
  const [user, domain] = parts;
  if (!FEDI_USER.test(user)) return null;
  const d = (domain ?? pageHost).toLowerCase();
  if (!DOMAIN.test(d)) return null;
  return { user: user.toLowerCase(), domain: d };
}

export function fediCid(user, domain) {
  return `fedi:${user.toLowerCase()}@${domain.toLowerCase()}`;
}

/** URL 文字列 → 判定の結果(上のコメント)。 */
export function parseSnsUrl(url) {
  let u;
  try { u = new URL(url); } catch { return null; }
  if (u.protocol !== 'https:' && u.protocol !== 'http:') return null;
  const host = u.hostname.toLowerCase();
  if (!host || u.username || u.password) return null;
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
  if (segs.length === 4 && segs[2] === 'post' && BSKY_RKEY.test(segs[3])) return { kind: 'bluesky', cid, page: 'post', host };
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
    if (segs.length === 1) return { kind: 'fedi', cid, page: 'account', host };
    if (segs.length === 2 && DIGITS.test(segs[1])) return { kind: 'fedi', cid, page: 'post', host };
    return null;
  }
  if (segs[0] === 'users' && segs.length >= 2 && FEDI_USER.test(segs[1])) {
    const cid = fediCid(segs[1], host);
    if (segs.length === 2) return { kind: 'fedi', cid, page: 'account', host };
    if (segs.length === 4 && segs[2] === 'statuses' && DIGITS.test(segs[3])) return { kind: 'fedi', cid, page: 'post', host };
    return null;
  }
  if (segs.length === 2 && segs[0] === 'notes' && ALNUM.test(segs[1])) {
    return { kind: 'fedi', page: 'post', host, misskeyNoteId: segs[1] };
  }
  return null;
}

/**
 * Misskey のノートの作者を、そのノートのサーバーの公開 API(`POST /api/notes/show`)で引く。
 * そのサーバーはもう閲覧を知っているので、新しく漏れるものは無い。RASQ のサーバーには何も送らない。
 * 引けなければ null。
 */
export async function resolveMisskeyNoteAuthor(host, noteId, fetchFn = fetch) {
  try {
    const res = await fetchFn(`https://${host}/api/notes/show`, {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({ noteId }),
      credentials: 'omit',
      referrerPolicy: 'no-referrer',
    });
    if (!res.ok) return null;
    const j = await res.json();
    const user = j?.user?.username;
    const domain = (j?.user?.host ?? host);
    if (typeof user !== 'string' || !FEDI_USER.test(user) || typeof domain !== 'string' || !DOMAIN.test(domain.toLowerCase())) return null;
    return fediCid(user, domain);
  } catch {
    return null;
  }
}

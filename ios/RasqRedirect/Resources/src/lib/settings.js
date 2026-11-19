// 設定の既定値と、読み込んだ値の検め。設定は chrome.storage.local に置く(sync は使わない: 「このサイトでは止める」の
// 一覧はどのサイトを見ているかの手がかりになるので、Google のアカウントへ同期しない)。

export const SNS_KINDS = ['misskey', 'mastodon', 'bluesky', 'x'];
export const MODES = ['redirect', 'banner', 'off'];
export const OPEN_IN = ['web', 'webClient', 'app'];
export const DEFAULT_CENTRAL_URL = 'https://astell.rasq.jp';

export const DEFAULTS = Object.freeze({
  enabled: true,
  /** アカウントのページを開いたとき: すぐ飛ばす。 */
  accountMode: 'redirect',
  /** 投稿を開いたとき: 帯だけ(RASQ に投稿ごとのページが無く、飛ばすとアカウントページになって投稿を見失うため)。 */
  postMode: 'banner',
  /** 飛ばす先: Web のアカウントページ(`/@handle`)。アプリが無くても開け、ページの上から「アプリで開く」も選べる。 */
  openIn: 'web',
  kinds: Object.freeze({ misskey: true, mastodon: true, bluesky: true, x: true }),
  /** Misskey のノート(URL に作者が無い)の作者を、そのノートのサーバーの公開 API で引く。 */
  resolveMisskeyNotes: true,
  centralUrl: DEFAULT_CENTRAL_URL,
  /** 飛ばさないサイト(ホスト名、小文字)。 */
  excludedHosts: Object.freeze([]),
});

const HOST = /^(?=.{1,253}$)(?:[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\.)*[a-z0-9-]{1,63}$/;

/** Central の URL として受けるか: https(手元の試験だけ http://localhost / 127.0.0.1 も)。末尾の / は落とす。 */
export function normalizeCentralUrl(raw) {
  if (typeof raw !== 'string') return null;
  let u;
  try { u = new URL(raw.trim()); } catch { return null; }
  const local = u.hostname === 'localhost' || u.hostname === '127.0.0.1' || u.hostname === '[::1]';
  if (!(u.protocol === 'https:' || (u.protocol === 'http:' && local))) return null;
  if (u.username || u.password || u.search || u.hash) return null;
  return `${u.origin}${u.pathname.replace(/\/+$/, '')}`;
}

export function normalizeHost(raw) {
  if (typeof raw !== 'string') return null;
  const h = raw.trim().toLowerCase().replace(/^https?:\/\//, '').replace(/\/.*$/, '');
  return HOST.test(h) ? h : null;
}

/** 保存されていた値(壊れているかもしれない)→ 使える設定。知らない値は既定に戻す。 */
export function normalizeSettings(raw) {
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
    resolveMisskeyNotes: typeof r.resolveMisskeyNotes === 'boolean' ? r.resolveMisskeyNotes : DEFAULTS.resolveMisskeyNotes,
    centralUrl: normalizeCentralUrl(r.centralUrl) ?? DEFAULTS.centralUrl,
    excludedHosts: hosts,
  };
}

/** 一部だけ変える(オプション画面から)。 */
export function updateSettings(current, patch) {
  const c = normalizeSettings(current);
  const p = patch && typeof patch === 'object' ? patch : {};
  return normalizeSettings({ ...c, ...p, kinds: { ...c.kinds, ...(p.kinds ?? {}) } });
}

/** 対応表の中身の kind(misskey / mastodon / bluesky / x)を、その設定で飛ばしてよいか。 */
export function kindEnabled(settings, kind) {
  return settings.kinds[kind] === true;
}

/** URL から分かる段階の種類(fedi は Misskey か Mastodon のどちらか)で、引く価値があるか。 */
export function urlKindMaybeEnabled(settings, urlKind) {
  if (urlKind === 'fedi') return settings.kinds.misskey || settings.kinds.mastodon;
  return settings.kinds[urlKind] === true;
}

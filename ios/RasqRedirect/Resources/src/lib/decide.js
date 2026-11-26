// 開いた URL → どうするか(飛ばす / 帯を出す / 何もしない)。chrome.* には触れない(テストできるように)。

import { parseSnsUrl } from './sns-url.js';
import { kindEnabled, urlKindMaybeEnabled } from './settings.js';

const RASQ_HANDLE = /^[A-Za-z0-9_.-]{1,64}$/;

/**
 * RASQ 側の行き先(rasq-central の Web のページ / rasq-client のルート)。
 * - web:       `<central>/@<handle>`(Central の公開アカウントページ。上部に「Web クライアントで開く」「アプリで開く」)
 * - webClient: `<central>/app/rasq/<handle>`(Flutter Web のクライアントの中のアカウントページ、`Routes.rasqAccount`)
 * - app:       `rasq://account/<handle>`(アプリのディープリンク、rasq-client lib/app/rasq_links.dart)
 */
export function rasqTarget(centralUrl, handle, openIn) {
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
export function bypassKey(url) {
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
export async function decide(url, { settings, lookup, bypass = [] }) {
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
  const hit = await lookup(parsed.cid);
  if (!hit) return none('not-registered');
  // URL から Misskey / Mastodon は分からないので、対応表の中身の kind で切り替えを見る。
  if (!kindEnabled(settings, hit.kind)) return none('kind-off');
  if (parsed.kind === 'fedi' && hit.kind !== 'misskey' && hit.kind !== 'mastodon') return none('kind-mismatch');
  if (parsed.kind !== 'fedi' && hit.kind !== parsed.kind) return none('kind-mismatch');
  const target = rasqTarget(settings.centralUrl, hit.handle, settings.openIn);
  if (!target) return none('bad-handle');
  return { action, target, kind: hit.kind, handle: hit.handle, page: parsed.page };
}

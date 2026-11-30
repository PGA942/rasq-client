// サービスワーカー: 開いたページを見て、RASQ へ飛ばす / 帯を出す。
//
// 閲覧中の URL はどこにも送らない。手元で SNS のアカウントの正規形(cid)にして、手元の対応表を引く
// (表が大きいときだけ、ハッシュの先頭 4 桁を送る。src/lib/redirect-index.js)。

import { normalizeSettings, updateSettings, normalizeHost } from './lib/settings.js';
import { RedirectIndex, chromeStorageAdapter } from './lib/redirect-index.js';
import { decide, bypassKey } from './lib/decide.js';
import { showRasqBanner } from './content/banner.js';
import { parseSnsUrl } from './lib/sns-url.js';

const SETTINGS_KEY = 'settings';
const ALARM = 'redirect-index-sync';
const BADGE_COLOR = '#F09937';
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

import { applyI18n, t } from '../lib/i18n-dom.js';
import { parseSnsUrl } from '../lib/sns-url.js';

const $ = (s) => document.querySelector(s);
const send = (msg) => chrome.runtime.sendMessage(msg);

async function main() {
  applyI18n();
  const [tab] = await chrome.tabs.query({ active: true, currentWindow: true });
  const r = await send({ type: 'inspectTab', tabId: tab?.id ?? -1, url: tab?.url });
  const { state, settings } = r;
  $('#enabled').checked = settings.enabled;
  $('#enabled').addEventListener('change', (e) => send({ type: 'setSettings', patch: { enabled: e.target.checked } }));

  if (state) {
    $('#match').textContent = state.page === 'post' ? t('postMatch') : state.page === 'snsProfile' ? t('snsProfileMatch') : t('popupMatch', [state.handle]);
    $('#open').hidden = false;
    $('#open').href = state.target;
    if (!state.target.startsWith('rasq:')) {
      $('#open').addEventListener('click', async (event) => {
        event.preventDefault();
        await send({type: 'openInRasq', tabId: tab.id});
        window.close();
      });
    }
  } else {
    $('#match').textContent = t('popupNoMatch');
    if (settings.enabled && tab?.url && parseSnsUrl(tab.url)?.page === 'account') {
      const { meta } = await send({ type: 'indexStatus' });
      if (!meta?.mode || meta.central !== settings.centralUrl) $('#match').textContent = t('popupIndexMissing');
    }
  }

  // SNS のページらしいサイトなら「このサイトでは飛ばさない」(tabs の権限は無いので、URL はポップアップを開いた時の
  // activeTab で読めるものだけ)。
  const url = tab?.url;
  const host = url && parseSnsUrl(url) ? new URL(url).hostname.toLowerCase() : null;
  if (host && !settings.excludedHosts.includes(host)) {
    $('#exclude').hidden = false;
    $('#exclude').textContent = t('popupExcludeHost', [host]);
    $('#exclude').addEventListener('click', async () => {
      const res = await send({ type: 'excludeHost', host, tabId: tab.id });
      if (res?.ok) {
        $('#exclude').hidden = true;
        $('#open').hidden = true;
        $('#done').hidden = false;
        $('#done').textContent = t('popupExcluded', [res.host]);
      }
    });
  }

  $('#options').addEventListener('click', (e) => {
    e.preventDefault();
    chrome.runtime.openOptionsPage();
    window.close();
  });
}

main();

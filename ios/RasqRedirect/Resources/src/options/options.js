import { applyI18n, t } from '../lib/i18n-dom.js';
import { normalizeCentralUrl, normalizeHost, SNS_KINDS } from '../lib/settings.js';

const $ = (s) => document.querySelector(s);
const send = (msg) => chrome.runtime.sendMessage(msg);
const SITE_ORIGINS = { origins: ['https://*/*'] };

let settings;

function toast(text) {
  const el = $('#toast');
  el.textContent = text;
  el.classList.add('show');
  clearTimeout(toast.timer);
  toast.timer = setTimeout(() => el.classList.remove('show'), 1800);
}

async function patch(p) {
  const r = await send({ type: 'setSettings', patch: p }).catch(() => null);
  if (r?.ok) {
    settings = r.settings;
    render();
    toast(t('optSaved'));
  } else {
    render();
    toast(t('optSaveFailed'));
  }
}

function render() {
  $('#enabled').checked = settings.enabled;
  for (const name of ['accountMode', 'postMode', 'postOpenIn', 'openIn']) {
    for (const r of document.querySelectorAll(`input[name="${name}"]`)) r.checked = r.value === settings[name];
  }
  for (const k of SNS_KINDS) $(`input[data-kind="${k}"]`).checked = settings.kinds[k];
  if (document.activeElement !== $('#centralUrl')) $('#centralUrl').value = settings.centralUrl;
  for (const el of document.querySelectorAll('section.card.depends')) el.classList.toggle('dimmed', !settings.enabled);
  const ul = $('#excluded');
  ul.replaceChildren();
  if (settings.excludedHosts.length === 0) {
    const li = document.createElement('li');
    li.className = 'empty';
    li.textContent = t('optExcludedEmpty');
    ul.append(li);
  }
  for (const h of settings.excludedHosts) {
    const li = document.createElement('li');
    const span = document.createElement('span');
    span.textContent = h;
    const b = document.createElement('button');
    b.type = 'button';
    b.textContent = t('optRemove');
    b.setAttribute('aria-label', `${t('optRemove')} ${h}`);
    b.addEventListener('click', () => patch({ excludedHosts: settings.excludedHosts.filter((x) => x !== h) }));
    li.append(span, b);
    ul.append(li);
  }
}

async function renderPermission() {
  const { safariHosts } = await send({ type: 'getSettings' });
  if (safariHosts === null) {
    const has = await chrome.permissions.contains(SITE_ORIGINS);
    $('#grant').hidden = has;
    $('#granted').hidden = !has;
    $('#revoke').hidden = !has;
    $('#allSitesPermission').hidden = false;
    return;
  }

  const list = $('#safariSitePermissions');
  $('#permissionHint').textContent = t('optSafariPermission');
  const rows = await Promise.all(safariHosts.map(async (host) => {
    const scope = { origins: [`https://${host}/*`] };
    const has = await chrome.permissions.contains(scope).catch(() => false);
    const row = document.createElement('li');
    const label = document.createElement('span');
    label.textContent = host;
    const button = document.createElement('button');
    button.type = 'button';
    button.textContent = has ? t('optRevoke') : t('optSafariGrant');
    button.setAttribute('aria-label', `${button.textContent} ${host}`);
    button.addEventListener('click', async () => {
      try {
        // Safari requires permissions.request to be called directly from a click.
        if (has) await chrome.permissions.remove(scope);
        else await chrome.permissions.request(scope);
      } catch { /* 断られた */ }
      await renderPermission();
    });
    row.append(label, button);
    return row;
  }));
  if (rows.length === 0) {
    const empty = document.createElement('li');
    empty.className = 'empty';
    empty.textContent = t('optSafariNoHosts');
    rows.push(empty);
  }
  list.replaceChildren(...rows);
  list.hidden = false;
}

function fmt(ms) {
  return ms ? new Date(ms).toLocaleString() : '-';
}

async function renderIndex(meta) {
  if (meta === undefined) meta = (await send({ type: 'indexStatus' }))?.meta;
  const el = $('#indexStatus');
  if (meta?.lastError && !meta?.mode) el.textContent = t('optIndexError', [meta.lastError]);
  else if (!meta?.mode) el.textContent = t('optIndexNever');
  else if (meta.mode === 'full') el.textContent = t('optIndexFull', [String(meta.count ?? 0), fmt(meta.fetchedAt)]);
  else el.textContent = t('optIndexPrefix', [fmt(meta.fetchedAt)]);
  if (meta?.mode && meta.lastError) el.textContent += ` / ${t('optIndexError', [meta.lastError])}`;
}

async function main() {
  applyI18n();
  const r = await send({ type: 'getSettings' });
  settings = r.settings;
  render();
  const refreshPermissions = () => { void renderPermission().catch(() => {}); };
  refreshPermissions();
  window.addEventListener('focus', refreshPermissions);
  void renderIndex().catch(() => {});

  $('#enabled').addEventListener('change', (e) => patch({ enabled: e.target.checked }));
  for (const name of ['accountMode', 'postMode', 'postOpenIn', 'openIn']) {
    for (const el of document.querySelectorAll(`input[name="${name}"]`)) el.addEventListener('change', (e) => patch({ [name]: e.target.value }));
  }
  for (const k of SNS_KINDS) $(`input[data-kind="${k}"]`).addEventListener('change', (e) => patch({ kinds: { [k]: e.target.checked } }));

  $('#grant').addEventListener('click', async () => {
    try { await chrome.permissions.request(SITE_ORIGINS); } catch { /* 断られた */ }
    await renderPermission();
  });
  $('#revoke').addEventListener('click', async () => {
    await chrome.permissions.remove(SITE_ORIGINS);
    await renderPermission();
  });

  $('#excludeForm').addEventListener('submit', (e) => {
    e.preventDefault();
    const h = normalizeHost($('#excludeInput').value);
    if (!h) return;
    $('#excludeInput').value = '';
    patch({ excludedHosts: [...settings.excludedHosts, h] });
  });

  $('#centralForm').addEventListener('submit', async (e) => {
    e.preventDefault();
    const url = normalizeCentralUrl($('#centralUrl').value);
    $('#centralError').hidden = !!url;
    if (!url) return;
    await patch({ centralUrl: url });
    $('#centralUrl').value = settings.centralUrl;
    const s = await send({ type: 'syncNow' });
    await renderIndex(s?.meta);
  });

  $('#syncNow').addEventListener('click', async () => {
    $('#syncNow').disabled = true;
    const s = await send({ type: 'syncNow' });
    $('#syncNow').disabled = false;
    await renderIndex(s?.meta);
  });
  $('#clearIndex').addEventListener('click', async () => {
    await send({ type: 'clearIndex' });
    await renderIndex(null);
  });
}

main();

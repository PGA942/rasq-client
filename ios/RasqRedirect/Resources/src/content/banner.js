// ページ上部の「RASQ で開く」の帯。chrome.scripting.executeScript({ func: showRasqBanner, args: [opts] }) で
// そのタブに差し込む(関数ごと送られるので、外の変数は使わない)。ページの CSS と混ざらないよう Shadow DOM に置く。

export function showRasqBanner(opts) {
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

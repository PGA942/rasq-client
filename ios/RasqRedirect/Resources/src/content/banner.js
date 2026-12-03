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
    .brand-icon{width:20px;height:20px;flex:none;border-radius:5px;background:#fff}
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
  // assets/brand/launcher/default.png resized to 32 px.
  const iconPng = 'iVBORw0KGgoAAAANSUhEUgAAACAAAAAgCAIAAAD8GO2jAAADEUlEQVR42u2WT2hcVRTGv3Pfm5n8Ay0VwmzSOGjcBOKiS3FVBFNEBNsSocGJ1EUWQgnVlQvdBCaxFATFKFnVQkDECqGtC8WAC0lgSArpGCWEKSlpppMSZ+Zl5t137+fithLSmUmTNAjFs7iLdw7nd8933z33CEkcpikcsj3dgCdyPM0AInKIAK11oVAgecA6VCNlstlsJpMRkScPMMYAyOVyk5OTpVKpHoOgBQBagPuUaGtra2NjY2pqSkSstTtOB6JAC1GA7BPQ1tYmImNjY5VKZVsRBMCoUrt5qfLrUG3hM+qSk3UPAKUUgFQqJSJLS0vj4+NKKaebA4R/TFZvfWU2/6zmvglvTfz7/XEB7u/s6+tLJpMikslkstms7/vWRC5e35uXxBHx2yVx1BQXHmq1F4AxpqOjo7+/n2QQBOl0ulwuQ5Q1EYmO5MsS3qeusFb0jvZBFGCbXddHzRhDcm5uzvM83/cBDAwMkIy0Js23v5cWrl/Svw1tzV+0YYkkadnA0MjhGIODgwASiQSACxc+JDkxW33nYi0ISdsw6eMCrLWrq6udnZ0APD8G4O0PPn7lE87nQjIylrSmyd53AZCMoojk9PS0iBL1QKsTb55/4NX6QBVsZ0x8+YUIfF/F4zEBTp06XSwWnddaeyCAsaSNrm3ypbOfu0vrxxIAent7Z2ZmXIzWugkGu2Qnv1/TJy6XX3yPr5798YXUMQCe57l1ZGRkbW3NBVtr62KwS/Y7+vWrQe+5yvNnNrMrXL97+930kAM46+rqGh0dzefze6vAZf/utn7jp+D4+SD5Vvmjr2tk5Lyzs7PDw8Pd3d3xeNxhWlpa0ul0Pp9/tI6G7f6H1ejKSnTnBtf/4jPP4uqnrcnnxBqK0DWrIAgWFxeXl5fDMGxvb+/p6UmlUq2trTv7wg4AAW1xeUVfWY7u/sLCTVYFY+/Hz52MWQulAMDtcbtQzd7d7QACAqxX+XPB8G/cy5EKLTEZfM1PxFybqt9jREQpVfcNl8Oe7Pw67Q+wfPggAgA8D/ueL+T/2fQ/B/wDtpeyLMeemwIAAAAASUVORK5CYII=';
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

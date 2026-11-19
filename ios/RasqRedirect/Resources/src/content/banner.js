// ページ上部の「RASQ で開く」の帯。chrome.scripting.executeScript({ func: showRasqBanner, args: [opts] }) で
// そのタブに差し込む(関数ごと送られるので、外の変数は使わない)。ページの CSS と混ざらないよう Shadow DOM に置く。

export function showRasqBanner(opts) {
  const ID = 'rasq-redirect-banner-host';
  document.getElementById(ID)?.remove();
  if (opts.remove) return;
  const host = document.createElement('div');
  host.id = ID;
  host.style.cssText = 'all:initial;position:fixed;top:0;left:0;right:0;z-index:2147483647;';
  const root = host.attachShadow({ mode: 'closed' });
  const style = document.createElement('style');
  style.textContent = `
    .bar{display:flex;align-items:center;gap:8px;padding:8px 12px;font:14px/1.4 system-ui,-apple-system,"Hiragino Sans","Noto Sans JP",sans-serif;
      background:#fff7ee;color:#3a2a17;border-bottom:1px solid #f0c48f;box-shadow:0 2px 6px rgba(0,0,0,.12)}
    .msg{flex:1;min-width:0;overflow:hidden;text-overflow:ellipsis;white-space:nowrap}
    a.open{background:#F09937;color:#fff;text-decoration:none;border-radius:999px;padding:6px 14px;font-weight:600;white-space:nowrap}
    a.open:hover{background:#d9812a}
    button{background:none;border:0;color:#7a5a37;cursor:pointer;font:inherit;padding:6px 8px;border-radius:6px;white-space:nowrap}
    button:hover{background:rgba(0,0,0,.06)}
    @media (prefers-color-scheme: dark){.bar{background:#2b2116;color:#f4e6d6;border-color:#6b4a26}button{color:#e0c5a4}button:hover{background:rgba(255,255,255,.08)}}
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
  open.textContent = opts.text.open;
  const never = document.createElement('button');
  never.type = 'button';
  never.textContent = opts.text.neverHere;
  never.addEventListener('click', () => {
    try { chrome.runtime.sendMessage({ type: 'excludeHost' }); } catch { /* 拡張が更新された直後など */ }
    host.remove();
  });
  const close = document.createElement('button');
  close.type = 'button';
  close.textContent = '×';
  close.setAttribute('aria-label', opts.text.close);
  close.addEventListener('click', () => host.remove());
  bar.append(msg, open, never, close);
  root.append(style, bar);
  (document.body ?? document.documentElement).appendChild(host);
}

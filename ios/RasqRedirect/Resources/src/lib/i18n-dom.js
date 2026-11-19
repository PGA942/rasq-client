// `data-i18n="key"` の要素に、_locales の文言を入れる(`data-i18n-attr="placeholder"` なら属性に)。
export function t(key, subs) {
  return chrome.i18n.getMessage(key, subs) || key;
}

export function applyI18n(root = document) {
  document.documentElement.lang = chrome.i18n.getUILanguage().startsWith('ja') ? 'ja' : 'en';
  for (const el of root.querySelectorAll('[data-i18n]')) {
    const attr = el.getAttribute('data-i18n-attr');
    const text = t(el.getAttribute('data-i18n'));
    if (attr) el.setAttribute(attr, text);
    else el.textContent = text;
  }
}

(async () => {
  const token = location.hash.slice(1);
  const text = await chrome.runtime.sendMessage({ type: 'take-selection', token });
  if (!text) {
    document.body.textContent = '选区已过期，请回到网页重新选中文字。';
    return;
  }
  const sheet = new CSSStyleSheet();
  sheet.replaceSync(SelectionTranslation.css);
  document.adoptedStyleSheets = [sheet];
  const cancel = SelectionTranslation.panel(document.body, text, () => window.close(), true);
  window.addEventListener('pagehide', cancel);
  window.addEventListener('keydown', e => { if (e.key === 'Escape') window.close(); });
})();

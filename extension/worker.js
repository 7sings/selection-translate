const menu = 'translate-to-zh';
chrome.runtime.onInstalled.addListener(() => {
  chrome.contextMenus.create({
    id: menu, contexts: ['selection'], title: '翻译成中文',
    documentUrlPatterns: ['https://*/*', 'http://*/*']
  });
});

chrome.contextMenus.onClicked.addListener(async (info, tab) => {
  if (info.menuItemId !== menu || !info.selectionText || tab?.id == null) return;
  try {
    await chrome.tabs.sendMessage(tab.id, { type: menu, text: info.selectionText },
      { frameId: info.frameId ?? 0 });
  } catch {
    // An already-open tab may not yet have a content script.
    await openReader(info.selectionText);
  }
});

// Hand the selection to a local extension page without putting it in a URL or on disk.
// The extension page has its own secure context even on plain HTTP sites.
const pending = new Map();
async function openReader(text) {
  const token = crypto.randomUUID();
  pending.set(token, text);
  setTimeout(() => pending.delete(token), 20000);
  await chrome.windows.create({
    type: 'popup', width: 484, height: 440, focused: true,
    url: chrome.runtime.getURL('reader.html#' + token)
  });
}

chrome.runtime.onMessage.addListener((message, sender, send) => {
  if (sender.id !== chrome.runtime.id) return;
  if (message.type === 'open-reader' && sender.tab && typeof message.text === 'string') {
    openReader(message.text).then(() => send(true), () => send(false));
    return true;
  }
  if (message.type === 'take-selection' &&
      sender.url?.split('#')[0] === chrome.runtime.getURL('reader.html')) {
    const text = pending.get(message.token);
    pending.delete(message.token);
    send(text ?? '');
  }
});

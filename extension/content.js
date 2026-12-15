(() => {
  const { css, node, panel } = SelectionTranslation;
  let host, timer, observer, cancel, pressed = false, expanded = false;
  let contextPoint;

  function dismiss() {
    clearTimeout(timer);
    observer?.disconnect();
    cancel?.();
    host?.remove();
    host = observer = cancel = undefined;
    expanded = false;
  }

  function read() {
    const selection = window.getSelection();
    if (!selection?.rangeCount || selection.isCollapsed) return null;
    const range = selection.getRangeAt(0);
    const parent = range.commonAncestorContainer;
    const element = parent.nodeType === Node.ELEMENT_NODE ? parent : parent.parentElement;
    if (!element || element.isContentEditable || element.closest('input,textarea,[role="textbox"]')) return null;
    const text = selection.toString().trim();
    if (!/\p{L}/u.test(text)) return null;
    const rects = Array.from(range.getClientRects()).filter(r =>
      r.width && r.height && r.bottom > 0 && r.top < innerHeight && r.right > 0 && r.left < innerWidth);
    if (!rects.length) return null;
    const backwards = selection.focusNode === range.startContainer && selection.focusOffset === range.startOffset;
    const r = backwards ? rects[0] : rects.at(-1);
    return { text, anchor: { left: backwards ? r.left : r.right, top: r.top, bottom: r.bottom } };
  }

  function present(text, anchor, open = false) {
    dismiss();
    expanded = open;
    const container = host = document.createElement('div');
    const root = container.attachShadow({ mode: 'closed' });
    // A manual popover stays above the site's stacking contexts without stealing focus.
    container.setAttribute('popover', 'manual');
    const styles = {
      all: 'initial', position: 'fixed', inset: 'auto', margin: '0', padding: '0',
      border: '0', background: 'transparent', overflow: 'visible', width: 'max-content',
      height: 'max-content', 'z-index': '2147483647', visibility: 'hidden', 'pointer-events': 'auto'
    };
    for (const [key, value] of Object.entries(styles)) container.style.setProperty(key, value, 'important');
    const sheet = new CSSStyleSheet();
    sheet.replaceSync(css);
    root.adoptedStyleSheets = [sheet];
    if (open) {
      cancel = panel(root, text, dismiss);
    } else {
      const button = node('button', 'chip', '翻译');
      button.setAttribute('aria-label', '翻译成中文');
      button.onmousedown = e => e.preventDefault();
      button.onclick = () => present(text, anchor, true);
      root.append(button);
    }
    for (const event of ['pointerdown', 'pointerup', 'click', 'mousedown', 'mouseup']) {
      root.addEventListener(event, e => e.stopPropagation());
    }
    document.documentElement.append(container);
    try { container.showPopover(); } catch { container.removeAttribute('popover'); }

    function place() {
      const { width, height } = container.getBoundingClientRect();
      const x = anchor.left - (open ? 42 : width / 2);
      const below = anchor.bottom + 10;
      const above = anchor.top - height - 10;
      const y = below + height <= innerHeight - 10 ? below : above >= 10 ? above : below;
      const fit = (v, max) => Math.max(10, Math.min(v, max - 10)) + 'px';
      container.style.setProperty('left', fit(x, innerWidth - width), 'important');
      container.style.setProperty('top', fit(y, innerHeight - height), 'important');
      container.style.setProperty('visibility', 'visible', 'important');
    }
    place();
    observer = new ResizeObserver(place);
    observer.observe(container);
  }

  function schedule(delay) {
    clearTimeout(timer);
    if (pressed || expanded) return;
    timer = setTimeout(() => {
      if (pressed || expanded || !chrome.runtime?.id) return;
      const selected = read();
      if (selected) present(selected.text, selected.anchor);
      else dismiss();
    }, delay);
  }
  // Snapshot and other page tools can observe the same selection independently.
  window.addEventListener('pointerdown', e => {
    if (host && e.target === host) return;
    pressed = e.button === 0;
    dismiss();
  }, true);
  window.addEventListener('pointerup', e => {
    pressed = false;
    if (e.button === 0 && e.target !== host) schedule(35);
  }, true);
  window.addEventListener('pointercancel', () => { pressed = false; });
  document.addEventListener('selectionchange', () => schedule(120));
  window.addEventListener('contextmenu', e => {
    contextPoint = { left: e.clientX, top: e.clientY, bottom: e.clientY };
  }, true);
  window.addEventListener('keydown', e => { if (e.key === 'Escape') dismiss(); }, true);
  window.addEventListener('scroll', e => {
    if (e.target !== host && !expanded) dismiss();
  }, true);
  window.addEventListener('resize', dismiss);
  window.addEventListener('pagehide', dismiss);
  window.addEventListener('blur', () => { pressed = false; });
  chrome.runtime.onMessage.addListener((message, sender, send) => {
    if (sender.id !== chrome.runtime.id || message.type !== 'translate-to-zh') return;
    const anchor = read()?.anchor ?? contextPoint ??
      { left: innerWidth / 2 - 120, top: 60, bottom: 60 };
    present(message.text, anchor, true);
    send(true);
  });
})();

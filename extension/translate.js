// This script runs in the extension's isolated world and in its own reader window.
const SelectionTranslation = (() => {
  const names = new Intl.DisplayNames(['zh-CN'], { type: 'language' });
  const languages = ['en','ja','ko','fr','de','es','it','pt','ru','ar','nl','pl','tr','vi','th','id','hi','uk'];
  const clean = text => text.replace(/\r\n?|\u2029/g, '\n').trim();

  async function detect(text) {
    if (/[\u3040-\u30ff]/u.test(text)) return 'ja';
    if (/\p{Script=Hangul}/u.test(text)) return 'ko';
    if (/^[\x00-\x7F\s‘’“”–—]+$/u.test(text) && text.split(/\s+/).length < 3) return 'en';
    try {
      const result = await chrome.i18n.detectLanguage(text.slice(0, 3000));
      const hit = result.languages.find(item => item.language !== 'und' && item.percentage >= 50);
      if (hit) return hit.language.split('-')[0];
    } catch { /* A short selection may not have enough context. */ }
    return /\p{Script=Han}/u.test(text) ? 'zh' : 'en';
  }

  function chunks(text, limit = 850) {
    const pieces = [];
    for (const [index, line] of clean(text).split('\n').entries()) {
      if (index) pieces.push('\n');
      const chars = Array.from(line.trim());
      for (let pos = 0; pos < chars.length;) {
        let end = Math.min(chars.length, pos + limit);
        if (end < chars.length) {
          for (const rule of [/[.!?。！？]/u, /\s/u]) {
            let i = end;
            while (i > pos + limit / 2 && !rule.test(chars[i - 1])) i--;
            if (i > pos + limit / 2) { end = i; break; }
          }
        }
        pieces.push(chars.slice(pos, end).join(''));
        pos = end;
      }
    }
    return pieces;
  }

  async function translate(text, sourceLanguage, signal, status, partial) {
    if (sourceLanguage === 'zh') throw new Error('已识别为中文，可在上方改选原文语言。');
    if (!globalThis.Translator) throw new Error('当前页面无法使用 Chrome 本机翻译。');
    const pair = { sourceLanguage, targetLanguage: 'zh' };
    const capability = await Translator.availability(pair);
    signal.throwIfAborted();
    if (capability === 'unavailable') throw new Error('本机暂不支持此语言组合，或浏览器限制了翻译功能。');
    if (capability !== 'available') status('正在准备本机语言包，首次使用可能需要下载…');
    const translator = await Translator.create({
      ...pair, signal,
      monitor(m) {
        m.addEventListener('downloadprogress', e => {
          if (!signal.aborted) status('正在下载语言包  ' + Math.round(e.loaded * 100) + '%');
        });
      }
    });
    try {
      const parts = chunks(text);
      let output = '';
      for (const part of parts) {
        signal.throwIfAborted();
        status('正在翻译…');
        output += /\p{L}/u.test(part) ? await translator.translate(part, { signal }) : part;
        signal.throwIfAborted();
        partial(output);
      }
      return output;
    } finally { translator.destroy(); }
  }

  function node(tag, className, text) {
    const element = document.createElement(tag);
    if (className) element.className = className;
    if (text) element.textContent = text;
    return element;
  }

  const css = `
    :host { color-scheme: light dark; }
    * { box-sizing:border-box; }
    button,select { font:inherit; cursor:pointer; color:inherit; border:0; background:none; }
    button:focus-visible,select:focus-visible { outline:2px solid #2cb9a7; outline-offset:2px; }
    .chip,.panel { font:14px/1.55 -apple-system,BlinkMacSystemFont,"PingFang SC",sans-serif;
      text-align:left; letter-spacing:normal; color-scheme:light dark; direction:ltr; }
    .chip { display:flex; gap:6px; align-items:center; height:34px; padding:0 14px;
      border-radius:19px; background:#00685d; color:#fff; font-weight:600;
      border:1px solid #ffffff42; box-shadow:0 3px 13px #00171142; }
    .chip:hover,.primary:hover { background:#007f72; }
    .panel { --ink:#1a2829; --muted:#607271; --line:#dee6e4; --accent:#00685d;
      color:var(--ink); background:#fff; border:1px solid var(--line);
      width:min(372px, calc(100vw - 20px)); border-radius:17px; padding:14px 17px;
      box-shadow:0 10px 42px #10201f26,0 2px 8px #0001; overflow:auto;
      max-height:min(465px, calc(100vh - 20px)); overscroll-behavior:contain; }
    @media (prefers-color-scheme:dark) {
      .panel { background:#202526; --ink:#eef5f3; --muted:#b5c1c0; --line:#394343; --accent:#76dfc8; }
    }
    header,footer { display:flex; align-items:center; gap:8px; }
    header { font-weight:550; border-bottom:1px solid var(--line); padding-bottom:11px; }
    header select { max-width:42%; color:var(--accent); padding:3px 0; }
    option { background:Canvas; color:CanvasText; }
    .close { margin-left:auto; padding:0 6px; font:22px/26px sans-serif; color:var(--muted); }
    .close:hover { color:var(--ink); }
    .result,.original { white-space:pre-wrap; overflow-wrap:anywhere; user-select:text; }
    .result { font-size:17px; font-weight:500; line-height:1.65; margin:13px 0 8px; }
    .original { font-size:14px; color:var(--muted); margin:10px 0 16px; }
    .note { font-size:13px; color:var(--accent); margin-top:12px; }
    .result:empty,.note:empty,[hidden] { display:none !important; }
    footer { padding-top:12px; border-top:1px solid var(--line); font-size:12px; color:var(--muted); }
    footer span { margin-right:auto; }
    .primary,.retry { font-size:13px; font-weight:550; padding:6px 11px; border-radius:9px; }
    .primary { background:#00685d; color:white; }
    .retry { color:var(--accent); }
    .standalone { width:100%; max-height:none; border:0; border-radius:0; box-shadow:none; }`;

  function panel(root, text, close, standalone = false) {
    const wrap = node('section', standalone ? 'panel standalone' : 'panel');
    wrap.setAttribute('role', 'dialog');
    wrap.setAttribute('aria-label', '选词翻译');
    const head = node('header'), select = node('select');
    select.setAttribute('aria-label', '原文语言');
    function add(code) { select.add(new Option(names.of(code), code)); }
    languages.forEach(add);
    const done = node('button', 'close', '×');
    done.setAttribute('aria-label', '关闭');
    done.onclick = close;
    head.append(select, node('span', '', '→'), node('span', '', '简体中文'), done);
    const result = node('div', 'result'), note = node('div', 'note');
    note.setAttribute('role', 'status');
    const original = node('div', 'original', text);
    original.dir = 'auto';
    const foot = node('footer'), copy = node('button', 'primary', '复制译文');
    const retry = node('button', 'retry', '重试'), pop = node('button', 'primary', '独立窗口翻译');
    foot.append(node('span', '', 'Chrome 本机翻译'), retry, pop, copy);
    wrap.append(head, result, note, original, foot);
    root.append(wrap);

    let controller;
    async function run(automatic = false) {
      controller?.abort();
      controller = new AbortController();
      const { signal } = controller;
      copy.hidden = retry.hidden = pop.hidden = true;
      result.textContent = '';
      note.textContent = '正在翻译…';
      try {
        if (automatic) {
          const code = await detect(text);
          if (signal.aborted) return;
          if (!languages.includes(code)) add(code);
          select.value = code;
        }
        await translate(text, select.value, signal, s => { note.textContent = s; },
          s => { result.textContent = s; });
        if (signal.aborted) return;
        note.textContent = '';
        copy.hidden = false;
      } catch (error) {
        if (signal.aborted) return;
        const needsClick = error.name === 'NotAllowedError';
        note.textContent = needsClick ? '请点击「开始翻译」以允许 Chrome 准备语言包。'
          : error.name === 'Error' ? error.message : '翻译未完成，请检查网络和 Chrome 语言包后重试。';
        retry.textContent = needsClick ? '开始翻译' : '重试';
        retry.hidden = false;
        pop.hidden = standalone || select.value === 'zh';
      }
    }
    copy.onclick = async () => {
      try {
        await navigator.clipboard.writeText(result.textContent);
        copy.textContent = '已复制';
        setTimeout(() => { copy.textContent = '复制译文'; }, 1400);
      } catch { note.textContent = '无法自动复制，请选中译文后手动复制。'; }
    };
    pop.onclick = async () => {
      try {
        if (await chrome.runtime.sendMessage({ type: 'open-reader', text })) return close();
      } catch { /* Extension may have been reloaded. */ }
      note.textContent = '请刷新网页后重试。';
    };
    select.onchange = retry.onclick = () => run();
    run(true);
    return () => controller?.abort();
  }
  return { css, node, panel, detect, chunks, translate };
})();

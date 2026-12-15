import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { test } from 'node:test';
import { setTimeout as wait } from 'node:timers/promises';
import { JSDOM } from 'jsdom';
import vm from 'node:vm';

const source = file => readFileSync(new URL('../extension/' + file, import.meta.url), 'utf8');
function setup(t) {
  const dom = new JSDOM('<main><h1>Are Developers Still Writing Code?</h1><div id="snapshot"></div></main>', {
    url: 'https://example.test/article', runScripts: 'outside-only'
  });
  const w = dom.window, d = w.document;
  t.after(() => w.close());
  let shadow, callback, copied;
  const original = w.Element.prototype.attachShadow;
  w.Element.prototype.attachShadow = function (options) {
    shadow = original.call(this, options);
    return shadow;
  };
  w.ResizeObserver = class { observe() {} disconnect() {} };
  w.CSSStyleSheet.prototype.replaceSync ??= () => {};
  w.Range.prototype.getClientRects = () =>
    [{ left: 5, right: 180, top: 120, bottom: 150, width: 175, height: 30 }];
  w.chrome = {
    runtime: { id: 'fixture', onMessage: { addListener: fn => callback = fn } },
    i18n: { detectLanguage: async () => ({ languages: [{ language: 'en', percentage: 100 }] }) }
  };
  w.navigator.clipboard = { writeText: async s => { copied = s; } };
  const calls = [];
  w.Translator = {
    availability: async () => 'available',
    create: async options => {
      calls.push(options);
      return { translate: async value => value === 'Still' ? '仍然' : value, destroy() {} };
    }
  };
  w.eval(source('translate.js') + '\nwindow.api = SelectionTranslation;\n' + source('content.js'));
  async function select(element = d.querySelector('h1')) {
    element.dispatchEvent(new w.MouseEvent('pointerdown', { bubbles: true }));
    const range = d.createRange();
    range.setStart(element.firstChild, 15);
    range.setEnd(element.firstChild, 20);
    const selection = w.getSelection();
    selection.removeAllRanges();
    selection.addRange(range);
    element.dispatchEvent(new w.MouseEvent('pointerup', { bubbles: true }));
    await wait(160);
  }
  return { w, d, select, calls, view: () => shadow, copied: () => copied,
    menu: text => callback({ type: 'translate-to-zh', text }, {id:'fixture'}, () => {}) };
}

test('page selection toolbar and extension button coexist, copy and escape work', async t => {
  const h = setup(t);
  const snapshot = h.d.querySelector('#snapshot');
  h.d.addEventListener('pointerup', () => { snapshot.textContent = h.w.getSelection().toString(); });
  await h.select();
  assert.equal(snapshot.textContent, 'Still');
  assert.equal(h.view().host.style.top, '160px');
  assert.equal(h.calls.length, 0);
  h.view().querySelector('.chip').click();
  await wait(5);
  assert.equal(h.view().querySelector('.result').textContent, '仍然');
  assert.equal(h.calls[0].sourceLanguage, 'en');
  assert.equal(h.calls[0].targetLanguage, 'zh');
  assert.equal(h.copied(), undefined);
  h.view().querySelector('footer .primary:last-child').click();
  assert.equal(h.copied(), '仍然');
  h.w.dispatchEvent(new h.w.KeyboardEvent('keydown', {key:'Escape'}));
  assert.equal(h.view().host.isConnected, false);
});

test('context menu uses supplied selection, treats HTML as text, preserves paragraphs', async t => {
  const h = setup(t);
  const input = '<img src=x>\n\nThis is a line of text';
  h.menu(input);
  await wait(10);
  assert.equal(h.view().querySelector('.result').textContent, input);
  assert.equal(h.view().querySelector('img'), null);
});

test('no automatic chip inside text editors', async t => {
  const h = setup(t);
  const el = h.d.querySelector('h1');
  el.setAttribute('role','textbox');
  await h.select(el);
  assert.equal(h.view(), undefined);
});

test('an unavailable translation API offers an extension window', async t => {
  const h = setup(t);
  delete h.w.Translator;
  h.menu('Still');
  await wait(5);
  assert.equal(h.view().querySelectorAll('.primary')[0].hidden, false);
  assert.match(h.view().querySelector('.note').textContent, /本机翻译/);
});

test('model download can be activated explicitly after a context-menu invocation', async t => {
  const h = setup(t);
  const saved = h.w.Translator.create;
  h.w.Translator.create = async () => { throw new h.w.DOMException('activation','NotAllowedError'); };
  h.menu('Still');
  await wait(5);
  assert.equal(h.view().querySelector('.retry').textContent, '开始翻译');
  h.w.Translator.create = saved;
  h.view().querySelector('.retry').click();
  await wait(5);
  assert.equal(h.view().querySelector('.result').textContent, '仍然');
});

test('long text is split without losing characters, short words use English', async t => {
  const {api} = setup(t).w;
  const text = 'A sentence. '.repeat(640) + '🧑‍🌾\n\nEnd';
  const parts = api.chunks(text);
  assert.equal(parts.join(''), text);
  assert.ok(parts.every(x => Array.from(x).length <= 850));
  assert.equal(await api.detect('Still'), 'en');
  assert.equal(await api.detect('こんにちは'), 'ja');
});

test('menu addresses the correct frame and fallback transfers text only once, outside the URL', async () => {
  let onMenu, onMessage, dest, sent;
  const runtime = {
    id: 'fixture', getURL: name => 'chrome-extension://fixture/' + name,
    onInstalled: {addListener(){}}, onMessage: {addListener: f => onMessage = f}
  };
  const chrome = { runtime, contextMenus: { onClicked:{addListener: f => onMenu = f} },
    windows: {create: async data => { dest = data.url; }},
    tabs: {sendMessage: async (...args) => {sent = args; throw new Error('no receiver');}} };
  vm.runInNewContext(source('worker.js'), {chrome, crypto, setTimeout(){}});
  await onMenu({menuItemId:'translate-to-zh',selectionText:'Still',frameId:9},{id:7});
  assert.equal(sent[0],7);
  assert.equal(sent[2].frameId,9);
  assert.ok(!dest.includes('Still'));
  const request = {type:'take-selection',token:dest.split('#')[1]};
  const replies = [];
  for (const url of ['https://example.test',dest,dest]) {
    onMessage(request,{id:runtime.id,url},value => replies.push(value));
  }
  assert.deepEqual(replies,['Still','']);
});

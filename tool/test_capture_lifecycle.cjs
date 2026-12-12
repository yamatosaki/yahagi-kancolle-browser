'use strict';

// Run the injected script in isolation. All requests and responses are local fixtures.
const assert = require('node:assert/strict');
const {getEventListeners} = require('node:events');
const fs = require('node:fs');
const path = require('node:path');
const {test} = require('node:test');
const vm = require('node:vm');

const source = fs.readFileSync(
  path.resolve(__dirname, '../lib/src/bridge/native_game_capture_script.dart'), 'utf8',
);
const port = '/kcsapi/api_port/port';
const battle = '/kcsapi/api_req_sortie/battle';
const quest = '/kcsapi/api_get_member/questlist';
const script = source.match(/return '''\r?\n([\s\S]+?)\r?\n''';/)[1]
  .replace('$encodedPaths', JSON.stringify([port, battle, quest]))
  .replaceAll('$captureSessionIdPlaceholder', 'offline')
  .replaceAll('__YAHAGI_BINARY_CAPTURE_ENABLED__', 'false');

function create({fetch = async () => new Response('ok')} = {}) {
  const messages = [];
  class FakeXHR extends EventTarget {
    readyState = 0;
    responseType = '';
    status = 200;
    responseText = '{"api_result":1}';
    sent = false;
    open(method, url, async = true) {
      if (method === 'bad method') throw new DOMException('invalid method', 'SyntaxError');
      this.async = async;
      this.sent = false;
      this.responseURL = url;
      if (this.readyState !== 1) {
        this.readyState = 1;
        this.dispatchEvent(new Event('readystatechange'));
      }
    }
    send() {
      if (this.sent || this.readyState !== 1) throw new DOMException('not ready', 'InvalidStateError');
      if (this.sendError) throw this.sendError;
      this.sent = true;
      if (!this.async) this.finish();
    }
    finish() {
      this.sent = false;
      this.readyState = 4;
      this.dispatchEvent(new Event('readystatechange'));
      this.dispatchEvent(new Event('load'));
      this.dispatchEvent(new Event('loadend'));
    }
  }
  const ctx = {
    URL, URLSearchParams, FormData, Request, fetch, XMLHttpRequest: FakeXHR,
    performance: {timeOrigin: 12345}, location: {href: 'https://example.invalid/'},
    YahagiNativeCapture: {postMessage(m) { messages.push(JSON.parse(m)); }},
  };
  ctx.window = ctx;
  vm.runInNewContext(script, ctx);
  return {ctx, messages, x: new FakeXHR()};
}

const captures = messages => messages.map(m => [m.path, m.requestParams.api_deck_id]);

test('a multipart Request keeps only form text and leaves the original stream intact', async () => {
  const form = new FormData();
  form.set('api_deck_id', '3');
  form.set('api_token', 'private-marker');
  form.set('api_starttime', 'time-marker');
  form.set('attachment', new Blob(['file-marker']), 'file.txt');
  const input = new Request('https://example.invalid' + battle, {method: 'POST', body: form});
  const {ctx, messages} = create({fetch: async request => {
    const original = await request.formData();
    assert.equal(original.get('api_deck_id'), '3');
    assert.equal(await original.get('attachment').text(), 'file-marker');
    return new Response('ok');
  }});
  assert.equal(await (await ctx.fetch(input)).text(), 'ok');
  for (let i = 0; i < 100 && !messages.length; i++) await new Promise(setImmediate);
  assert.deepEqual(messages.map(m => m.requestParams), [{api_deck_id: '3'}]);
});

for (const mode of ['request', 'fetch', 'xhr']) {
  test(mode + ' excludes non-form payloads from request metadata', async () => {
    for (const body of [
      JSON.stringify({api_token: 'private-marker', api_starttime: 'time-marker'}),
      'ordinary text containing a private-marker',
      '--boundary\r\nContent-Disposition: form-data; name="api_token"\r\n\r\nprivate-marker\r\n--boundary--',
    ]) {
      const {ctx, messages, x} = create();
      if (mode === 'xhr') {
        x.open('POST', battle);
        x.send(body);
        x.finish();
      } else {
        const init = {method: 'POST', body};
        const response = mode === 'request'
          ? await ctx.fetch(new Request('https://example.invalid' + battle, init))
          : await ctx.fetch(battle, init);
        assert.equal(await response.text(), 'ok');
      }
      for (let i = 0; i < 100 && !messages.length; i++) await new Promise(setImmediate);
      assert.deepEqual(messages.map(m => m.requestParams), [{}]);
    }
  });
}

test('a failed duplicate send cannot publish a second response or replace its parameters', () => {
  const {x, messages} = create();
  x.open('POST', battle);
  x.send('api_deck_id=1');
  assert.throws(() => x.send('api_deck_id=2'), {name: 'InvalidStateError'});
  x.finish();
  assert.deepEqual(captures(messages), [[battle, '1']]);
});

test('a replacement open before completion retires the abandoned capture listener', () => {
  const {x, messages} = create();
  x.open('POST', port);
  x.send('api_deck_id=1');
  x.open('POST', battle);
  x.send('api_deck_id=2');
  x.finish();
  assert.deepEqual(captures(messages), [[battle, '2']]);
});

test('a normal completed object can be reused, including the same URL', () => {
  const {x, messages} = create();
  for (let i = 0; i < 3; i++) {
    x.open('POST', battle);
    x.send('api_deck_id=' + i);
    x.finish();
  }
  assert.deepEqual(messages.map(m => m.requestParams.api_deck_id), ['0', '1', '2']);
});

test('a failed open preserves an in-flight request including its method and fallback URL', () => {
  const {x, messages} = create();
  x.open('POST', port);
  x.send('api_deck_id=1');
  assert.throws(() => x.open('bad method', battle), {name: 'SyntaxError'});
  x.responseURL = '';
  x.finish();
  assert.deepEqual(captures(messages), [[port, '1']]);
  assert.equal(messages[0].method, 'POST');
});

test('a synchronous send error leaves no observer on retry and propagates unchanged', () => {
  const {x, messages} = create();
  x.open('POST', battle);
  x.sendError = new TypeError('fixture');
  assert.throws(() => x.send('api_deck_id=1'), e => e === x.sendError);
  assert.equal(getEventListeners(x, 'loadend').length, 0);
  x.sendError = null;
  x.send('api_deck_id=2');
  x.finish();
  assert.deepEqual(captures(messages), [[battle, '2']]);
});

test('reopen without sending releases old listeners and keeps the game listener', () => {
  const {x, messages} = create();
  let gameEvents = 0;
  x.addEventListener('loadend', () => gameEvents++);
  for (let i = 0; i < 20; i++) {
    x.open('POST', battle);
    x.send('api_deck_id=' + i);
    x.open('GET', '/outside');
    assert.equal(getEventListeners(x, 'loadend').length, 1);
  }
  x.send();
  x.finish();
  assert.equal(gameEvents, 1);
  assert.deepEqual(messages, []);
});

test('a send during OPENED can finish synchronously before open returns', () => {
  const {x, messages} = create();
  x.addEventListener('readystatechange', () => x.send('api_deck_id=3'), {once: true});
  x.open('POST', battle, false);
  assert.deepEqual(captures(messages), [[battle, '3']]);
  assert.equal(getEventListeners(x, 'loadend').length, 0);
});

test('a nested open during OPENED owns a later send', () => {
  const {x, messages} = create();
  x.addEventListener('readystatechange', () => x.open('POST', battle), {once: true});
  x.open('GET', '/outside');
  x.send('api_deck_id=4');
  x.finish();
  assert.deepEqual(captures(messages), [[battle, '4']]);
  assert.equal(messages[0].method, 'POST');
});

for (const event of ['readystatechange', 'load', 'loadend']) {
  test('reuse from ' + event + ' retains both completed bodies and their parameters', () => {
    const {x, messages} = create();
    x.open('POST', port);
    x.addEventListener(event, () => {
      x.open('POST', battle);
      x.responseText = '';
      x.send('api_deck_id=2');
    }, {once: true});
    x.send('api_deck_id=1');
    x.responseText = 'first';
    x.finish();
    assert.deepEqual(captures(messages), [[port, '1']]);
    x.responseText = 'second';
    x.finish();
    assert.deepEqual(captures(messages), [[port, '1'], [battle, '2']]);
    assert.deepEqual(messages.map(m => m.responseBody), ['first', 'second']);
    assert.equal(getEventListeners(x, 'loadend').length, 0);
  });
}

test('XHR rechecks the actual URL and the current path set on completion', () => {
  const {x, messages, ctx} = create();
  for (const actual of ['/outside', battle, port]) {
    x.open('POST', port);
    x.send('api_deck_id=5');
    x.responseURL = actual;
    if (actual === port) ctx.__yahagiTargetPaths.delete(port);
    x.finish();
  }
  assert.deepEqual(captures(messages), [[battle, '5']]);
});

test('failure cloning a mod-provided original must not reject the game fetch', async () => {
  const gameResponse = new Response('game');
  const original = new Response('used');
  await original.text();
  const {ctx, messages} = create({fetch: async () => gameResponse});
  ctx.__yahagiModOriginalResponses = {fetch: () => original};
  const result = await ctx.fetch(battle, {method: 'POST'});
  assert.equal(result, gameResponse);
  assert.equal(await result.text(), 'game');
  assert.equal(messages.length, 0);
});

test('a rejected game fetch preserves the original error', async () => {
  const cause = new Error('offline');
  const {ctx, messages} = create({fetch: () => Promise.reject(cause)});
  await assert.rejects(ctx.fetch(battle, {method: 'POST'}), e => e === cause);
  assert.equal(messages.length, 0);
});

test('a real already-read Request remains a Promise rejection, not a synchronous wrapper throw', async () => {
  const input = new Request('https://example.invalid' + battle, {method: 'POST', body: 'data'});
  await input.text();
  const cause = new TypeError('used');
  let calls = 0;
  const {ctx, messages} = create({fetch: () => { calls++; return Promise.reject(cause); }});
  const result = ctx.fetch(input);
  await assert.rejects(result, e => e === cause);
  assert.equal(calls, 1);
  assert.equal(messages.length, 0);
});

test('the original fetch can still throw synchronously and is never retried', () => {
  const cause = new Error('offline');
  let calls = 0;
  const {ctx} = create({fetch: () => { calls++; throw cause; }});
  assert.throws(() => ctx.fetch(battle), e => e === cause);
  assert.equal(calls, 1);
});

test('mod lookup failure cannot mask a readable game response', async () => {
  const {ctx, messages} = create();
  ctx.__yahagiModOriginalResponses = {fetch() { throw new Error('fixture'); }};
  assert.equal(await (await ctx.fetch(battle)).text(), 'ok');
  assert.deepEqual(messages, []);
});

test('fetch keeps the request path and rechecks the current path set after resolution', async () => {
  const {ctx, messages} = create({fetch: async () => {
    const response = new Response('ok');
    Object.defineProperty(response, 'url', {value: 'https://example.invalid' + port});
    return response;
  }});
  const first = new Request('https://example.invalid' + battle, {method: 'POST', body: 'api_deck_id=6'});
  assert.equal(await (await ctx.fetch(first)).text(), 'ok');
  await new Promise(setImmediate);
  const pending = ctx.fetch(battle);
  ctx.__yahagiTargetPaths.delete(battle);
  assert.equal(await (await pending).text(), 'ok');
  await new Promise(setImmediate);
  assert.deepEqual(captures(messages), [[battle, '6']]);
});

test('a broken capture listener hook leaves the original send and return intact', () => {
  const {x, messages} = create();
  x.open('POST', battle);
  x.addEventListener = () => { throw new Error('cannot observe'); };
  assert.equal(x.send('api_deck_id=6'), undefined);
  assert.equal(x.sent, true);
  x.finish();
  assert.deepEqual(messages, []);
});

test('an unreadable init property still delegates to the original fetch', async () => {
  const cause = new Error('original');
  const {ctx, messages} = create({fetch: () => Promise.reject(cause)});
  const init = {get method() { throw new Error('cannot observe'); }};
  await assert.rejects(ctx.fetch(port, init), e => e === cause);
  assert.deepEqual(messages, []);
});

for (const transport of ['xhr', 'fetch']) {
  for (const Body of [URLSearchParams, FormData]) {
    test(transport + ' captures ' + Body.name + ' fields as sent', async () => {
      const {ctx, messages, x} = create();
      const body = new Body();
      body.set('api_deck_id', '1');
      body.set('api_token', 'fixture');
      body.set('api_starttime', '123');
      if (Body === FormData) body.set('file', new Blob(['fixture']));
      if (transport === 'xhr') {
        x.open('POST', battle);
        x.send(body);
        body.set('api_deck_id', '2');
        x.finish();
      } else {
        const pending = ctx.fetch(battle, {method: 'POST', body});
        body.set('api_deck_id', '2');
        await pending;
      }
      await new Promise(setImmediate);
      assert.deepEqual(messages.map(m => m.requestParams), [{api_deck_id: '1'}]);
    });
  }

  test(transport + ' snapshots a mutable URL at fetch or open', async () => {
    const {ctx, messages, x} = create();
    const url = new URL(battle, ctx.location.href);
    const body = 'api_deck_id=1';
    if (transport === 'xhr') {
      x.open('POST', url);
      url.pathname = '/outside';
      x.send(body);
      x.responseURL = '';
      x.finish();
    } else {
      const pending = ctx.fetch(url, {method: 'POST', body});
      url.pathname = port;
      await pending;
    }
    await new Promise(setImmediate);
    assert.deepEqual(captures(messages), [[battle, '1']]);
  });

  test(transport + ' parses ordinary URLs only on dispatch and completion, without quest clock reads', async () => {
    const {ctx, messages, x} = create();
    const work = {urls: 0, clock: 0};
    ctx.URL = class extends URL {
      constructor(...args) { super(...args); work.urls++; }
    };
    ctx.Date = class extends Date {
      static now() { work.clock++; return 50000; }
    };
    for (const id of [1, 2, 3]) {
      const url = battle + '?v=' + id;
      const body = 'api_deck_id=' + id;
      if (transport === 'xhr') {
        x.open('POST', url);
        x.send(body);
        x.finish();
      } else {
        await ctx.fetch(url, {method: 'POST', body});
      }
    }
    await new Promise(setImmediate);
    assert.deepEqual(captures(messages), [[battle, '1'], [battle, '2'], [battle, '3']]);
    assert.deepEqual(work, {urls: 6, clock: 0});
  });
}

test('a delayed full quest snapshot rechecks the path set just before publication', async () => {
  let release;
  const {ctx, messages, x} = create({
    fetch: () => new Promise(resolve => { release = resolve; }),
  });
  x.open('POST', quest);
  x.send('api_token=fixture&api_page_no=1');
  x.finish();
  assert.equal(typeof release, 'function');
  ctx.__yahagiTargetPaths.delete(quest);
  release(new Response('{"api_result":1,"api_data":{"api_count":0,"api_exec_count":0,"api_list":[]}}'));
  await new Promise(setImmediate);
  assert.equal(messages.length, 1);
  assert.equal(messages[0].path, quest);
  assert.deepEqual(messages[0].requestParams, {api_page_no: '1'});
});

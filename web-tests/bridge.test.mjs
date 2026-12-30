import assert from 'node:assert/strict';
import { test } from 'node:test';
import { nativeTools, systemPrompt } from '../docs/bridge.js';

function fakeHandler(reply) {
  const sent = [];
  return { sent, postMessage: async (message) => { sent.push(message); return reply(message); } };
}

test('a call reaches the app with its arguments as JSON', async () => {
  const handler = fakeHandler(() => 'Done.');
  const result = await nativeTools(handler).callTool('add_expense', { title: 'Tea', amount: 20 }, { callId: 'c1' });
  assert.equal(result, 'Done.');
  assert.deepEqual(handler.sent, [
    { type: 'call', callId: 'c1', name: 'add_expense', arguments: '{"title":"Tea","amount":20}' },
  ]);
});

test('the reason the app gives reaches the model', async () => {
  const handler = fakeHandler(() => { throw new Error('The argument title is missing.'); });
  await assert.rejects(nativeTools(handler).callTool('add_expense', {}), /title is missing/);
});

test('Stop closes the confirmation the app is showing', async () => {
  let finish;
  const handler = fakeHandler((message) => (message.type === 'call' ? new Promise((done) => { finish = done; }) : null));
  const stop = new AbortController();
  const call = nativeTools(handler).callTool('delete_expense', { id: '1' }, { signal: stop.signal, callId: 'c2' });
  stop.abort();
  assert.deepEqual(handler.sent.at(-1), { type: 'cancel', callId: 'c2' });
  finish('declined');
  await call;
});

test('a call stopped before it starts never reaches the app', async () => {
  const handler = fakeHandler(() => 'Done.');
  await assert.rejects(nativeTools(handler).callTool('add_expense', {}, { signal: AbortSignal.abort() }));
  assert.equal(handler.sent.length, 0);
});

test('the prompt states the local day', () => {
  assert.match(systemPrompt(new Date(2026, 0, 5, 23, 59)), /Today is 2026-01-05\./);
});

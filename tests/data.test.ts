import assert from 'node:assert/strict';
import { mkdir, mkdtemp, readFile, readdir, rm, writeFile } from 'node:fs/promises';
import { createServer, type Server } from 'node:http';
import type { AddressInfo } from 'node:net';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { after, before, test } from 'node:test';
import { createApi } from '../server/api.ts';
import { createStore } from '../server/data.ts';
import { restore } from '../src/store.ts';

let dir: string, server: Server, url: string;
before(async () => {
  dir = await mkdtemp(join(tmpdir(), 'companion-'));
  await mkdir(join(dir, 'music'));
  await writeFile(join(dir, 'music', '가수 - 노래.mp3'), '0123456789');
  await writeFile(join(dir, 'music', '메모.txt'), 'x');
  await writeFile(join(dir, '비밀.mp3'), 'x');
  const api = createApi({ store: createStore(dir), chat: async () => {} });
  server = createServer((req, res) => void api(req, res));
  await new Promise<void>((r) => server.listen(0, '127.0.0.1', r));
  url = `http://127.0.0.1:${(server.address() as AddressInfo).port}`;
});
after(async () => {
  server.close();
  await rm(dir, { recursive: true });
});

const put = (body: unknown, headers: Record<string, string> = {}) => fetch(`${url}/api/data`, { method: 'PUT', headers: { 'Content-Type': 'application/json', ...headers }, body: JSON.stringify(body) });
const get = async () => (await fetch(`${url}/api/data`)).json();

test('저장하고 다시 읽는다. 먼저 저장된 기록을 덮어쓰지 않는다', async () => {
  const empty = await get();
  assert.deepEqual([empty.rev, empty.data], [0, null]);
  assert.deepEqual(empty.tracks, [{ file: '가수 - 노래.mp3', title: '노래', artist: '가수' }]);
  const data = { ...restore(null), affection: 10 };
  assert.deepEqual(await (await put({ rev: 0, data })).json(), { rev: 1 });
  const late = await put({ rev: 0, data: { ...data, affection: 1 } });
  assert.equal(late.status, 409);
  assert.equal((await late.json()).data.affection, 10);
  assert.equal((await get()).data.affection, 10);
});

test('동시에 저장하면 하나만 성공한다', async () => {
  const { rev } = await get();
  const codes = await Promise.all([1, 2, 3].map(async (n) => (await put({ rev, data: { ...restore(null), affection: n } })).status));
  assert.deepEqual(codes.toSorted(), [200, 409, 409]);
});

test('잘못된 저장 요청과 다른 사이트의 요청은 거절한다', async () => {
  assert.equal((await put({ rev: 'x', data: {} })).status, 400);
  assert.equal((await put({ rev: 0, data: { version: 9 } })).status, 400);
  assert.equal((await put(null)).status, 400);
  assert.equal((await put({ rev: 0, data: restore(null) }, { Origin: 'https://evil.example' })).status, 403);
  assert.equal((await fetch(`${url}/api/data`, { method: 'DELETE' })).status, 405);
  assert.equal((await fetch(`${url}/api/none`)).status, 404);
});

test('기억을 지우면 직전 저장본에서도 지워진다', async () => {
  const secret = { ...restore(null), memories: [{ id: 'm', text: '지울 이야기', at: 1 }] };
  await put({ rev: (await get()).rev, data: secret });
  await put({ rev: (await get()).rev, data: secret });
  assert.match(await readFile(join(dir, 'companion.json.bak'), 'utf8'), /지울 이야기/);
  await put({ rev: (await get()).rev, data: restore(null), forget: true });
  for (const name of await readdir(dir)) if (name.startsWith('companion')) assert.doesNotMatch(await readFile(join(dir, name), 'utf8'), /지울 이야기/, name);
});

test('깨진 파일은 남겨 두고 직전 저장본으로 되돌린다', async () => {
  const { rev } = await get();
  await put({ rev, data: { ...restore(null), affection: 77 } });
  await put({ rev: rev + 1, data: { ...restore(null), affection: 78 } });
  await writeFile(join(dir, 'companion.json'), '{깨짐');
  assert.equal((await get()).data.affection, 77);
  assert.ok((await readdir(dir)).some((n) => n.startsWith('companion.broken-')));
});

test('음악은 일부만 받을 수 있고, 폴더 밖의 파일은 주지 않는다', async () => {
  const music = (name: string, headers = {}) => fetch(`${url}/api/music/${encodeURIComponent(name)}`, { headers });
  const part = await music('가수 - 노래.mp3', { Range: 'bytes=2-4' });
  assert.deepEqual([part.status, part.headers.get('content-range'), await part.text()], [206, 'bytes 2-4/10', '234']);
  assert.equal(await (await music('가수 - 노래.mp3', { Range: 'bytes=-3' })).text(), '789');
  assert.equal((await music('가수 - 노래.mp3', { Range: 'bytes=50-' })).status, 416);
  assert.equal(await (await music('가수 - 노래.mp3')).text(), '0123456789');
  for (const name of ['../비밀.mp3', '메모.txt', '../companion.json']) assert.equal((await music(name)).status, 404, name);
});

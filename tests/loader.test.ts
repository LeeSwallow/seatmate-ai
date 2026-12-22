import assert from 'node:assert/strict';
import test from 'node:test';
import { Loader, type Progress, type Step } from '../src/loading/loader.ts';

const step = (id: string, run: Step['run'] = () => {}, more: Partial<Step> = {}): Step => ({ id, label: id, weight: 1, run, ...more });

test('묶음은 차례로, 묶음 안의 일은 함께 한다', async () => {
  const log: string[] = [];
  const slow = (id: string) => async () => {
    log.push(`${id} 시작`);
    await new Promise((done) => setTimeout(done, 5));
    log.push(`${id} 끝`);
  };
  await new Loader(() => {}).run([[step('a', slow('a')), step('b', slow('b'))], [step('c', slow('c'))]]);
  assert.deepEqual(log, ['a 시작', 'b 시작', 'a 끝', 'b 끝', 'c 시작', 'c 끝']);
});

test('막대는 무게대로 차고 뒤로 가지 않으며 끝에는 가득 찬다', async () => {
  const seen: number[] = [];
  await new Loader((p) => seen.push(p.ratio)).run([[step('a', (report) => [0.5, 0.2, 0.8].forEach((r) => report(r)), { weight: 3 })], [step('b')]]);
  assert.deepEqual(seen, seen.toSorted((a, b) => a - b));
  assert.ok(seen.includes(0.375));
  assert.equal(seen.at(-1), 1);
});

test('지금 하는 일과 받은 양을 알려 준다', async () => {
  const seen: Progress[] = [];
  await new Loader((p) => seen.push(structuredClone(p))).run([[step('small'), step('big', (report) => report(0.5, '7.6 / 15.3MB'), { weight: 9 })]]);
  assert.ok(seen.some((p) => p.current?.id === 'big' && p.current.detail === '7.6 / 15.3MB'));
  assert.equal(seen.at(-1)?.current, null);
});

test('없어도 되는 일이 실패하면 건너뛰고, 꼭 필요한 일이 실패하면 멈춘다', async () => {
  const broken = () => Promise.reject(new Error('없음'));
  const { items, skipped } = await new Loader(() => {}).run([[step('a', broken, { optional: true })], [step('b')]]);
  assert.deepEqual(items.map((i) => i.state), ['failed', 'done']);
  assert.ok(skipped.has('a'));
  let ran = false;
  await assert.rejects(new Loader(() => {}).run([[step('a', broken)], [step('b', () => (ran = true))]]));
  assert.equal(ran, false);
});

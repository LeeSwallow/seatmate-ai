import assert from 'node:assert/strict';
import test from 'node:test';
import { Rub } from '../src/app/rub.ts';

const drag = (rub: Rub, dx: number, dy = 0, steps = 10) => {
  let strokes = 0;
  for (let i = 0; i < steps; i++) if (rub.move(dx / steps, dy / steps)) strokes += 1;
  return strokes;
};

test('한 방향으로만 끌면 쓰다듬은 것이 아니다', () => {
  const rub = new Rub(24);
  drag(rub, 300);
  assert.equal(rub.strokes, 0);
});

test('방향을 바꿔 가며 문지르면 쓸어 준 횟수를 센다', () => {
  const rub = new Rub(24);
  for (const dx of [60, -60, 60, -60]) drag(rub, dx);
  assert.equal(rub.strokes, 3);
});

test('위아래로 쓸어도 센다', () => {
  const rub = new Rub(24);
  for (const dy of [50, -50, 50]) drag(rub, 0, dy);
  assert.equal(rub.strokes, 2);
});

test('손이 떨리는 정도로는 세지 않는다', () => {
  const rub = new Rub(24);
  for (let i = 0; i < 40; i++) rub.move(i % 2 ? 3 : -3, 0);
  assert.equal(rub.strokes, 0);
});

test('쓸다가 조금 흔들려도 한 번으로 센다', () => {
  const rub = new Rub(24);
  for (const dx of [30, -2, 30, -60]) drag(rub, dx, 0, 1);
  assert.equal(rub.strokes, 1);
});

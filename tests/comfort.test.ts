import assert from 'node:assert/strict';
import { test } from 'node:test';
import { Comfort } from '../src/app/comfort.ts';
import { PET, meltOf } from '../src/config/motion.ts';

const stroked = (close: number, times: number) => {
  const comfort = new Comfort();
  let value = 0;
  for (let i = 0; i < times; i++) value = comfort.stroke(close, i * 250);
  return value;
};

test('쓸어 줄수록 편안해진다', () => {
  assert.ok(stroked(1, 1) > 0);
  assert.ok(stroked(1, 3) > stroked(1, 1));
});

test('처음 만난 사이에서는 어색해서 조금만 오르고, 눈을 감지 않는다', () => {
  const value = stroked(0, 40);
  assert.equal(value, PET.shy);
  assert.equal(meltOf(value), 0);
});

test('가장 가까운 사이에서는 끝까지 마음을 놓는다', () => {
  assert.equal(stroked(1, 40), 1);
  assert.equal(meltOf(1), 1);
});

test('가까울수록 빨리 편안해진다', () => {
  assert.ok(stroked(1, 2) > stroked(0.34, 2));
});

test('손을 떼면 천천히 가라앉고, 얹고 있는 동안은 그대로다', () => {
  const comfort = new Comfort();
  for (let i = 0; i < 40; i++) comfort.stroke(1, 0);
  assert.equal(comfort.at(60_000), 1, '손을 얹은 채 멈춰 있으면 줄지 않는다');
  comfort.leave(60_000);
  const soon = comfort.at(61_000);
  assert.ok(soon < 1 && soon > 0);
  assert.equal(comfort.at(60_000 + 1000 / PET.fade + 1), 0);
});

test('다시 쓰다듬으면 남은 만큼에서 이어진다', () => {
  const comfort = new Comfort();
  for (let i = 0; i < 40; i++) comfort.stroke(1, 0);
  comfort.leave(0);
  const left = comfort.at(1000);
  assert.ok(comfort.stroke(1, 1000) > left);
  assert.equal(comfort.at(5000), comfort.at(1000), '다시 얹은 뒤에는 줄지 않는다');
});

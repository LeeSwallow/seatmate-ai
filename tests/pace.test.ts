import assert from 'node:assert/strict';
import test from 'node:test';
import { PACE } from '../src/config/film.ts';
import { Pace } from '../src/stage/pace.ts';

const run = (pace: Pace, gap: number, seconds: number) => {
  for (let t = 0; t < seconds; t += gap) pace.update(gap);
};

test('느린 화면이 이어지면 한 단계씩 낮추고 가장 낮은 단계에서 멈춘다', () => {
  const pace = new Pace();
  run(pace, 1 / 60, 30);
  assert.equal(pace.level, 0);
  run(pace, 0.09, PACE.down + 1);
  assert.equal(pace.level, 1);
  run(pace, 0.09, 60);
  assert.equal(pace.level, PACE.levels.length - 1);
});

test('한두 장면만 늦거나 다른 탭에 다녀온 것으로는 낮추지 않는다', () => {
  const pace = new Pace();
  for (let i = 0; i < 50; i++) {
    run(pace, 1 / 60, 0.5);
    pace.update(0.2);
    pace.update(30);
  }
  assert.equal(pace.level, 0);
});

test('오래 여유로우면 되돌린다', () => {
  const pace = new Pace();
  run(pace, 0.09, PACE.down + 1);
  run(pace, 1 / 60, PACE.up);
  assert.equal(pace.level, 1);
  run(pace, 1 / 60, PACE.up * 2);
  assert.equal(pace.level, 0);
});

import assert from 'node:assert/strict';
import { test } from 'node:test';
import { Machine } from '../src/core/machine.ts';
import { MachineManager } from '../src/core/manager.ts';
import { Spring } from '../src/core/spring.ts';
import { createActivity } from '../src/character/activity.ts';
import { Gaze } from '../src/character/gaze.ts';
import { GesturePlayer } from '../src/character/gestures.ts';
import { Typist } from '../src/character/typist.ts';
import { GAZE } from '../src/config/motion.ts';
import { GESTURES } from '../src/config/poses.ts';

const door = () => new Machine<'open' | 'shut', 'PUSH' | 'PULL'>('door', '문', 'shut', {
  shut: { label: '닫힘', on: { PULL: 'open' } },
  open: { label: '열림', on: { PUSH: 'shut' }, after: { time: 2, to: 'shut' } },
});
const run = (seconds: number, step: (dt: number) => void) => {
  for (let i = 0; i < seconds * 30; i++) step(1 / 30);
};

test('표에 있는 사건만 상태를 바꾸고, 시간이 지나면 저절로 넘어간다', () => {
  const m = door();
  assert.equal(m.send('PUSH'), false);
  assert.equal(m.state, 'shut');
  assert.equal(m.send('PULL'), true);
  m.update(1.9);
  assert.equal(m.state, 'open');
  m.update(0.2);
  assert.equal(m.state, 'shut');
});

test('멈춘 머신은 사건과 시간에 반응하지 않고, 강제로만 옮긴다', () => {
  const m = door();
  m.frozen = true;
  assert.equal(m.send('PULL'), false);
  m.force('open');
  m.update(10);
  assert.equal(m.state, 'open');
});

test('Manager는 모든 머신의 변화를 기록하고 이름이 겹치면 막는다', () => {
  const all = new MachineManager();
  const m = all.add(door());
  m.send('PULL');
  assert.deepEqual(all.log.map(({ machine, from, to, by }) => ({ machine, from, to, by })), [{ machine: 'door', from: 'shut', to: 'open', by: 'PULL' }]);
  assert.throws(() => all.add(door()));
});

test('일하다 말하면 대답이 끝난 뒤 다시 일로 돌아간다', () => {
  const m = createActivity(new MachineManager());
  m.send('WORK');
  m.send('SPEAK');
  assert.equal(m.state, 'answering');
  m.send('HUSH');
  assert.equal(m.state, 'working');
});

test('일할 때 글쇠를 치면 키보드를 보고, 읽을 때는 화면을 본다', () => {
  const gaze = new Gaze(new MachineManager());
  gaze.machine.send('WORK');
  gaze.update(0.03, { shy: false, busy: false, typing: true });
  assert.equal(gaze.current, 'keys');
  gaze.update(0.03, { shy: false, busy: false, typing: false });
  assert.equal(gaze.current, 'work');
});

test('집중 중에는 정해진 시간이 지나야 힐끔 보고, 눈이 마주치면 들킨다', () => {
  const gaze = new Gaze(new MachineManager());
  const idle = { shy: false, busy: false };
  gaze.machine.send('WORK');
  run(GAZE.untilGlance[0] - 1, (dt) => gaze.update(dt, idle));
  assert.equal(gaze.machine.state, 'screen');
  let seen = false;
  run(GAZE.untilGlance[1] - GAZE.untilGlance[0] + 2, (dt) => {
    gaze.update(dt, idle);
    if (gaze.machine.is('glance')) {
      seen = true;
      gaze.machine.send('NOTICE');
    }
  });
  assert.ok(seen);
});

test('말하는 동안에는 딴 데를 보지 않고, 쉬는 눈짓에는 몸이 따라가지 않는다', () => {
  const gaze = new Gaze(new MachineManager());
  run(60, (dt) => {
    gaze.update(dt, { shy: false, busy: true });
    assert.equal(gaze.current, 'user');
  });
  let drifted = false;
  run(60, (dt) => {
    gaze.update(dt, { shy: false, busy: false });
    if (gaze.machine.is('drift')) {
      drifted = true;
      assert.equal(gaze.body.label, '나');
    }
  });
  assert.ok(drifted);
});

test('몸짓은 시간이 지나면 쉬는 자세로 돌아온다', () => {
  const player = new GesturePlayer(new MachineManager());
  player.play('nod');
  assert.equal(player.current, 'nod');
  run(GESTURES.nod.time! + 0.1, (dt) => player.machine.update(dt));
  assert.equal(player.current, 'none');
  player.play('chin_rest');
  player.play('none');
  assert.equal(player.machine.state, 'rest');
});

test('타자는 치다가 멈추기를 되풀이하고, 손을 떼면 바로 그친다', () => {
  const typist = new Typist(new MachineManager());
  const states = new Set<string>();
  run(40, (dt) => {
    typist.update(dt, true);
    states.add(typist.machine.state);
  });
  assert.ok(states.has('burst') && states.has('gap'));
  typist.update(1 / 30, false);
  assert.equal(typist.machine.state, 'off');
});

test('스프링은 튀어 나가거나 목표를 지나치지 않는다', () => {
  for (const dt of [1 / 60, 1 / 30, 0.1, 1]) {
    const s = new Spring();
    const first = s.to(1, 8, dt);
    if (dt <= 1 / 30) assert.ok(first < 0.05, `처음 움직임 ${first}`);
    for (let i = 0; i < 200; i++) assert.ok(s.to(1, 8, dt) <= 1.0001);
    assert.ok(Math.abs(s.value - 1) < 0.001);
  }
});

import assert from 'node:assert/strict';
import { test } from 'node:test';
import { controlsMachine, flowMachine, micMachine, sessionMachine, talkMachine, viewMachine } from '../src/app/machines.ts';
import { TIME } from '../src/constants.ts';
import { Bus } from '../src/core/bus.ts';
import { MachineManager } from '../src/core/manager.ts';

const all = () => [sessionMachine('idle'), viewMachine(), talkMachine(), flowMachine(), micMachine(), controlsMachine()];

test('모든 표는 있는 상태로만 이어지고, 들어가서 못 나오는 상태가 없다', () => {
  for (const m of all()) {
    const states = Object.keys(m.table);
    for (const [name, row] of Object.entries(m.table) as [string, { on?: Record<string, string>; after?: { to: string } }][]) {
      const next = [...Object.values(row.on ?? {}), ...(row.after ? [row.after.to] : [])];
      for (const to of next) assert.ok(states.includes(to), `${m.name}: ${name} → ${to}`);
      assert.ok(next.some((to) => to !== name), `${m.name}: ${name}에서 나갈 길이 없다`);
    }
  }
});

test('이름이 겹치지 않아 한 Manager에 모두 모인다', () => {
  const manager = new MachineManager();
  for (const m of all()) manager.add(m as never);
  assert.equal(manager.all.length, 6);
});

test('그만하기는 한 번 되묻고, 가만히 있으면 집중으로 돌아간다', () => {
  const m = sessionMachine('focus');
  assert.equal(m.send('QUIT'), false);
  m.send('ARM');
  m.update(TIME.quitArmed / 1000 + 0.1);
  assert.equal(m.state, 'focus');
  m.send('ARM');
  m.send('QUIT');
  assert.equal(m.state, 'idle');
});

test('되묻는 사이에 시간이 다 되어도 집중은 완료로 끝난다', () => {
  const m = sessionMachine('focus');
  m.send('ARM');
  m.send('DONE');
  assert.equal(m.state, 'wrapup');
  m.send('SETTLED');
  assert.equal(m.state, 'rest');
});

test('새로 집중을 시작한 뒤에 늦게 끝난 이야기는 아무 일도 하지 않는다', () => {
  const m = sessionMachine('wrapup');
  m.send('START');
  assert.equal(m.send('SETTLED'), false);
  assert.equal(m.state, 'focus');
});

test('마우스를 움직이는 동안에는 버튼이 사라지지 않는다', () => {
  const m = controlsMachine();
  m.send('WAKE');
  m.update(2);
  m.renew();
  m.update(2);
  assert.equal(m.state, 'awake');
  m.update(1);
  assert.equal(m.state, 'asleep');
});

test('소식은 등록한 순서대로, 그 이름을 듣는 쪽에만 간다', () => {
  const bus = new Bus<{ a: number; b: void }>();
  const heard: string[] = [];
  bus.on('a', (n) => heard.push(`첫째 ${n}`)).on('a', (n) => heard.push(`둘째 ${n}`)).on('b', () => heard.push('b'));
  bus.emit('a', 3);
  assert.deepEqual(heard, ['첫째 3', '둘째 3']);
});

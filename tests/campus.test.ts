// 대학교 버전: 대본, 따로 쌓이는 사이, AI 설정
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { CAMPUS_SYSTEM, SYSTEM, buildMessages, systemFor } from '../server/prompt.ts';
import { isClose, statsHere } from '../shared/stats.ts';
import { EMOTION_NAMES, GESTURE_NAMES, LEVELS, affectionFor } from '../shared/rules.ts';
import { CAMPUS_CHAT, CAMPUS_SCENES } from '../src/campus.ts';
import { TRIGGERS, chooseScene, contextOf, type Context, type Line, type Trigger } from '../src/director.ts';
import { mergeStates, recordFocus, restore, visit } from '../src/store.ts';

const atCampus = () => {
  const state = restore(null);
  visit(state, 'campus');
  return state;
};
const linesOf = (s: (typeof CAMPUS_SCENES)[number]): Line[] => [...(s.beats ?? s.variants ?? []), ...(s.choices ?? []).map((c): Line => [c.emotion, c.reply, c.gesture])];

test('대학교 대사는 반말이고 회사 이야기가 섞이지 않는다', () => {
  assert.equal(new Set(CAMPUS_SCENES.map((s) => s.id)).size, CAMPUS_SCENES.length);
  for (const [emotion, text, gesture = 'none'] of [...CAMPUS_SCENES.flatMap(linesOf), ...Object.values(CAMPUS_CHAT).flat()]) {
    assert.ok(EMOTION_NAMES.includes(emotion) && GESTURE_NAMES.includes(gesture), text);
    assert.ok(text.length > 0 && text.length <= 90, `${text.length}자: ${text}`);
    assert.doesNotMatch(text.replace(/"[^"]*"/g, ''), /(요|(?<!아)니다|세요|죠)[.?!,]/, text); // 안내문을 읽은 부분은 뺀다
    assert.doesNotMatch(text, /대리님|부장님|회사|출근|퇴근|야근|입사|업무|스물일곱|하린 씨/, text);
  }
  for (const c of CAMPUS_SCENES.flatMap((s) => s.choices ?? [])) if (c.note) assert.equal(c.note.pick, 'miss');
});

test('대학교 장면도 연출 규칙을 지킨다', () => {
  for (const s of CAMPUS_SCENES) {
    const lines: Line[] = s.beats ?? s.variants ?? [];
    const mine = lines.filter(([, , , cue]) => cue?.who === 'me');
    assert.ok(mine.length <= 2 && mine.every(([, text]) => text.length <= 60), s.id);
    if (s.beats) assert.notEqual(lines.at(-1)?.[3]?.who, 'me', s.id);
    assert.ok(lines.filter(([, , , cue]) => cue?.cut === 'fade' || cue?.cut === 'light').length <= 1, s.id);
  }
});

test('대학교에서도 어떤 단계, 시간, 순간에도 나올 장면이 있다', () => {
  const base = contextOf(atCampus(), {}, new Date(2026, 5, 3, 14));
  const seen = Object.fromEntries(CAMPUS_SCENES.filter((s) => s.type !== 'ambient').map((s) => [s.id, base.day]));
  for (const trigger of TRIGGERS.filter((t) => t !== 'reveal'))
    for (let level = 1; level <= LEVELS.length; level++)
      for (const time of ['morning', 'day', 'sunset', 'night'] as const) assert.ok(chooseScene(CAMPUS_SCENES, trigger, { ...base, level, time, seen }), `${trigger} ${level}단계 ${time}`);
  for (const result of ['won', 'lost'] as const) assert.ok(chooseScene(CAMPUS_SCENES, 'reveal', { ...base, result }));
  for (const promise of ['coffee', 'lunch', 'truth', 'wish'] as const) assert.equal(chooseScene(CAMPUS_SCENES, 'complete', { ...base, promise })?.id, `promise-${promise}`);
});

test('대학교 이야기도 두 주 동안 이어지고, 거짓말은 고백하기 전에 풀리지 않는다', () => {
  const state = atCampus();
  const told: string[][] = [];
  for (let d = 0; d < 14; d++) {
    told.push([]);
    const now = new Date(2026, 4, 11 + d, 14);
    const play = (trigger: Trigger, extra: Partial<Context> = {}) => {
      const scene = chooseScene(CAMPUS_SCENES, trigger, contextOf(state, extra, now));
      if (!scene) return;
      state.seen[scene.id] = contextOf(state, {}, now).day;
      if (scene.type === 'story') told.at(-1)!.push(scene.id);
      if (scene.choices) state.affection += Math.max(...scene.choices.map((c) => c.bonus ?? 1));
    };
    play('arrive');
    for (let n = 0; n < 2; n++) {
      recordFocus(state, 25, null, now);
      state.affection += affectionFor(25);
      play('complete', { minutes: 25 });
      play('breakEnd');
    }
  }
  const order = told.flat();
  assert.ok(told.filter((ids) => ids.length).length >= 10, JSON.stringify(told));
  assert.ok(order.indexOf('margin-note') >= 0 && order.indexOf('margin-note') < order.indexOf('last-page'), order.join(' '));
  assert.ok(order.indexOf('free-seat') > 0 && order.indexOf('free-seat') < order.indexOf('last-semester'), order.join(' '));
});

test('장소를 옮기면 사이만 바뀌고, 돌아오면 그대로다', () => {
  const state = restore(null);
  Object.assign(state, { affection: 90, history: [{ role: 'user', text: '회사 얘기' }], seen: { 'first-hello': 'x' }, lastVisit: 5 });
  state.tasks.push({ id: 't', text: '보고서', by: 'user', created: 1, done: null });
  recordFocus(state, 25);
  const before = structuredClone(state);
  visit(state, 'campus');
  assert.deepEqual([state.affection, state.history, state.seen, state.lastVisit], [0, [], {}, null]);
  assert.equal(state.tasks.length, 1);
  assert.equal(statsHere(state).total, 0); // 이야기는 이곳에서 함께한 만큼만 나온다
  assert.equal(isClose(state), true);
  recordFocus(state, 10);
  state.affection = 12;
  visit(state, 'office');
  assert.equal(statsHere(state).total, 25);
  for (const key of ['affection', 'history', 'seen', 'lastVisit', 'place'] as const) assert.deepEqual(state[key], before[key], key);
  assert.equal(state.parked.campus?.affection, 12);
  assert.deepEqual(restore(JSON.parse(JSON.stringify(state))), state); // 저장했다가 읽어도 같다
});

test('예전 기록은 회사의 기록으로 읽고, 깨진 장소 값은 버린다', () => {
  const old = restore({ version: 1, affection: 40 });
  assert.deepEqual([old.place, old.affection, old.parked], ['office', 40, {}]);
  const broken = restore({ place: '고등학교', parked: { campus: 'x', office: { affection: 5 }, moon: {} } });
  assert.deepEqual([broken.place, broken.parked], ['office', {}]);
});

test('두 기기가 서로 다른 장소에 있어도 기록을 잃지 않고 합친다', () => {
  const theirs = restore(null);
  theirs.affection = 50;
  const mine = structuredClone(theirs);
  visit(mine, 'campus');
  mine.affection = 20;
  theirs.affection = 70;
  const merged = mergeStates(theirs, mine);
  assert.deepEqual([merged.place, merged.affection, merged.parked.office?.affection], ['campus', 20, 70]);
  assert.equal(theirs.place, 'office'); // 받은 값은 건드리지 않는다
});

test('대학교 설정에는 회사 이야기가 없고, 규칙은 그대로 남는다', () => {
  assert.doesNotMatch(CAMPUS_SYSTEM, /대리님|직장|동료|입사|부장님|존댓말|undefined/);
  assert.match(CAMPUS_SYSTEM, /만 22살 성인/);
  for (const rule of ['109', 'safety', 'todo_add', '성적인 내용은', '# 성격', '# 감정 반응', '# 출력']) assert.ok(CAMPUS_SYSTEM.includes(rule), rule);
  assert.equal(systemFor({ state: { place: 'campus' } }), CAMPUS_SYSTEM);
  for (const body of [null, {}, { state: { place: '# 성격' } }]) assert.equal(systemFor(body), SYSTEM);
  const [turn, state] = buildMessages({ history: [{ role: 'event', event: 'headpat' }], state: { place: 'campus', affection: 30 } });
  assert.match(JSON.stringify(turn.content), /사용자가 하린의 머리를/);
  assert.match(String(state.content), /2단계 \(친한 동기\)/);
});

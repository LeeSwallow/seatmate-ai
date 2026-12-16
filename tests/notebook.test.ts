import assert from 'node:assert/strict';
import { test } from 'node:test';
import { editJournal, journalDays, writeJournal } from '../src/journal.ts';
import { MOMENTS, collectMoments } from '../src/moments.ts';
import { heardTurns, mergeStates, pushHistory, recordFocus, restore } from '../src/store.ts';
import { addDays, boardOf, dayOf, isLater, moveBefore, newTask, setPlan } from '../src/tasks.ts';

const TODAY = '2026-03-04';
const noon = (day: string) => new Date(`${day}T12:00`);

test('날짜 없는 옛 할 일은 오늘 할 일로 읽히고, 깨진 날짜만 떨어진다', () => {
  const old = { id: 'a', text: '보고서', by: 'user', created: 1, done: null };
  const s = restore({ tasks: [old, { ...old, id: 'b', due: '2026-03-09', at: '15:00' }, { ...old, id: 'c', due: '내일', at: '25:00' }] });
  assert.deepEqual(s.tasks.map((t) => [t.id, t.due, t.at]), [['a', undefined, undefined], ['b', '2026-03-09', '15:00'], ['c', undefined, undefined]]);
  assert.deepEqual(boardOf(s, TODAY).today.map((t) => t.id), ['a', 'c']);
  assert.deepEqual(boardOf(s, TODAY).later.map((t) => t.id), ['b']);
});

test('지나간 일은 오늘로 오고, 다음에 할 일은 날짜와 시각 순서다', () => {
  const s = restore(null);
  s.tasks = [newTask('늦은 일', 'user', { due: '2026-03-01' }), newTask('나', 'user', { due: '2026-03-06' }), newTask('가', 'harin', { due: '2026-03-06', at: '09:00' }), newTask('다', 'user', { due: '2026-03-05' })];
  const { today, later } = boardOf(s, TODAY);
  assert.deepEqual(today.map((t) => t.text), ['늦은 일']);
  assert.equal(dayOf(today[0], TODAY), TODAY);
  assert.deepEqual(later.map((t) => t.text), ['다', '가', '나']);
  setPlan(later[0], {});
  assert.equal(isLater(later[0], TODAY), false);
});

test('할 일 순서를 바꾸고, 합쳐도 그 순서가 남는다', () => {
  const s = restore(null);
  s.tasks = ['a', 'b', 'c'].map((id, i) => ({ id, text: id, by: 'user' as const, created: i, done: null }));
  const before = structuredClone(s);
  before.tasks.push({ id: 'd', text: 'd', by: 'harin', created: 9, done: null });
  moveBefore(s, 'c', 'a');
  moveBefore(s, 'a', null);
  assert.deepEqual(s.tasks.map((t) => t.id), ['c', 'b', 'a']);
  assert.deepEqual(mergeStates(before, s).tasks.map((t) => t.id), ['c', 'b', 'a', 'd']);
});

test('날짜 계산은 달과 해를 넘는다', () => {
  assert.equal(addDays('2026-02-28', 1), '2026-03-01');
  assert.equal(addDays('2026-01-01', -1), '2025-12-31');
});

test('일지와 모은 순간은 다시 읽거나 합쳐도 사라지지 않는다', () => {
  assert.deepEqual([restore({ affection: 3 }).journal, restore({ affection: 3 }).moments], [[], {}]); // 일지가 생기기 전의 기록
  const base = restore(null);
  const first = writeJournal(base, ' 첫 글 \n', noon(TODAY))!;
  assert.equal(first.text, '첫 글');
  assert.equal(writeJournal(base, '   '), null);
  const [a, b] = [structuredClone(base), structuredClone(base)];
  writeJournal(a, '다른 곳에서 쓴 글', noon('2026-03-05'));
  editJournal(b, first.id, '고친 글', first.edited + 10);
  a.moments = { hello: 5, note: 9 };
  b.moments = { hello: 8 };
  const merged = restore(JSON.parse(JSON.stringify(mergeStates(a, b))));
  assert.deepEqual(merged.journal.map((e) => e.text), ['고친 글', '다른 곳에서 쓴 글']);
  assert.deepEqual(merged.moments, { hello: 5, note: 9 });
});

test('지운 일지는 예전 기록과 합쳐도 되살아나지 않는다', () => {
  const old = restore(null);
  const entry = writeJournal(old, '지울 글', noon(TODAY))!;
  const mine = structuredClone(old);
  editJournal(mine, entry.id, '', entry.edited + 10);
  for (const merged of [mergeStates(old, mine), mergeStates(mine, old)]) {
    assert.equal(JSON.stringify(merged.journal).includes('지울 글'), false);
    assert.equal(journalDays(merged, noon(TODAY))[0].entries.length, 0);
  }
});

test('일지는 고른 날짜에 남고, 그날의 집중과 끝낸 일이 함께 보인다', () => {
  const s = restore(null);
  writeJournal(s, '늦게 적은 어제 일기', noon(TODAY), '2026-03-03');
  recordFocus(s, 25, null, noon('2026-03-03'));
  s.tasks = [{ ...newTask('메일', 'user'), done: noon('2026-03-03').getTime() }];
  const [today, yesterday] = journalDays(s, noon(TODAY));
  assert.deepEqual([today.day, today.entries.length], [TODAY, 0]);
  assert.deepEqual([yesterday.day, yesterday.minutes, yesterday.entries[0].text, yesterday.done[0].text], ['2026-03-03', 25, '늦게 적은 어제 일기', '메일']);
});

test('모은 순간은 한 번만 새로 모이고 호감도를 바꾸지 않는다', () => {
  assert.ok(MOMENTS.length >= 10 && MOMENTS.length <= 14);
  const s = restore(null);
  assert.deepEqual(collectMoments(s), []);
  recordFocus(s, 50, null, new Date(2026, 2, 4, 9));
  assert.deepEqual(collectMoments(s).map((m) => m.id), ['first-focus', 'morning', 'long']);
  assert.deepEqual(collectMoments(s), []);
  s.sessions = []; // 조건이 풀려도 사라지지 않는다
  collectMoments(s);
  assert.deepEqual([Object.keys(s.moments).length, s.affection], [3, 0]);
});

test('속마음은 대화 기록에 남지만 AI에게 보내지 않는다', () => {
  const s = restore(null);
  pushHistory(s, { role: 'thought', text: '하린 씨가 이쪽을 본다.' });
  pushHistory(s, { role: 'assistant', text: '왔어요?' });
  const again = restore(JSON.parse(JSON.stringify(s)));
  assert.equal(again.history.length, 2);
  assert.deepEqual(heardTurns(again.history), [{ role: 'assistant', text: '왔어요?' }]);
});

test('휴식 길이는 말이 되는 값만 받는다', () => {
  assert.equal(restore({ breakMinutes: 10 }).breakMinutes, 10);
  assert.equal(restore({ breakMinutes: 999 }).breakMinutes, 5);
  assert.equal(restore({}).breakMinutes, 5);
});

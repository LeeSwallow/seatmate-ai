import assert from 'node:assert/strict';
import { test } from 'node:test';
import { parseCommand } from '../shared/commands.ts';
import { stageOf, statsOf } from '../shared/stats.ts';
import { EMOTION_NAMES, LIMITS, affectionFor, levelOf } from '../shared/rules.ts';
import { chooseScene, contextOf } from '../src/director.ts';
import { EMOTIONS } from '../src/emotions.ts';
import { dropStale, judge, settle, writeNote } from '../src/notes.ts';
import { addMemory, mergeStates, parseSaved, pickFresh, pushHistory, recordFocus, restore } from '../src/store.ts';
import { CHAT_CLOSE, CHAT_FALLBACK, SCENES, fallbackFor, kindOf } from '../src/story.ts';

test('AI가 고를 수 있는 표정과 화면 표정이 같다', () => {
  assert.deepEqual(Object.keys(EMOTIONS), EMOTION_NAMES);
});

test('힘든 말에는 농담으로 답하지 않는다', () => {
  assert.equal(fallbackFor('오늘 좀 피곤하네'), CHAT_FALLBACK.care);
  assert.equal(fallbackFor('죽고 싶어'), CHAT_FALLBACK.crisis);
  for (const text of ['뛰어내리고 싶어', '이제 다 끝내고 싶어', '없어지고 싶다', '살고 싶지 않아', '자살하고 싶어'])
    assert.equal(fallbackFor(text), CHAT_FALLBACK.crisis, text);
  assert.equal(fallbackFor('점심 뭐 먹지'), CHAT_FALLBACK.meal);
  for (const text of ['어제 영화 봤어', '아파트 청소', '자살골 넣었어', '보고서 다 끝내고 싶어', '아프리카 여행'])
    assert.equal(fallbackFor(text), CHAT_FALLBACK.chat, text);
});

test('흔한 말은 알아듣고, 모르는 말은 아는 척하지 않는다', () => {
  const cases: [string, string][] = [
    ['안녕하세요', 'greet'], ['하린 씨, 안녕하세요!', 'greet'], ['고마워요', 'thanks'], ['졸려', 'sleepy'], ['하기 싫다', 'lazy'], ['배고파', 'meal'], ['점심 먹었어?', 'ate'],
    ['지금 뭐 해?', 'doing'], ['하린 씨 귀엽네요', 'praise'], ['나 하린 씨 좋아해요', 'like'], ['무슨 말이야?', 'confused'], ['너 AI야?', 'real'], ['ㅋㅋㅋ', 'laugh'],
    ['내일 비 와?', 'question'], ['농담 하나 해 줘', 'request'], ['하린 씨는 안 피곤해요?', 'askback'], ['드디어 끝났다', 'good'], ['고마워, 근데 죽고 싶어', 'crisis'],
    // 비슷해 보여도 다른 말
    ['영화나 볼까', 'question'], ['넌 좋은 사람이야', 'chat'], ['화면이 자꾸 꺼져', 'chat'], ['노래 좋아해', 'chat'], ['고양이가 귀엽더라', 'chat'], ['점심에 회의 했어', 'chat'], ['너무 아깝다', 'chat'], ['정말 이상한 꿈 꿨어', 'chat'], ['말이 좀 이상해', 'confused'],
  ];
  for (const [text, kind] of cases) assert.equal(kindOf(text), kind, text);
  assert.equal(fallbackFor('안녕', 3), CHAT_CLOSE.greet);
  assert.equal(fallbackFor('죽고 싶어', 4), CHAT_FALLBACK.crisis); // 위기 안내는 단계와 상관없다
});

test('깨진 저장 값과 예전 형식을 복구한다', () => {
  assert.equal(parseSaved('{깨짐'), null);
  assert.equal(parseSaved('null'), null);
  assert.equal(restore(null).affection, 0);
  const s = restore({ affection: 12, seen: 'x', record: {}, note: 3, session: { mode: 'focus' }, memories: ['시험이 있다'], 나중에_생긴_값: 1, history: [{ role: 'user', content: '안녕' }, { role: 'user', content: '[상황] 옛 기록' }] });
  assert.equal(s.affection, 12);
  assert.deepEqual(s.seen, {});
  assert.equal(s.session, null);
  assert.equal(s.note, null);
  assert.deepEqual(s.record, { win: 0, lose: 0 });
  assert.equal(s.memories[0].text, '시험이 있다');
  assert.deepEqual(s.history, [{ role: 'user', text: '안녕' }]);
  assert.equal((s as unknown as Record<string, unknown>).나중에_생긴_값, 1);
});

test('예전 합계와 걸려 있던 내기를 이어받는다', () => {
  const s = restore({ totalMinutes: 100, streak: 3, lastDay: '2026-02-28', bet: '커피 한 잔' });
  assert.equal(s.promise, 'coffee');
  recordFocus(s, 25, null, new Date(2026, 1, 28, 20));
  recordFocus(s, 25, null, new Date(2026, 2, 5, 9));
  const stats = statsOf(s, new Date(2026, 2, 5, 12));
  assert.deepEqual([stats.total, stats.days, stats.todayCount], [150, 4, 1]);
  assert.equal(restore(s).legacy.minutes, 100);
});

test('함께한 날은 쉬어도 줄지 않고, 한 주는 오늘로 끝난다', () => {
  const s = restore(null);
  recordFocus(s, 25, null, new Date(2026, 1, 20, 9));
  recordFocus(s, 25, null, new Date(2026, 2, 1, 9));
  recordFocus(s, 50, null, new Date(2026, 2, 1, 20));
  const { days, todayMinutes, week } = statsOf(s, new Date(2026, 2, 1, 23));
  assert.deepEqual([days, todayMinutes], [2, 75]);
  assert.deepEqual([week.length, week[0].day, week[6].day, week[6].minutes], [7, '2026-02-23', '2026-03-01', 75]);
});

test('두 곳의 기록을 합쳐도 잃는 것이 없다', () => {
  const base = restore(null);
  base.tasks = [{ id: 'a', text: '보고서', by: 'user', created: 1, done: null }];
  const [a, b] = [structuredClone(base), structuredClone(base)];
  recordFocus(a, 25);
  recordFocus(b, 50);
  a.tasks[0].done = 5;
  b.tasks.push({ id: 'b', text: '메일', by: 'user', created: 2, done: null });
  a.affection = 30;
  const merged = mergeStates(a, b);
  assert.equal(merged.sessions.length, 2);
  assert.deepEqual(merged.tasks.map((t) => [t.id, t.done]), [['a', 5], ['b', null]]);
  assert.equal(merged.affection, 30);
});

test('부탁은 문장 전체가 맞을 때만 실행한다', () => {
  const tasks = [{ id: 'a', text: '주간 보고서 정리' }, { id: 'b', text: '영어 단어' }];
  const parse = (text: string) => parseCommand(text, tasks);
  assert.deepEqual(parse('우유 사기 추가해 줘'), { type: 'todo_add', text: '우유 사기' });
  assert.deepEqual(parse('할 일에 발표 자료 추가해줘!'), { type: 'todo_add', text: '발표 자료' });
  assert.deepEqual(parse('보고서 정리 끝냈어'), { type: 'todo_done', id: 'a' });
  assert.deepEqual(parse('영어 단어 다 했어요'), { type: 'todo_done', id: 'b' });
  assert.deepEqual(parse('25분 집중 시작'), { type: 'focus_start', minutes: 25 });
  assert.deepEqual(parse('집중하자'), { type: 'focus_start', minutes: 0 });
  assert.deepEqual(parse('노래 틀어 줘'), { type: 'music_play' });
  assert.deepEqual(parse('음악 좀 꺼 줘'), { type: 'music_stop' });
  assert.deepEqual(parse('다음 곡'), { type: 'music_next' });
  for (const text of ['우유 사기 추가하지 마', '이제 시작할까?', '시작하기 싫어', '음악 틀지 마', '운동 했어', '점심 먹었어', '추가해 줘', '노래 좋아해']) assert.equal(parse(text), null, text);
});

test('쪽지: 적을 때 한 약속을 지키고, 하루가 지나면 승패 없이 사라진다', () => {
  const s = restore(null);
  const now = new Date(2026, 2, 1, 10);
  s.note = writeNote(s, 'next', 'miss', now);
  s.affection = 500; // 그사이 친해져도 커피를 사겠다던 말은 바뀌지 않는다
  s.seen['talk-casual'] = 'x';
  judge(s, { focused: 10 });
  assert.equal(s.note?.result, 'won');
  settle(s);
  assert.deepEqual([s.record.win, s.promise, s.note], [1, 'coffee', null]);
  s.note = writeNote(s, 'next', 'miss', now);
  dropStale(s, new Date(2026, 2, 2, 10));
  assert.deepEqual([s.note, s.record.lose], [null, 0]);
  const { promise: _, ...old } = writeNote(s, 'next', 'miss', now)!;
  assert.equal(restore({ note: old }).note, null); // 예전 놀이의 쪽지
});

test('말을 놓자고 묻기 전에는 3단계가 되어도 존댓말 장면이 나온다', () => {
  const s = restore({ affection: 100, seen: { 'first-hello': 'x' } });
  const next = () => chooseScene(SCENES, 'arrive', contextOf(s));
  assert.equal(next()?.id, 'talk-casual');
  assert.equal(stageOf(s), 2);
  s.seen['talk-casual'] = 'x';
  assert.equal(stageOf(s), 3);
  assert.notEqual(next()?.id, 'talk-casual');
});

test('쪽지: 먼저 끝낼 일과 다음 시간', () => {
  const s = restore(null);
  s.tasks = [{ id: 'a', text: '아주 긴 보고서 정리', by: 'user', created: 1, done: null }, { id: 'b', text: '메일', by: 'user', created: 2, done: null }];
  s.note = writeNote(s, 'first', 'miss');
  assert.equal(s.note?.taskId, 'b');
  judge(s, { finished: 'a' });
  assert.equal(s.note?.result, 'won');
  s.note = writeNote(s, 'next', 'hit');
  judge(s, { focused: s.note!.minutes! });
  assert.equal(s.note?.result, 'won');
});

test('같은 대사를 연달아 하지 않는다', () => {
  const s = restore(null);
  let last = '';
  for (let i = 0; i < 200; i++) {
    const line = pickFresh(s, ['가', '나', '다'], (x) => x);
    assert.notEqual(line, last);
    last = line;
  }
});

test('대화와 기억은 한도를 넘지 않고, 같은 기억은 한 번만 남는다', () => {
  const s = restore(null);
  for (let i = 0; i < 100; i++) {
    pushHistory(s, { role: 'user', text: String(i) });
    addMemory(s, `사실 ${i}`);
  }
  assert.ok(s.history.length <= LIMITS.history);
  assert.deepEqual(s.history.at(-1), { role: 'user', text: '99' });
  assert.equal(s.memories.length, LIMITS.memories);
  assert.equal(addMemory(s, '사실 99'), false);
});

test('25분 세 번이면 2단계가 된다', () => {
  assert.equal(levelOf(affectionFor(25) * 3), 2);
});

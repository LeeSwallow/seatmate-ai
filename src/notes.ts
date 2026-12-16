// 접어 둔 쪽지. 하린이 예측을 먼저 적고 접는다. 적은 뒤에는 바꾸지 않는다.
// 덜 하는 쪽이 유리해지지 않게, 그만두거나 하루가 지난 쪽지는 승패 없이 사라진다.
import { dayKey, type Note, type NoteTopic, type PromiseId, type State } from '../shared/data.ts';
import type { Place } from '../shared/place.ts';
import { stageOf } from '../shared/stats.ts';
import { isLater } from './tasks.ts';

export const openTasks = (state: Pick<State, 'tasks'>) => state.tasks.filter((t) => !t.done);

// 다음에 하기로 한 일은 오늘의 이야깃거리가 아니다
const todayTasks = (state: State, now = new Date()) => openTasks(state).filter((t) => !isLater(t, dayKey(now)));

// 지금 예측할 수 있는 것
export function topicsFor(state: State): NoteTopic[] {
  if (state.note) return [];
  return [...(todayTasks(state).length >= 2 ? (['first'] as const) : []), 'next'];
}

export function writeNote(state: State, topic: NoteTopic, pick: Note['pick'], now = new Date()): Note | null {
  const base = { topic, pick, day: dayKey(now), at: now.getTime(), promise: PROMISES[stageOf(state) - 1] };
  if (topic === 'first') {
    // 하린의 짐작: 짧고 쉬워 보이는 일부터 끝낼 것이다
    const guess = todayTasks(state, now).toSorted((a, b) => a.text.length - b.text.length)[0];
    return guess ? { ...base, text: `${guess.text}부터 끝낼 것 같다`, taskId: guess.id } : null;
  }
  // 하린의 짐작: 늘 하던 만큼 할 것이다
  const usual = new Map<number, number>();
  for (const s of state.sessions.slice(-12)) usual.set(s.minutes, (usual.get(s.minutes) ?? 0) + 1);
  const minutes = [...usual].toSorted((a, b) => b[1] - a[1])[0]?.[0] ?? 25;
  return { ...base, text: `이번엔 ${minutes}분 할 것 같다`, minutes };
}

type Happened = { finished: string } | { focused: number };
// 일어난 일로 쪽지의 결과가 정해졌는지 본다
export function judge(state: State, happened: Happened): void {
  const { note } = state;
  if (!note || note.result) return;
  let hit: boolean | null = null;
  if (note.topic === 'first' && 'finished' in happened) hit = happened.finished === note.taskId;
  if (note.topic === 'next' && 'focused' in happened) hit = happened.focused === note.minutes;
  if (hit !== null) note.result = (note.pick === 'hit') === hit ? 'won' : 'lost';
}

export function dropStale(state: State, now = new Date()): void {
  if (state.note && !state.note.result && state.note.day !== dayKey(now)) state.note = null;
}

const PROMISES: PromiseId[] = ['coffee', 'lunch', 'truth', 'wish'];
const PROMISE_NAME: Record<PromiseId, string> = { coffee: '커피 사기', lunch: '점심 사기', truth: '질문 하나에 솔직하게 답하기', wish: '소원 하나 들어주기' };
const AT_CAMPUS: Partial<typeof PROMISE_NAME> = { coffee: '자판기 음료수 사기', lunch: '학식 사기' };
export const promiseName = (id: PromiseId, place: Place) => (place === 'campus' && AT_CAMPUS[id]) || PROMISE_NAME[id];

// 쪽지를 펼친 뒤 정리한다. 이기면 하린이 지킬 약속이 생긴다
export function settle(state: State): void {
  const { note } = state;
  state.note = null;
  if (!note?.result) return;
  const { result } = note;
  state.record[result === 'won' ? 'win' : 'lose'] += 1;
  if (result === 'won') state.promise ??= note.promise;
}

// 모은 순간. 이미 저장하는 기록에서 계산하고, 한 번 모으면 사라지지 않는다.
// 연속 출석, 순위, 기한은 넣지 않는다. 호감도도 주지 않는다.
import type { State } from '../shared/data.ts';
import { timeOfDay, type TimeOfDay } from '../shared/rules.ts';
import { statsOf } from '../shared/stats.ts';

export type Moment = { id: string; name: string; how: string; icon: string; got: (state: State) => boolean };

const finished = (state: State) => state.tasks.filter((t) => t.done).length;
const focusedAt = (state: State, time: TimeOfDay) => state.sessions.some((s) => timeOfDay(new Date(s.ended).getHours()) === time);

export const MOMENTS: Moment[] = [
  { id: 'hello', name: '첫 만남', how: '하린과 첫 인사', icon: 'seat', got: (s) => Boolean(s.seen['first-hello']) },
  { id: 'first-focus', name: '첫 집중', how: '집중 1회 완료', icon: 'timer', got: (s) => statsOf(s).total > 0 },
  { id: 'first-done', name: '첫 할 일', how: '할 일 1개 완료', icon: 'check', got: (s) => finished(s) >= 1 },
  { id: 'morning', name: '아침형 인간', how: '오전 5시~11시에 집중 완료', icon: 'sunrise', got: (s) => focusedAt(s, 'morning') },
  { id: 'sunset', name: '해 질 무렵', how: '오후 5시~8시에 집중 완료', icon: 'sunset', got: (s) => focusedAt(s, 'sunset') },
  { id: 'night', name: '늦은 밤', how: '오후 8시 이후 집중 완료', icon: 'moon', got: (s) => focusedAt(s, 'night') },
  { id: 'long', name: '50분 집중', how: '한 번에 50분 이상 집중', icon: 'timer', got: (s) => s.sessions.some((x) => x.minutes >= 50) },
  { id: 'note', name: '쪽지 내기', how: '하린의 쪽지 열기', icon: 'note', got: (s) => s.record.win + s.record.lose > 0 },
  { id: 'wrong', name: '첫 승', how: '쪽지 내기에서 승리', icon: 'note', got: (s) => s.record.win > 0 },
  { id: 'promise', name: '약속', how: '내기에서 이긴 보상 받기', icon: 'cup', got: (s) => Object.keys(s.seen).some((id) => id.startsWith('promise-')) },
  { id: 'casual', name: '말 놓기', how: '호감도 3단계 달성', icon: 'talk', got: (s) => Boolean(s.seen['talk-casual']) },
  { id: 'days-7', name: '7일', how: '누적 7일 접속', icon: 'calendar', got: (s) => statsOf(s).days >= 7 },
  { id: 'hours-10', name: '10시간', how: '누적 집중 10시간', icon: 'records', got: (s) => statsOf(s).total >= 600 },
  { id: 'done-20', name: '할 일 20개', how: '누적 할 일 20개 완료', icon: 'check', got: (s) => finished(s) >= 20 },
];

// 새로 모은 순간을 기록하고 돌려준다
export function collectMoments(state: State, now = Date.now()): Moment[] {
  const fresh = MOMENTS.filter((m) => !state.moments[m.id] && m.got(state));
  for (const m of fresh) state.moments[m.id] = now;
  return fresh;
}

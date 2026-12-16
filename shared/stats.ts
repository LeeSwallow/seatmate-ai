// 기록에서 계산하는 값. 따로 저장하지 않아 서로 어긋나지 않는다.
import { dayKey, type State } from './data.ts';
import { levelOf } from './rules.ts';

// 3단계가 되어도 말을 놓자고 물어보기 전까지는 2단계처럼 존댓말을 쓴다
// 대학교에서는 처음부터 반말이라 이 과정이 없다
export const stageOf = ({ affection, seen, place }: Pick<State, 'affection' | 'seen' | 'place'>) => (seen['talk-casual'] || place === 'campus' ? levelOf(affection) : Math.min(2, levelOf(affection)));
export const isClose = (state: Pick<State, 'affection' | 'seen' | 'place'>) => state.place === 'campus' || stageOf(state) >= 3;

export type Stats = {
  total: number; // 누적 집중 분
  days: number; // 함께한 날. 쉬어도 줄지 않는다
  todayCount: number;
  todayMinutes: number;
  week: { day: string; minutes: number }[]; // 오래된 날부터 오늘까지 7일
};

export function statsOf({ sessions, legacy }: Pick<State, 'sessions' | 'legacy'>, now = new Date()): Stats {
  const today = dayKey(now);
  const byDay = new Map<string, number>();
  for (const s of sessions) byDay.set(s.day, (byDay.get(s.day) ?? 0) + s.minutes);
  const week = Array.from({ length: 7 }, (_, i) => {
    const day = dayKey(new Date(now.getFullYear(), now.getMonth(), now.getDate() - 6 + i));
    return { day, minutes: byDay.get(day) ?? 0 };
  });
  return {
    total: legacy.minutes + sessions.reduce((n, s) => n + s.minutes, 0),
    days: legacy.days + [...byDay.keys()].filter((day) => day !== legacy.lastDay).length,
    todayCount: sessions.filter((s) => s.day === today).length,
    todayMinutes: byDay.get(today) ?? 0,
    week,
  };
}

// 지금 있는 곳에서 함께한 만큼. 이야기는 이것으로 나온다
export const statsHere = (state: State, now = new Date()): Stats =>
  statsOf({ sessions: state.sessions.filter((s) => (s.place ?? 'office') === state.place), legacy: state.place === 'office' ? state.legacy : { minutes: 0, days: 0, lastDay: null } }, now);

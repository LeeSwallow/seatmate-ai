// 하린을 만나는 곳. 곳마다 사이(호감도, 대화, 쪽지)는 따로 쌓이고, 할 일, 일지, 집중 기록은 함께 쓴다.
import type { State } from './data.ts';
import { LEVELS, levelOf } from './rules.ts';

export const PLACES = [
  { id: 'office', name: '회사' },
  { id: 'campus', name: '대학교' },
] as const;
export type Place = (typeof PLACES)[number]['id'];
export const placeOf = (value: unknown): Place => (value === 'campus' ? 'campus' : 'office');

const CAMPUS_LEVELS = ['동기', '친한 동기', '썸', '특별한 사이'];
export const levelName = (level: number, place: Place) => (place === 'campus' ? CAMPUS_LEVELS : LEVELS.map((l) => l.name))[level - 1];

// 곳마다 따로 쌓이는 기록
export const BOND_KEYS = ['affection', 'memories', 'history', 'seen', 'recent', 'note', 'promise', 'record', 'lastVisit'] as const;
export type Bond = Pick<State, (typeof BOND_KEYS)[number]>;
export const bondOf = (state: State) => Object.fromEntries(BOND_KEYS.map((key) => [key, state[key]])) as Bond;

// 지금 사이를 넣어 두고 다른 곳의 사이를 꺼낸다. 처음 가는 곳이면 fresh로 시작한다
export function moveTo(state: State, place: Place, fresh: Bond): void {
  if (state.place === place) return;
  const next = state.parked[place] ?? fresh;
  state.parked = { ...state.parked, [state.place]: bondOf(state) };
  delete state.parked[place];
  Object.assign(state, structuredClone(next), { place });
}

// 한 번 열린 분위기는 다른 곳에 가도 닫히지 않는다
export const openedLevel = ({ affection, parked }: Pick<State, 'affection' | 'parked'>) => Math.max(levelOf(affection), ...Object.values(parked).map((b) => levelOf(b.affection)));

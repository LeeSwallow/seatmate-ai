import { dayKey, newId, type JournalEntry, type LogTurn, type Memory, type PromiseId, type State } from '../shared/data.ts';
import { bondOf, moveTo, placeOf, PLACES, type Bond, type Place } from '../shared/place.ts';
import { LIMITS, type Turn } from '../shared/rules.ts';

const DEFAULTS: State = {
  version: 1,
  place: 'office',
  parked: {},
  affection: 0,
  sessions: [],
  legacy: { minutes: 0, days: 0, lastDay: null },
  tasks: [],
  memories: [],
  journal: [],
  moments: {},
  history: [],
  seen: {},
  recent: [],
  note: null,
  promise: null,
  record: { win: 0, lose: 0 },
  lastVisit: null,
  minutes: 25,
  breakMinutes: 5,
  sound: true,
  voice: true,
  volume: 0.4,
  track: null,
  theme: 'auto',
  notify: false,
  session: null,
};

// 예전 버전이 저장한 값
type Old = { totalMinutes?: unknown; streak?: unknown; lastDay?: unknown; bet?: unknown; goal?: unknown };
const OLD_BETS: Record<string, PromiseId> = { '커피 한 잔': 'coffee', '점심 메뉴 고르기': 'lunch', '솔직하게 대답하기': 'truth', '소원 하나': 'wish' };

const isObject = (value: unknown): value is Record<string, unknown> => Boolean(value) && typeof value === 'object' && !Array.isArray(value);
const isDay = (value: unknown) => typeof value === 'string' && /^\d{4}-\d{2}-\d{2}$/.test(value) && !Number.isNaN(Date.parse(value));
const isTime = (value: unknown) => typeof value === 'string' && /^([01]\d|2[0-3]):[0-5]\d$/.test(value);
const count = (value: unknown) => (typeof value === 'number' && Number.isFinite(value) && value > 0 ? value : 0);

const length = (minutes: number, max: number, fallback: number) => (Number.isFinite(minutes) && minutes >= 1 && minutes <= max ? minutes : fallback);

// 읽을 수 없는 값이면 null. 부르는 쪽에서 원본을 따로 남긴다
export function parseSaved(raw: string | null): Record<string, unknown> | null {
  try {
    const saved = JSON.parse(raw ?? '');
    return isObject(saved) ? saved : null;
  } catch {
    return null;
  }
}

// 저장된 값 일부가 깨졌거나 예전 형식이어도 앱은 켜져야 한다. 모르는 값은 그대로 둔다
export function restore(input: Record<string, unknown> | State | Bond | null): State {
  const state = structuredClone(DEFAULTS);
  if (!input) return state;
  const saved = structuredClone(input) as Record<string, unknown>;
  if (Array.isArray(saved.seen)) saved.seen = Object.fromEntries(saved.seen.map((id: string) => [id, 'before']));
  for (const [key, value] of Object.entries(saved)) {
    const fallback = DEFAULTS[key as keyof State];
    if (value === undefined || value === null) continue;
    const fits = fallback === undefined || fallback === null || (typeof value === typeof fallback && Array.isArray(value) === Array.isArray(fallback));
    if (fits) Object.assign(state, { [key]: isObject(fallback) && isObject(value) ? { ...fallback, ...value } : value });
  }

  type OldTurn = { role: 'user' | 'assistant'; content: string };
  state.history = (state.history as (LogTurn | OldTurn | null)[])
    .map((h) => (h && 'content' in h ? (h.content.startsWith('[상황]') ? null : { role: h.role, text: h.content }) : h))
    .filter((h): h is LogTurn => Boolean(h && (h.role === 'event' ? h.event : h.text)));
  state.memories = (state.memories as (Memory | string | null)[]).flatMap((m) => (typeof m === 'string' ? [{ id: newId(), text: m, at: 0 }] : m?.text ? [m] : []));
  state.journal = state.journal.filter((e) => e?.id && e.day && typeof e.text === 'string').map((e) => ({ ...e, at: count(e.at), edited: count(e.edited) || count(e.at) }));
  state.moments = Object.fromEntries(Object.entries(state.moments).filter(([, at]) => count(at)));
  state.minutes = length(state.minutes, 120, DEFAULTS.minutes);
  state.breakMinutes = length(state.breakMinutes, 60, DEFAULTS.breakMinutes);
  state.sessions = state.sessions.filter((s) => s?.id && s.day && count(s.minutes));
  // 읽을 수 없는 날짜는 떼고 일은 남긴다
  state.tasks = state.tasks.filter((t) => t?.id && t.text).map(({ due, at, ...t }) => ({ ...t, ...(isDay(due) && { due }), ...(isTime(at) && { at }) }));
  state.record = { win: count(state.record.win), lose: count(state.record.lose) };
  state.affection = count(state.affection);
  if (!isObject(state.session) || !Number.isFinite(state.session.end)) state.session = null;
  // 약속이 적혀 있지 않은 쪽지는 예전 놀이의 것이라 버린다
  if (!isObject(state.note) || !state.note.text || !state.note.promise) state.note = null;

  state.place = placeOf(state.place);
  // 다른 곳에 넣어 둔 사이도 같은 방법으로 확인한다
  state.parked = Object.fromEntries(PLACES.flatMap(({ id }) => {
    const bond = (state.parked as Record<string, unknown>)[id];
    return id !== state.place && isObject(bond) ? [[id, bondOf(restore(bond))]] : [];
  }));

  const old = saved as Old;
  if (!isObject(saved.legacy) && count(old.totalMinutes)) {
    const lastDay = typeof old.lastDay === 'string' ? old.lastDay : null;
    state.legacy = { minutes: count(old.totalMinutes), days: Math.max(1, count(old.streak)), lastDay };
  }
  if (typeof old.bet === 'string' && OLD_BETS[old.bet]) state.promise ??= OLD_BETS[old.bet];
  for (const key of ['totalMinutes', 'streak', 'lastDay', 'today', 'bet', 'goal']) delete (state as unknown as Record<string, unknown>)[key];
  return state;
}

// 완료한 집중 한 번을 기록한다
export function recordFocus(state: State, minutes: number, taskId: string | null = null, now = new Date()) {
  state.sessions.push({ id: newId(), day: dayKey(now), ended: now.getTime(), minutes, taskId, ...(state.place !== 'office' && { place: state.place }) });
}

export function pushHistory(state: State, turn: LogTurn) {
  state.history.push(turn);
  // 매번 한 개씩 밀어내면 프롬프트 캐시가 계속 깨지므로 한꺼번에 절반으로 줄인다
  if (state.history.length > LIMITS.history) state.history = state.history.slice(-LIMITS.history / 2);
}

// AI에게 보내는 대화. 나의 속마음은 하린이 들은 말이 아니라서 뺀다
export const heardTurns = (history: LogTurn[]) => history.filter((turn): turn is Turn => turn.role !== 'thought');

export function addMemory(state: State, text: string, at = Date.now()) {
  if (!text || state.memories.some((m) => m.text === text)) return false;
  state.memories = [...state.memories, { id: newId(), text, at }].slice(-LIMITS.memories);
  return true;
}

// 같은 자리에서 최근에 한 말은 피해서 고른다
const RECENT = 24;
export function pickFresh<T>(state: State, list: T[], textOf: (item: T) => string, random = Math.random): T {
  const age = (item: T) => state.recent.lastIndexOf(textOf(item));
  const fresh = list.filter((item) => age(item) < 0);
  // 다 한 번씩 했다면 가장 오래전에 한 말 쪽에서 고른다
  const pool = fresh.length ? fresh : list.toSorted((a, b) => age(a) - age(b)).slice(0, Math.max(1, Math.floor(list.length / 2)));
  const picked = pool[Math.floor(random() * pool.length)];
  state.recent = [...state.recent.filter((t) => t !== textOf(picked)), textOf(picked)].slice(-RECENT);
  return picked;
}

// 같은 글을 두 곳에서 고쳤으면 나중에 고친 쪽을 남긴다. 지운 것도 고친 것으로 친다
const newer = (a: JournalEntry, b: JournalEntry) => (a.edited > b.edited ? a : b);
const earliest = (a: Record<string, number>, b: Record<string, number>) =>
  Object.fromEntries([...new Set([...Object.keys(a), ...Object.keys(b)])].map((id) => [id, Math.min(a[id] ?? Infinity, b[id] ?? Infinity)]));

// 장소를 옮긴다. 사이만 바뀌고 할 일과 일지는 그대로다
export const visit = (state: State, place: Place) => moveTo(state, place, bondOf(structuredClone(DEFAULTS)));

// 다른 기기에서 먼저 저장한 기록과 합친다. 어느 쪽 기록도 잃지 않는 게 우선이다
export function mergeStates(saved: State, mine: State): State {
  const theirs = structuredClone(saved);
  visit(theirs, mine.place); // 같은 곳의 사이끼리 합친다
  const parked: State['parked'] = { ...theirs.parked, ...mine.parked };
  for (const { id } of PLACES) {
    const [a, b] = [theirs.parked[id], mine.parked[id]];
    if (a && b) parked[id] = bondOf(mergeStates(restore(a), restore(b)));
  }
  const union = <T extends { id: string }>(a: T[], b: T[], both: (a: T, b: T) => T = (_, y) => y) => {
    const map = new Map(a.map((x) => [x.id, x]));
    for (const y of b) map.set(y.id, map.has(y.id) ? both(map.get(y.id)!, y) : y);
    return [...map.values()];
  };
  return {
    ...theirs,
    ...mine,
    parked,
    affection: Math.max(theirs.affection, mine.affection),
    legacy: theirs.legacy.minutes > mine.legacy.minutes ? theirs.legacy : mine.legacy,
    sessions: union(theirs.sessions, mine.sessions).toSorted((a, b) => a.ended - b.ended),
    // 순서는 지금 화면에서 정한 대로 두고, 다른 곳에서 새로 적은 일은 뒤에 붙인다
    tasks: union(mine.tasks, theirs.tasks, (b, a) => ({ ...b, done: b.done ?? a.done })),
    memories: union(theirs.memories, mine.memories).slice(-LIMITS.memories),
    journal: union(theirs.journal, mine.journal, newer).toSorted((a, b) => a.at - b.at),
    moments: earliest(theirs.moments, mine.moments),
    seen: { ...theirs.seen, ...mine.seen },
    record: { win: Math.max(theirs.record.win, mine.record.win), lose: Math.max(theirs.record.lose, mine.record.lose) },
    promise: mine.promise ?? theirs.promise,
  };
}

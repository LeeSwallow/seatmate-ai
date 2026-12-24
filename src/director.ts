import { levelOf, timeOfDay, type AiEvent, type Emotion, type Gesture, type TimeOfDay } from '../shared/rules.ts';
import { dayKey, type NoteTopic, type PromiseId, type State } from '../shared/data.ts';
import type { Command } from '../shared/commands.ts';
import { stageOf, statsHere } from '../shared/stats.ts';
import { openTasks, topicsFor } from './notes.ts';
import { isLater } from './tasks.ts';
import type { Cut, Look, Shot } from './scene.ts';

// 말 앞뒤의 침묵과 시선. 감동은 대사보다 여기서 나온다
// shot은 한 번 적으면 다음 shot이 나오거나 씬이 끝날 때까지 이어진다. cut은 그 구도로 넘어가는 방법이다
// who가 'me'면 하린이 아니라 나의 속마음이다. 소리 내어 읽지 않고, 표정은 그때 하린의 표정이다
export type Cue = { before?: number; after?: number; look?: Look; shot?: Shot; cut?: Cut; who?: 'me' };
export type Line = [emotion: Emotion, text: string, gesture?: Gesture, cue?: Cue];
export type Choice = { text: string; emotion: Emotion; reply: string; gesture?: Gesture; bonus?: number; note?: { topic: NoteTopic; pick: 'hit' | 'miss' }; act?: Command; cue?: Cue };

export const TRIGGERS = ['arrive', 'start', 'complete', 'quit', 'reveal', 'breakEnd', 'back', 'silence', 'headpat', 'headpatMore', 'poke', 'cheek', 'cheekMad', 'refuse', 'focusTouch'] as const;
export type Trigger = (typeof TRIGGERS)[number];
export type SceneType = 'note' | 'story' | 'special' | 'ambient';
export type Repeat = 'once' | 'daily' | 'always';

export type When = {
  level?: number; // 이 단계 이상
  onlyLevel?: number | number[]; // 이 단계에서만
  casual?: boolean; // 3단계가 됐지만 아직 말을 놓지 않았는지
  time?: TimeOfDay | TimeOfDay[];
  date?: string | string[]; // '12-24'
  weekday?: number | number[]; // 0이 일요일
  away?: number; // 며칠 이상 만에 왔는지
  total?: number; // 누적 집중 분
  days?: number; // 함께한 날
  today?: number; // 오늘 완료한 횟수
  minutes?: number; // 방금 끝낸 집중의 길이
  offer?: NoteTopic; // 지금 이 예측을 적을 수 있는지
  result?: 'won' | 'lost'; // 펼칠 쪽지의 결과
  promise?: PromiseId; // 하린이 지킬 약속
  leftover?: boolean; // 지난번에 남긴 일이 있는지
  memory?: boolean; // 다시 꺼낼 만한 기억이 있는지
};

type SceneBase = { id: string; trigger: Trigger | Trigger[]; type: SceneType; when?: When; repeat?: Repeat };
// 순서대로 다 말하는 씬이거나, 하나만 골라 말하는 씬이다. AI는 하나만 말하는 씬에만 붙는다.
export type Scene = SceneBase & (
  | { beats: Line[]; choices?: [Choice, Choice]; variants?: never; ai?: never }
  | { variants: Line[]; ai?: AiEvent; beats?: never; choices?: never }
);

// 한 순간에 여러 씬이 가능하면 순위가 높은 것 하나만 나온다
export const RANK: Record<SceneType, number> = { note: 4, story: 3, special: 2, ambient: 1 };
export const REPEAT: Record<SceneType, Repeat> = { note: 'always', story: 'once', special: 'daily', ambient: 'always' };

export type Context = Required<Pick<When, 'level' | 'away' | 'total' | 'days' | 'today' | 'minutes' | 'leftover' | 'memory' | 'casual'>> & {
  day: string;
  date: string;
  weekday: number;
  time: TimeOfDay;
  offer: NoteTopic[];
  result: 'won' | 'lost' | null;
  promise: PromiseId | null;
  seen: Record<string, string>;
};

const oneOf = <T,>(want: T | T[], value: T) => (Array.isArray(want) ? want : [want]).includes(value);

// 조건은 함수가 아니라 값으로 적는다. 그래야 오타를 검사하고 문서처럼 읽을 수 있다.
export const CONDITIONS: { [K in keyof When]-?: (want: NonNullable<When[K]>, c: Context) => boolean } = {
  level: (want, c) => c.level >= want,
  onlyLevel: (want, c) => oneOf(want, c.level),
  casual: (want, c) => c.casual === want,
  time: (want, c) => oneOf(want, c.time),
  date: (want, c) => oneOf(want, c.date),
  weekday: (want, c) => oneOf(want, c.weekday),
  away: (want, c) => c.away >= want,
  total: (want, c) => c.total >= want,
  days: (want, c) => c.days >= want,
  today: (want, c) => c.today >= want,
  minutes: (want, c) => c.minutes >= want,
  offer: (want, c) => c.offer.includes(want),
  result: (want, c) => c.result === want,
  promise: (want, c) => c.promise === want,
  leftover: (want, c) => c.leftover === want,
  memory: (want, c) => c.memory === want,
};

// 지난번에 남긴 일, 지난번에 들은 이야기. 다음 날 먼저 꺼내 묻는다
export const leftoverOf = (state: State, now = new Date()) => openTasks(state).findLast((t) => dayKey(t.created) < dayKey(now) && !isLater(t, dayKey(now)));
export const memoryOf = (state: State, now = new Date()) => state.memories.findLast((m) => m.at > 0 && !m.asked && dayKey(m.at) < dayKey(now));

export function contextOf(state: State, extra: Partial<Context> = {}, now = new Date()): Context {
  const day = dayKey(now);
  const { total, days, todayCount } = statsHere(state, now);
  return {
    day,
    date: day.slice(5),
    weekday: now.getDay(),
    time: timeOfDay(now.getHours()),
    level: stageOf(state),
    casual: levelOf(state.affection) > stageOf(state),
    total,
    days,
    today: todayCount,
    offer: topicsFor(state),
    result: state.note?.result ?? null,
    promise: state.promise,
    leftover: Boolean(leftoverOf(state, now)),
    memory: Boolean(memoryOf(state, now)),
    seen: state.seen,
    away: 0,
    minutes: 0,
    ...extra,
  };
}

export function canPlay(scene: Scene, context: Context) {
  const repeat = scene.repeat ?? REPEAT[scene.type];
  const last = context.seen[scene.id];
  if (last && (repeat === 'once' || (repeat === 'daily' && last === context.day))) return false;
  return Object.entries(scene.when ?? {}).every(([key, want]) => (CONDITIONS[key as keyof When] as (w: unknown, c: Context) => boolean)(want, context));
}

// 순위가 같으면 목록에서 먼저 적힌 씬이 나온다
export function chooseScene(scenes: Scene[], trigger: Trigger, context: Context) {
  return scenes
    .filter((s) => [s.trigger].flat().includes(trigger) && canPlay(s, context))
    .reduce<Scene | null>((best, s) => (!best || RANK[s.type] > RANK[best.type] ? s : best), null);
}

import type { Command } from './commands.ts';
import type { Place } from './place.ts';

// 화면과 서버가 함께 쓰는 규칙. 호감도는 AI가 아니라 이 규칙이 정한다.
export const EMOTION_NAMES = ['neutral', 'smirk', 'happy', 'laugh', 'pout', 'surprised', 'flustered', 'shy', 'serious', 'sleepy', 'sulky', 'proud', 'huffy', 'firm', 'curious', 'touched'] as const;
export type Emotion = (typeof EMOTION_NAMES)[number];

export const GESTURE_NAMES = ['none', 'wave', 'chin_rest', 'giggle', 'lean_in', 'stretch', 'slump', 'hide_face', 'nod', 'shake', 'scratch', 'clap', 'thumbs_up'] as const;
export type Gesture = (typeof GESTURE_NAMES)[number];

// 사이가 가까워지면 열리는 분위기. 집중할 때 배경음으로도 쓴다.
export const THEMES = [
  { id: 'auto', name: '자동', level: 1 },
  { id: 'rain', name: '비', level: 2 },
  { id: 'sunset', name: '노을', level: 3 },
  { id: 'snow', name: '눈', level: 4 },
] as const;
export type ThemeId = (typeof THEMES)[number]['id'];

export const LEVELS = [
  { need: 0, name: '동료' },
  { need: 30, name: '친한 동료' },
  { need: 80, name: '썸' },
  { need: 150, name: '특별한 사이' },
];

export const levelOf = (affection: number) => LEVELS.filter((l) => affection >= l.need).length;
export const affectionFor = (minutes: number) => Math.round(minutes * 0.4);

export type TimeOfDay = 'morning' | 'day' | 'sunset' | 'night';
export function timeOfDay(hour = new Date().getHours()): TimeOfDay {
  if (hour >= 5 && hour < 11) return 'morning';
  if (hour >= 11 && hour < 17) return 'day';
  if (hour >= 17 && hour < 20) return 'sunset';
  return 'night';
}

// AI에게 알려 줄 수 있는 사건. 문장은 server/prompt.ts에 있다.
export type AiEvent = 'arrive' | 'comeback' | 'complete' | 'quiet' | 'headpat' | 'poke' | 'cheek' | 'quit';
export type Turn = { role: 'user' | 'assistant'; text: string } | { role: 'event'; event: AiEvent; value?: number };
export type Beat = { text: string; emotion: Emotion; gesture: Gesture };
// asked: 대리님이 부탁한 일이면 바로 하고, 하린이 꺼낸 제안이면 버튼으로 묻는다
export type Action = { command: Command; asked: boolean };
export type Safety = 'ok' | 'care' | 'crisis';
export type Reply = { safety: Safety; actions: Action[]; beats: Beat[]; memory: string };

// 화면이 서버로 보내는 요청. 서버는 이 형식을 믿지 않고 값을 다시 검증한다.
export type ChatState = {
  place: Place;
  affection: number;
  total: number;
  days: number;
  todayCount: number;
  date?: string; // 오늘 날짜 'YYYY-MM-DD'. '금요일로 미뤄 줘'를 날짜로 바꿀 때 쓴다
  tasks: { id: string; text: string; due?: string }[]; // 남은 일
  doneToday: string[];
  focusTask: string;
  memories: string[];
  playing: string;
  view: string; // 지금 창밖. 하루 한 번만 보낸다
  mode: 'idle' | 'focus' | 'break';
  weekday: number;
  hour: number;
  minute: number;
};
export type ChatRequest = { history: Turn[]; state: ChatState };

export const LIMITS = { text: 500, memory: 80, memories: 20, history: 40, tasks: 12, beats: 3, actions: 2 };

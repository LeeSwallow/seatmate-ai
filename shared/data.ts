// 저장하는 자료의 형식. 화면과 서버가 함께 쓴다.
import type { Bond, Place } from './place.ts';
import type { ThemeId, Turn } from './rules.ts';

// due는 'YYYY-MM-DD', at은 'HH:MM'. 날짜가 없으면 오늘 할 일이다
export type Task = { id: string; text: string; by: 'user' | 'harin'; created: number; done: number | null; due?: string; at?: string };
export type FocusLog = { id: string; day: string; ended: number; minutes: number; taskId: string | null; place?: Place }; // place가 없으면 회사
// 하루에 여러 번 적을 수 있다. 지운 글은 text가 비어 있다
export type JournalEntry = { id: string; day: string; at: number; edited: number; text: string };
// 대화 기록에 남는 것. thought는 나의 속마음이라 화면에만 보이고 AI로 보내지 않는다
export type LogTurn = Turn | { role: 'thought'; text: string };
export type Memory = { id: string; text: string; at: number; asked?: boolean };

// 접어 둔 쪽지. 하린이 미리 적은 예측이라 적은 뒤에는 고치지 않는다.
export type NoteTopic = 'first' | 'next';
export type Note = {
  topic: NoteTopic;
  text: string; // 펼쳤을 때 보이는 글
  pick: 'hit' | 'miss'; // 대리님이 건 쪽
  day: string;
  at: number;
  taskId?: string;
  minutes?: number;
  promise: PromiseId; // 하린이 틀리면 해 줄 일. 적을 때 말한 대로 지킨다
  result?: 'won' | 'lost'; // 대리님 기준. 정해졌지만 아직 펼치지 않았을 때
};
export type PromiseId = 'coffee' | 'lunch' | 'truth' | 'wish';

export type Session = { mode: 'focus' | 'break'; start: number; end: number; minutes: number; taskId: string | null };

export type State = {
  version: 1;
  place: Place;
  parked: Partial<Record<Place, Bond>>; // 지금 있지 않은 곳의 사이. place.ts의 moveTo가 바꿔 넣는다
  affection: number;
  sessions: FocusLog[];
  legacy: { minutes: number; days: number; lastDay: string | null }; // 한 번씩 기록하기 전의 합계
  tasks: Task[];
  memories: Memory[];
  journal: JournalEntry[];
  moments: Record<string, number>; // 모은 순간 id → 모은 때
  history: LogTurn[];
  seen: Record<string, string>; // 씬 id → 마지막으로 본 날
  recent: string[]; // 최근에 한 대사. 같은 말을 연달아 하지 않는다
  note: Note | null;
  promise: PromiseId | null; // 하린이 지켜야 할 약속
  record: { win: number; lose: number };
  lastVisit: number | null;
  minutes: number;
  breakMinutes: number;
  sound: boolean;
  voice: boolean;
  volume: number;
  track: string | null;
  theme: ThemeId;
  notify: boolean;
  session: Session | null;
};

export type Track = { file: string; title: string; artist: string };
export type DataResponse = { rev: number; data: State | null; tracks: Track[] };

export const dayKey = (d: Date | number = new Date()) => new Date(d).toLocaleDateString('sv');
export const newId = () => crypto.randomUUID().slice(0, 8);

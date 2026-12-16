// 화면 설정. 기록이 아니라 이 브라우저의 취향이라 서버로 보내지 않는다.
import { PITCH, RATE } from './config/voice.ts';

export const CHOICES = {
  outfit: [['cardigan', '카디건'], ['office', '오피스룩'], ['campus', '대학생룩']],
  text: [['m', '보통'], ['l', '크게'], ['xl', '아주 크게']],
  glass: [['deep', '낮음'], ['normal', '보통'], ['clear', '높음']],
  speed: [['slow', '느리게'], ['normal', '보통'], ['fast', '빠르게'], ['instant', '즉시']],
  engine: [['supertonic', 'AI 음성'], ['os', '시스템 음성']],
} as const;
export type PrefName = keyof typeof CHOICES;
export type EngineId = (typeof CHOICES)['engine'][number][0];
type Picked = { [K in PrefName]: (typeof CHOICES)[K][number][0] };
export type Prefs = Picked & { auto: boolean; effects: number; voice: number; rate: number; pitch: number; voices: Partial<Record<EngineId, string>> };

const KEY = 'companion-ui';
const DEFAULTS: Prefs = { outfit: 'cardigan', text: 'm', glass: 'normal', speed: 'normal', auto: false, effects: 1, voice: 1, engine: 'supertonic', rate: 1, pitch: 1, voices: {} };

function read(): Prefs {
  let saved: Partial<Record<keyof Prefs, unknown>> = {};
  try {
    saved = JSON.parse(localStorage.getItem(KEY) ?? '{}') ?? {};
  } catch {
    // 읽을 수 없으면 기본값을 쓴다
  }
  const one = <K extends PrefName>(name: K) => (CHOICES[name].some(([id]) => id === saved[name]) ? saved[name] : DEFAULTS[name]) as Prefs[K];
  const level = (value: unknown, fallback: number) => (typeof value === 'number' && value >= 0 && value <= 1 ? value : fallback);
  const within = (name: 'rate' | 'pitch', { min, max }: { min: number; max: number }) => {
    const value = saved[name];
    return typeof value === 'number' && value >= min && value <= max ? value : DEFAULTS[name];
  };
  const picked = (saved.voices ?? {}) as Record<string, unknown>;
  const voices = Object.fromEntries(CHOICES.engine.flatMap(([id]) => (typeof picked[id] === 'string' ? [[id, picked[id]]] : [])));
  return { outfit: one('outfit'), text: one('text'), glass: one('glass'), speed: one('speed'), auto: saved.auto === true, effects: level(saved.effects, 1), voice: level(saved.voice, 1), engine: one('engine'), rate: within('rate', RATE), pitch: within('pitch', PITCH), voices };
}

export const prefs = read();

export function setPref<K extends keyof Prefs>(name: K, value: Prefs[K]): void {
  prefs[name] = value;
  try {
    localStorage.setItem(KEY, JSON.stringify(prefs));
  } catch (error) {
    console.error('[prefs]', error);
  }
}

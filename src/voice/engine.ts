// 목소리를 만드는 방식이 지켜야 할 약속.
// 새 방식을 더하려면 이것을 구현해 voice.ts의 ENGINES에 넣고, prefs.ts의 CHOICES.engine에 이름을 적는다.
import type { Tone } from '../config/voice.ts';

export type VoiceOption = { id: string; name: string };
export type Request = { text: string; tone: Tone; voice: string; rate: number; pitch: number; volume: number };
export type Speech = {
  started: Promise<void>; // 소리가 나기 시작했거나, 낼 수 없다고 정해졌을 때
  ended: Promise<void>;
};

export interface VoiceEngine {
  voices(): VoiceOption[]; // load가 끝난 뒤에 부른다. 첫 번째가 기본 목소리다
  load(progress: (ratio: number) => void): Promise<void>; // 쓸 수 없으면 오류를 던진다
  prepare?(request: Request): void; // 곧 말할 대사를 미리 만든다
  speak(request: Request): Speech;
  stop(): void; // 하던 말만 멈춘다. 다시 말할 수 있어야 한다
  dispose?(): void; // 다른 방식으로 바꿀 때 메모리를 비운다
}

export const SILENT: Speech = { started: Promise.resolve(), ended: Promise.resolve() };

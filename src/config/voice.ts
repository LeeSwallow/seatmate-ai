// 목소리에 관한 값. 감정마다 말투를 바꾸고 싶으면 TONE만 고친다.
import type { Emotion } from '../../shared/rules.ts';

// speed  말 빠르기(1이 보통)
// pitch  높낮이. 컴퓨터 목소리만 쓴다
// tag    말 앞에 붙이는 소리. Supertonic만 쓴다
export type Tone = { speed: number; pitch: number; tag?: 'laugh' | 'sigh' | 'breath' };
export const PLAIN: Tone = { speed: 1, pitch: 1.15 };
export const TONE: Partial<Record<Emotion, Tone>> = {
  smirk: { speed: 1.02, pitch: 1.2 },
  happy: { speed: 1.06, pitch: 1.3 },
  laugh: { speed: 1.06, pitch: 1.35, tag: 'laugh' },
  pout: { speed: 0.95, pitch: 1.1 },
  surprised: { speed: 1.12, pitch: 1.4 },
  flustered: { speed: 1.12, pitch: 1.35 },
  shy: { speed: 0.92, pitch: 1.2 },
  serious: { speed: 0.95, pitch: 1.05 },
  sleepy: { speed: 0.84, pitch: 1 },
  sulky: { speed: 0.9, pitch: 1.02, tag: 'sigh' },
  proud: { speed: 1.02, pitch: 1.28 },
  huffy: { speed: 1.1, pitch: 1.3 },
  firm: { speed: 0.96, pitch: 1.12 },
  curious: { speed: 1, pitch: 1.28 },
  touched: { speed: 0.9, pitch: 1.12 },
};

export const RATE = { min: 0.8, max: 1.3, step: 0.05 }; // 설정에서 고를 수 있는 빠르기
export const PITCH = { min: 0.88, max: 1.16, step: 0.02 }; // 높낮이. 1이 원래 목소리다
export const PREVIEW: [Emotion, string] = ['smirk', '안녕하세요, 옆자리 서하린이에요. 오늘은 뭐부터 할까요?'];
export const LATE = 1500; // 목소리가 이보다 늦으면(ms) 글자를 먼저 보여 준다

export const SUPERTONIC = {
  base: '/api/voice/', // 서버가 models/supertonic-3을 보내 주는 주소
  lang: 'ko',
  steps: 8, // 늘리면 소리가 좋아지고 느려진다
  speed: 1.12, // 모델이 권하는 값은 1.05. 느리면 나이 들어 보인다
  longest: 120, // 한국어는 한 번에 이 글자 수까지 만든다
  pause: 0.3, // 나눠 만든 문장 사이의 쉼(초)
  keep: 6, // 미리 만들어 둔 소리를 몇 개까지 둘지
  // style  모델의 목소리. *숫자는 섞는 비율이고, 빼면(-) 그 목소리와 반대쪽으로 간다
  // lift   원래 소리를 높이는 배수. 높일수록 가볍고 어리게 들린다. 하린은 이십 대라 250~300Hz에 맞춘다
  // sweet  말끝을 감아 올리는 크기. 0이면 하지 않는다
  voices: [
    { id: 'sweet', name: '간드러지는 목소리', style: 'F2*1.35+F3*-0.35', lift: 1.1, sweet: 0.09 },
    { id: 'sweet-soft', name: '나긋나긋한 목소리', style: 'F2*0.8+F5*0.2', lift: 1.15, sweet: 0.07 },
    { id: 'bright', name: '밝고 장난스러운 목소리', style: 'F2', lift: 1.1, sweet: 0 },
    { id: 'clear', name: '또렷하고 자신 있는 목소리', style: 'F4', lift: 1.2, sweet: 0 },
    { id: 'calm', name: '차분한 목소리', style: 'F1', lift: 1.18, sweet: 0 },
  ],
};

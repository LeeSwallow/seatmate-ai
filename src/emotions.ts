// 감정 → 표정 + 몸짓. 전용 캐릭터로 바꿔도 그대로 동작한다.
// tilt: 고개 기울기, nod: 고개 숙임, lean: 몸을 내 쪽으로 기울임, away: 시선 피하기
import type { Emotion } from '../shared/rules.ts';

// 앞의 여섯은 VRM 표준 표정, 나머지는 src/face.ts가 세부 모양을 조합해 만든다
export type FaceKey = 'happy' | 'angry' | 'sad' | 'relaxed' | 'surprised' | 'blink' | 'smirk' | 'grin' | 'pout' | 'soft';
type EmotionLook = { face: Partial<Record<FaceKey, number>>; blush?: number; tilt?: number; nod?: number; lean?: number; away?: number; mark: string };

export const EMOTIONS: Record<Emotion, EmotionLook> = {
  neutral: { face: {}, mark: '' },
  smirk: { face: { smirk: 1 }, tilt: 0.16, lean: 0.1, mark: '♪' },
  happy: { face: { soft: 1 }, blush: 0.25, tilt: 0.08, mark: '♥' },
  laugh: { face: { happy: 0.85 }, blush: 0.2, nod: 0.12, lean: 0.05, mark: 'ㅋㅋ' },
  pout: { face: { pout: 1 }, tilt: -0.12, away: 0.5, mark: '흥' },
  surprised: { face: { surprised: 0.8 }, lean: -0.1, mark: '!' },
  flustered: { face: { surprised: 0.35, sad: 0.3 }, blush: 0.9, lean: -0.08, away: 0.7, mark: '?!' },
  shy: { face: { soft: 0.7, sad: 0.2 }, blush: 1, nod: 0.16, tilt: -0.1, away: 0.8, mark: '///' },
  serious: { face: { angry: 0.12 }, lean: 0.08, mark: '' },
  sleepy: { face: { relaxed: 0.5, blink: 0.45 }, nod: 0.18, tilt: 0.2, mark: 'zZ' },
  // 시무룩: 고개를 떨구고 눈을 내리깐다. 오래 끌지 않고 스스로 풀린다
  sulky: { face: { sad: 0.6, pout: 0.35 }, blush: 0.15, nod: 0.26, tilt: -0.14, away: 0.6, mark: '...' },
  // 의기양양: 턱을 들고 내려다본다
  proud: { face: { grin: 1 }, blush: 0.15, nod: -0.16, tilt: 0.06, lean: -0.05, mark: '흥흥' },
  // 발끈: 화난 척하지만 얼굴이 빨갛다
  huffy: { face: { angry: 0.4, pout: 0.65 }, blush: 1, nod: -0.04, tilt: -0.08, lean: -0.06, away: 0.3, mark: '///!' },
  // 단호: 웃지도 붉어지지도 않고 똑바로 보며 몸을 뺀다
  firm: { face: { angry: 0.5, sad: 0.15 }, lean: -0.16, nod: -0.03, mark: '' },
  curious: { face: { surprised: 0.2 }, tilt: 0.3, lean: 0.1, mark: '?' },
  touched: { face: { soft: 0.75, sad: 0.35 }, blush: 0.7, tilt: 0.06, mark: '' },
};

// 머리 색. 색을 늘리려면 아래에 한 줄 넣는다. 설정 화면에는 저절로 나타난다.
import { rgb, type Rgb } from './paint.ts';

const BASE = rgb('#5d3f3f'); // 모델의 원래 머리 색
export const HAIRS = {
  brown: { label: '갈색', color: null }, // 원래 색이라 물들이지 않는다
  black: { label: '검정', color: rgb('#2c2a33') },
  ash: { label: '애쉬', color: rgb('#8f8480') },
  blonde: { label: '금발', color: rgb('#c49a68') },
} satisfies Record<string, { label: string; color: Rgb | null }>;
export type Hair = keyof typeof HAIRS;

// 결과 윤기의 명암은 그대로 두고 색만 바꾼다. 원래 색보다 밝던 곳은 새 색에서도 그만큼 밝다
export function dye(data: Uint8ClampedArray, to: Rgb, from: Rgb = BASE): void {
  for (let i = 0; i < data.length; i += 4) for (let k = 0; k < 3; k++) data[i + k] = (data[i + k] / from[k]) * to[k];
}

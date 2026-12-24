// 머리 색. 색을 늘리려면 아래에 한 줄 넣는다. 설정 화면에는 저절로 나타난다.
import { rgb, type Rgb } from './paint.ts';

const BASE = rgb('#5d3f3f'); // 모델의 원래 머리 색
export const HAIRS = {
  brown: { label: '갈색', color: null }, // 원래 색이라 물들이지 않는다
  black: { label: '검정', color: rgb('#2c2a33') },
  ash: { label: '애쉬', color: rgb('#a79c99') },
  blonde: { label: '금발', color: rgb('#deb67e') },
} satisfies Record<string, { label: string; color: Rgb | null }>;
export type Hair = keyof typeof HAIRS;

const light = (c: ArrayLike<number>) => 0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2];

// 밝기만 남기고 새 색을 입힌다. 원래 색이던 곳이 새 색이 되고, 그보다 밝던 곳은 새 색에서도 밝다.
// 모델의 그림은 뿌리가 아주 어둡고 머리끝은 따로 회색빛으로 그려져 있다. 그래서 색을 그대로 곱하면
// 밝게 물들였을 때 뿌리는 갈색으로 남고 머리끝에는 청록빛이 돈다. 밝은 색일수록 명암의 차이를 줄여 고르게 물들인다
export function dye(data: Uint8ClampedArray, to: Rgb, from: Rgb = BASE): void {
  const base = light(from) * 255;
  const soften = Math.min(1, Math.max(0.35, light(from) / light(to)));
  const most = 1 / Math.max(...to); // 이보다 밝아지면 하얗게 날아가 색이 바랜다
  for (let i = 0; i < data.length; i += 4) {
    const shade = Math.min(most, (light(data.subarray(i, i + 3)) / base) ** soften);
    for (let k = 0; k < 3; k++) data[i + k] = to[k] * 255 * shade;
  }
}

// 옷감을 그리는 도구. 색과 선을 몸의 높이(y)와 좌우(x)로 적는다. 단위는 미터이고, 팔을 벌리고 선 자세가 기준이다.
export type Rgb = [number, number, number];
// 옷감의 한 점. front: 몸 앞쪽인지, light: 원래 그림의 명암(주름), side: 가운데에서 떨어진 거리
export type Spot = { x: number; y: number; z: number; side: number; front: boolean; u: number; v: number; light: number };
export type Paint = [...Rgb, number]; // 마지막은 천이 있으면 1, 없으면 0
// null이면 원래 그림을 그대로 둔다
export type Look = { top: (p: Spot) => Paint | null; bottom: (p: Spot) => Paint | null; body: (p: Spot) => Paint | null };

export const rgb = (hex: string): Rgb => [1, 3, 5].map((i) => parseInt(hex.slice(i, i + 2), 16) / 255) as Rgb;
export const NONE: Paint = [0, 0, 0, 0];
export const clamp = (v: number) => Math.min(1, Math.max(0, v));
// 두께가 half인 선. 가장자리를 부드럽게 흐린다
export const line = (distance: number, half: number, soft = 0.0009) => clamp((half + soft - Math.abs(distance)) / soft);
export const mix = (a: Rgb, b: Rgb, t: number): Rgb => [0, 1, 2].map((i) => a[i] + (b[i] - a[i]) * t) as Rgb;
export const cloth = (color: Rgb, light = 1): Paint => [color[0] * light, color[1] * light, color[2] * light, 1];
export const knit = (along: number, step = 0.0042) => 0.93 + 0.07 * Math.abs(Math.sin((along / step) * Math.PI)); // 골지

// 겉옷 그림에서 어느 조각인지
export const isSleeve = ({ u, v }: Spot) => v < 0.5 && (u < 0.305 || u > 0.695);
// 그림에서 옷깃 조각이 있는 자리에는 소매 안쪽도 걸쳐 있다. 목 가까이(0.12 안쪽)만 옷깃으로 본다. 아니면 팔을 들 때 소매가 뚫려 보인다
export const isCollar = ({ u, v, side }: Spot) => side < 0.12 && v < 0.425 && u > 0.23 && u < 0.77 && (v < 0.31 || (u > 0.325 && u < 0.675));

// 안에 입은 옷은 겉옷 그림의 벌어진 자리에 그린다. 피부 재질 위에만 그리면 살색으로 물들어 맨살처럼 보인다.
// 몸에도 같은 색을 칠해 두어, 움직일 때 틈이 벌어져도 천이 보이게 한다
export type Inner = { neck: (p: Spot) => number; paint: (p: Spot) => Paint };
export const under = ({ neck, paint }: Inner, p: Spot, gap: number): Paint => {
  if (p.y > neck(p)) return NONE;
  const [r, g, b] = paint(p);
  return cloth([r, g, b], 1 - 0.16 * clamp(1 - gap / 0.012)); // 겉옷이 드리운 그늘
};
// 몸 그림에는 머리카락 밑의 두피도 들어 있다. 목 위(TORSO.top)로는 칠하지 않아야 머리카락 사이로 옷감이 비치지 않는다
const TORSO = { bottom: 0.86, top: 1.38, half: 0.17, neck: 0.07 };
export const onBody = ({ neck, paint }: Inner, p: Spot): Paint | null =>
  p.side < TORSO.half && p.y > TORSO.bottom && p.y < TORSO.top && (p.side > TORSO.neck || p.y < neck(p)) ? paint(p) : null;
export const stripes = (along: number, at: number[], half = 0.0032) => Math.max(...at.map((a) => line(along - a, half)));

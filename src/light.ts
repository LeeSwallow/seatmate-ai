import { Color } from 'three';
import type { ThemeId } from '../shared/rules.ts';

// 하루의 빛. 시각을 넣으면 그 순간의 빛이 나온다. 중간 시각은 앞뒤 기준값을 섞는다.
export type Light = {
  top: Color; // 하늘 위쪽
  bottom: Color; // 지평선
  city: Color; // 건물 색
  sun: Color; // 창으로 들어오는 빛
  sunPower: number;
  sunHigh: number; // 해 높이(도). 실제 정오처럼 높으면 빛이 책상에 닿지 않아 낮게 둔다
  sunSide: number; // 해의 좌우 위치. 커질수록 오른쪽 창에서 들어온다
  room: Color; // 방 전체의 은은한 빛
  roomPower: number;
  fill: number; // 얼굴이 읽히게 하는 앞쪽 빛
  lamp: number; // 스탠드
  screen: number; // 모니터 화면이 얼굴에 비치는 빛
  shaft: number; // 빛줄기
  dust: number; // 먼지
  night: number; // 건물 창의 불빛
};

type Row = [hour: number, top: string, bottom: string, city: string, sun: string, sunPower: number, sunHigh: number, sunSide: number,
  room: string, roomPower: number, fill: number, lamp: number, screen: number, shaft: number, dust: number, night: number];

// prettier-ignore
const DAY: Row[] = [
  [0,    '#070b20', '#1c2550', '#0b1026', '#8fa6ff', 0.5, 34, 0.9, '#5a68a8', 0.75, 0.22, 3.2, 0.9,  0.05, 0.25, 1],
  [5,    '#0c1230', '#34406f', '#10162f', '#8fa6ff', 0.5, 30, 0.9, '#6070ac', 0.8,  0.24, 2.8, 0.8,  0.05, 0.2,  0.8],
  [6.5,  '#5d74ad', '#ffc3a0', '#54618c', '#ffb88a', 3.6, 17, 1.0, '#b6b4d6', 1.1,  0.5,  0.9, 0.35, 0.35, 0.6,  0.25],
  [9,    '#79b7e8', '#fdebd0', '#8fa5c4', '#ffdca8', 6.5, 24, 0.85, '#dfe6f2', 1.25, 0.7, 0,   0.1,  0.5,  0.85, 0],
  [13,   '#56a5e6', '#d8eefb', '#93abc9', '#fff1d6', 6.2, 34, 0.22, '#e9f0f7', 1.45, 0.75, 0,   0.05, 0.32, 0.55, 0],
  [16.5, '#6d9fd8', '#ffe2b4', '#8d98b8', '#ffd08c', 7, 23, 0.8, '#ecdfd6', 1.2,  0.65, 0,   0.1,  0.55, 0.95, 0],
  [18.3, '#4b4a8c', '#ff8d55', '#4c4368', '#ff8a45', 7, 15, 1.0, '#bd9bb0', 0.95, 0.45, 0.9, 0.3,  0.75, 1.1,  0.45],
  [19.7, '#1d2458', '#a35a72', '#231f45', '#b98bd0', 0.9, 14, 1.0, '#7a74ac', 0.95, 0.3,  2.6, 0.7,  0.12, 0.35, 0.9],
  [21.5, '#070b20', '#1c2550', '#0b1026', '#8fa6ff', 0.5, 34, 0.9, '#5a68a8', 0.75, 0.22, 3.2, 0.9,  0.05, 0.25, 1],
];

const read = (r: Row): Light => ({
  top: new Color(r[1]), bottom: new Color(r[2]), city: new Color(r[3]), sun: new Color(r[4]),
  sunPower: r[5], sunHigh: r[6], sunSide: r[7], room: new Color(r[8]), roomPower: r[9],
  fill: r[10], lamp: r[11], screen: r[12], shaft: r[13], dust: r[14], night: r[15],
});

// a에서 b로 t만큼 섞는다
export function mixLight(a: Light, b: Light, t: number): Light {
  const out = {} as Record<string, Color | number>;
  for (const key of Object.keys(a) as (keyof Light)[]) {
    const [from, to] = [a[key], b[key]];
    out[key] = typeof from === 'number' ? from + ((to as number) - from) * t : from.clone().lerp(to as Color, t);
  }
  return out as Light;
}

function daylight(hour: number): Light {
  const next = DAY.findIndex((r) => r[0] > hour);
  if (next === -1) return read(DAY[DAY.length - 1]);
  const [a, b] = [DAY[next - 1], DAY[next]];
  return mixLight(read(a), read(b), (hour - a[0]) / (b[0] - a[0]));
}

// hour는 0~24. 18시 30분이면 18.5
export function lightAt(hour: number, theme: ThemeId = 'auto'): Light {
  if (theme === 'sunset') return daylight(18.3);
  if (theme === 'snow') return { ...daylight(22), shaft: 0, roomPower: 0.85 };
  const light = daylight(hour);
  if (theme !== 'rain') return light;
  // 비구름은 해를 가리고 색을 빼앗는다. 대신 스탠드를 일찍 켠다.
  const gray = new Color('#8b99a8');
  const dim = 1 - light.night * 0.75;
  return {
    ...light,
    top: light.top.lerp(gray.clone().multiplyScalar(0.55 * dim), 0.8),
    bottom: light.bottom.lerp(gray.clone().multiplyScalar(dim), 0.75),
    city: light.city.lerp(gray.clone().multiplyScalar(0.5 * dim), 0.6),
    sun: new Color('#c9d6e6'),
    sunPower: light.sunPower * 0.18,
    room: light.room.lerp(new Color('#a9b6c6'), 0.6),
    roomPower: light.roomPower * 0.85,
    lamp: Math.max(light.lamp, 1.8),
    screen: Math.max(light.screen, 0.4),
    shaft: 0,
    dust: light.dust * 0.15,
  };
}

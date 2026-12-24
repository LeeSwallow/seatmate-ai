// 구도와 화면 전환. 어떤 순간에 무엇을 쓰는지는 docs/direction-guide.md에 있다.
import { Vector3 } from 'three';

export type Shot = 'seat' | 'front' | 'close' | 'eyes' | 'profile' | 'wide' | 'desk' | 'window' | 'low' | 'monitor';
type Point = readonly [number, number, number];
// keep: 화면이 좁아져도 꼭 보여야 하는 것. on은 그 가운데('head'는 하린의 얼굴), width는 좌우 너비(미터)
// 가로 화면에서는 from, to, fov를 그대로 쓰고, 세로 화면처럼 keep이 잘릴 때만 stage/framing.ts가 고친다
export type Keep = { on: 'head' | Point; width: number };
const HARIN: Point = [0.08, 1.02, 0.05]; // 앉은 하린의 윗몸 가운데
export const HEAD: Point = [0.02, 1.12, 0]; // 하린의 얼굴. 하린을 불러오기 전에만 쓰고, 그 뒤로는 실제 머리를 따라간다
// widest: 방을 보여 주는 구도가 넓힐 수 있는 화각, face: 머리뼈에서 얼굴 가운데까지의 높이, slack: 얼굴이 이만큼 움직이는 동안은 카메라가 따라가지 않는다
export const FIT = { widest: 62, face: 0.07, slack: 0.035 };
export const SHOTS: Record<Shot, { label: string; from: Point; to: Point; fov: number; keep: Keep }> = {
  seat: { label: '옆자리', from: [0.5, 1.14, 1.32], to: [0.1, 0.98, 0], fov: 36, keep: { on: [0.3, 1.02, 0.15], width: 1.05 } }, // 평소 시점. 하린과 하린의 화면이 함께 보인다
  front: { label: '정면', from: [0.94, 1.2, 1.02], to: [0.16, 0.97, 0], fov: 40, keep: { on: HARIN, width: 0.7 } }, // 하린의 얼굴이 정면에 가깝게 보인다
  close: { label: '얼굴', from: [0.36, 1.13, 0.98], to: [0.05, 1.07, 0], fov: 25, keep: { on: 'head', width: 0.34 } }, // 표정이 중요한 말
  eyes: { label: '눈', from: [0.3, 1.13, 0.8], to: [0.04, 1.1, 0.01], fov: 15, keep: { on: 'head', width: 0.2 } }, // 한 씬에 한 번만
  profile: { label: '옆얼굴', from: [0.8, 1.1, 1.0], to: [0.12, 1.0, 0], fov: 30, keep: { on: 'head', width: 0.44 } }, // 일하는 모습
  wide: { label: '방 전체', from: [-0.75, 1.5, 2.7], to: [0.35, 1.08, -0.5], fov: 40, keep: { on: [0.3, 1, 0.3], width: 1.7 } }, // 거리감, 시간의 흐름
  desk: { label: '책상 위', from: [0.16, 1.3, 1.0], to: [0.5, 0.76, 0.16], fov: 30, keep: { on: [0.34, 0.78, 0.2], width: 0.62 } }, // 손, 쪽지, 키보드
  window: { label: '창밖', from: [0.9, 1.2, 1.0], to: [0.75, 1.55, -1.6], fov: 40, keep: { on: [0.75, 1.45, -1.2], width: 1 } }, // 말을 고르는 사이
  low: { label: '올려다보기', from: [0.62, 0.92, 1.0], to: [0.02, 1.1, 0], fov: 32, keep: { on: 'head', width: 0.4 } }, // 책상에 엎드린 시점
  monitor: { label: '내 모니터', from: [-0.2, 1.0, 1.42], to: [0.74, 1.0, 1.42], fov: 30, keep: { on: [0.74, 1.0, 1.42], width: 0 } }, // 오른쪽으로 90도 돌아본다. 화면을 채우는 거리는 카메라가 따로 잰다
};
// 손으로 둘러볼 수 있는 구도와 범위(도, 미터). yaw는 방 앞쪽(+z)에서 오른쪽으로 잰 각도다
export const ORBIT = {
  shots: ['seat', 'front', 'wide', 'profile'] as Shot[],
  yaw: [-62, 60], pitch: [1, 38], zoom: [0.62, 1.6] as [number, number],
  turn: 110, // 화면 짧은 쪽만큼 끌면 도는 각도
  wheel: 0.0016,
  slop: 8, // 이만큼은 움직여도 누른 것으로 본다(픽셀)
  room: { min: new Vector3(-3.2, 0.95, -1.1), max: new Vector3(3.3, 2.9, 3.6) },
};
// 평소에 고를 수 있는 시점
export const ANGLES = ['seat', 'front', 'wide'] as const;
export type Angle = (typeof ANGLES)[number];

// 넘어가는 방법: 부드럽게 이동, 바로, 어두워졌다, 빛으로 하얘졌다
export type Cut = 'move' | 'cut' | 'fade' | 'light';
export const CUTS: Record<Cut, { label: string; veil?: string }> = {
  move: { label: '이동' },
  cut: { label: '바로' },
  fade: { label: '어둠', veil: '#0d1020' },
  light: { label: '빛', veil: '#fff3df' },
};
export const VEIL = { cover: 0.46, reveal: 0.7 };

export const CAMERA = {
  follow: 5.2, // 구도를 옮기는 빠르기
  travel: 1.4, // 옮기기가 끝난 것으로 보는 시간
  sway: { x: 0.22, y: 0.1 }, // 마우스에 따라 움직이는 거리
  zoom: { speed: 2.2, near: 0.25, up: 0.12 },
  inset: 3.4,
};
// 내 모니터. 자리(seat) 기준 위치와 화면 크기. 옆자리 시점의 카메라보다 앞에 있어야 화면을 가리지 않는다
export const MONITOR = { x: -1.42, y: 1.0, z: 0.74, width: 0.56, height: 0.35, fill: 0.86 };

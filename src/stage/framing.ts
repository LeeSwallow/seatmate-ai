// 구도를 화면 비율에 맞춘다. 적어 둔 구도(가로 화면 기준)에서 꼭 보여야 하는 것이 잘리면, 잘리지 않을 만큼만 고친다.
//   1. 방을 보여 주는 구도는 화각을 넓힌다. 얼굴을 보는 구도는 넓히면 얼굴이 일그러져서 넓히지 않는다
//   2. 그래도 모자라면 보는 방향은 그대로 두고 옆으로 옮겨, 보여야 하는 것을 가운데로 가져온다
//   3. 그래도 모자라면 뒤로 물러선다
import * as THREE from 'three';
import { FIT, type Keep } from '../config/camera.ts';

type Point = readonly [number, number, number];
export type Frame = { from: THREE.Vector3; to: THREE.Vector3; fov: number };
const UP = new THREE.Vector3(0, 1, 0);

// 얼굴을 따라가는 기준점. 숨 쉬거나 끄덕이는 만큼(slack)은 그대로 두고, 그보다 멀어지면 멀어진 만큼만 끌려간다.
// 이것이 없으면 화면이 좁을 때 고개가 움직일 때마다 카메라가 함께 흔들린다
export function follow(anchor: THREE.Vector3, head: THREE.Vector3, slack: number): THREE.Vector3 {
  const gap = anchor.distanceTo(head);
  return gap > slack ? anchor.lerp(head, 1 - slack / gap) : anchor;
}

export function fit(shot: { from: Point; to: Point; fov: number; keep: Keep }, aspect: number, head: THREE.Vector3): Frame {
  const from = new THREE.Vector3(...shot.from);
  const to = new THREE.Vector3(...shot.to);
  const face = shot.keep.on === 'head';
  const center = (face ? head.clone() : new THREE.Vector3(...(shot.keep.on as Point))).sub(from);
  const view = to.clone().sub(from).normalize();
  const right = view.clone().cross(UP).normalize();
  const need = shot.keep.width / 2;
  const depth = center.dot(view);
  let side = center.dot(right); // 보여야 하는 것이 화면 가운데에서 벗어난 거리
  let tan = Math.tan(THREE.MathUtils.degToRad(shot.fov / 2));
  if (depth <= 0 || depth * tan * aspect >= need + Math.abs(side)) return { from, to, fov: shot.fov };

  if (!face) tan = THREE.MathUtils.clamp((need + Math.abs(side)) / (depth * aspect), tan, Math.tan(THREE.MathUtils.degToRad(FIT.widest / 2)));
  const half = depth * tan * aspect;
  const over = Math.abs(side) - Math.max(0, half - need);
  if (over > 0) {
    const shift = right.clone().multiplyScalar(Math.sign(side) * over);
    from.add(shift);
    to.add(shift);
    side -= Math.sign(side) * over;
  }
  if (half < need) from.addScaledVector(view, -depth * (need / half - 1));
  return { from, to, fov: face ? shot.fov : THREE.MathUtils.radToDeg(Math.atan(tan)) * 2 };
}

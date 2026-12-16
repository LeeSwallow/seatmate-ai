import * as THREE from 'three';
import type { VRM, VRMHumanBoneName } from '@pixiv/three-vrm';
import type { Arm } from '../config/poses.ts';

const V = () => new THREE.Vector3();
const Q = () => new THREE.Quaternion();
const spot = (o: THREE.Object3D) => o.getWorldPosition(V());
const facing = (o: THREE.Object3D) => o.getWorldQuaternion(Q());

// 뻗은 방향(point)과 손바닥 방향(palm)으로 회전을 만든다
const frame = (point: THREE.Vector3, palm: THREE.Vector3) => {
  const x = point.clone().normalize();
  const z = x.clone().cross(palm).normalize();
  return Q().setFromRotationMatrix(new THREE.Matrix4().makeBasis(x, z.clone().cross(x), z));
};

// 팔의 축을 따라 비틀린 만큼만 떼어 낸다. 하린의 팔뼈는 x축을 따라 뻗어 있다
const twistOf = (q: THREE.Quaternion) => {
  const t = q.w < 0 ? Q().set(-q.x, 0, 0, -q.w) : Q().set(q.x, 0, 0, q.w);
  return t.lengthSq() < 1e-8 ? Q() : t.normalize();
};

// 손목을 놓을 곳, 손이 향하는 방향, 팔꿈치가 향하는 방향. 모두 월드 좌표다
export type Reach = { wrist: THREE.Vector3; point: THREE.Vector3; palm: THREE.Vector3; pole: THREE.Vector3 };

const UPPER_TWIST = 0.35; // 위팔에 남길 비틀림. 더 남기면 소매와 리본이 늘어난다
const WRIST_TWIST = 0.5; // 손목의 비틀림을 아래팔과 나누는 비율

// 팔 하나의 리그. 손이 갈 곳만 정하면 어깨, 팔꿈치, 손목이 사람처럼 따라온다.
export class ArmRig {
  readonly upper: THREE.Object3D;
  readonly lower: THREE.Object3D;
  readonly hand: THREE.Object3D;
  readonly tip: THREE.Object3D;
  private flat: THREE.Quaternion; // T자로 섰을 때의 손 방향

  constructor(vrm: VRM, arm: Arm, side: number) {
    const bone = (name: string) => vrm.humanoid.getNormalizedBoneNode(`${arm}${name}` as VRMHumanBoneName)!;
    this.upper = bone('UpperArm');
    this.lower = bone('LowerArm');
    this.hand = bone('Hand');
    this.tip = bone('MiddleDistal') ?? this.hand;
    this.flat = frame(new THREE.Vector3((arm === 'right' ? -1 : 1) * side, 0, 0), new THREE.Vector3(0, -1, 0)).invert();
  }

  // weight가 0이면 지금 자세 그대로, 1이면 목표에 닿는다
  reach({ wrist, point, palm, pole }: Reach, weight: number) {
    if (weight < 0.005) return;
    this.upper.updateWorldMatrix(true, true);
    const hold = facing(this.hand);
    const target = spot(this.hand).lerp(wrist, weight);
    this.bend(target);
    this.swivel(pole, weight);
    this.turnHand(hold.slerp(frame(point, palm).multiply(this.flat), weight));
    this.relax();
  }

  // 손의 방향은 두고 손목만 옮긴다
  shift(by: THREE.Vector3) {
    const hold = facing(this.hand);
    this.bend(spot(this.hand).add(by));
    this.turnHand(hold);
    this.relax();
  }

  // 팔꿈치를 굽히거나 펴서 손목을 목표에 놓는다
  private bend(target: THREE.Vector3) {
    const [s, e, w] = [spot(this.upper), spot(this.lower), spot(this.hand)];
    const [a, b] = [s.distanceTo(e), e.distanceTo(w)];
    const c = THREE.MathUtils.clamp(s.distanceTo(target), Math.abs(a - b) + 0.01, (a + b) * 0.995);
    const [toS, toW] = [s.clone().sub(e).normalize(), w.clone().sub(e).normalize()];
    const now = Math.acos(THREE.MathUtils.clamp(toS.dot(toW), -1, 1));
    const want = Math.acos(THREE.MathUtils.clamp((a * a + b * b - c * c) / (2 * a * b), -1, 1));
    const hinge = toS.cross(toW);
    if (hinge.lengthSq() < 1e-6) hinge.set(0, 1, 0);
    this.spin(this.lower, Q().setFromAxisAngle(hinge.normalize(), want - now));
    this.spin(this.upper, Q().setFromUnitVectors(spot(this.hand).sub(s).normalize(), target.clone().sub(s).normalize()));
  }

  // 어깨와 손목은 그대로 두고 팔꿈치만 돌려 자연스러운 쪽으로 내린다
  private swivel(pole: THREE.Vector3, weight: number) {
    const s = spot(this.upper);
    const axis = spot(this.hand).sub(s).normalize();
    const flat = (v: THREE.Vector3) => v.projectOnPlane(axis).normalize();
    const [now, want] = [flat(spot(this.lower).sub(s)), flat(pole.clone())];
    if (now.lengthSq() < 0.5 || want.lengthSq() < 0.5) return;
    const angle = Math.atan2(axis.dot(now.clone().cross(want)), now.dot(want));
    this.spin(this.upper, Q().setFromAxisAngle(axis, angle * weight));
  }

  // 비틀림을 사람처럼 나눈다. 위팔은 조금만, 나머지는 아래팔과 손목이 맡는다
  private relax() {
    const over = twistOf(this.upper.quaternion).slerp(Q(), UPPER_TWIST);
    this.upper.quaternion.multiply(over.clone().invert());
    this.lower.quaternion.premultiply(over);
    const share = Q().slerp(twistOf(this.hand.quaternion), WRIST_TWIST);
    this.lower.quaternion.multiply(share);
    this.hand.quaternion.premultiply(share.invert());
    this.upper.updateMatrixWorld(true);
  }

  private turnHand(world: THREE.Quaternion) {
    this.hand.quaternion.copy(facing(this.hand.parent!).invert().multiply(world));
    this.hand.updateMatrixWorld(true);
  }

  private spin(o: THREE.Object3D, world: THREE.Quaternion) {
    const parent = facing(o.parent!);
    o.quaternion.premultiply(parent.clone().invert().multiply(world).multiply(parent));
    o.updateMatrixWorld(true);
  }
}

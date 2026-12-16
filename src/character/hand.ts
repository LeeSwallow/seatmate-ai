import * as THREE from 'three';
import type { VRM, VRMHumanBoneName } from '@pixiv/three-vrm';
import { FINGERS, type Arm, type Finger, type Grip } from '../config/poses.ts';
import { TOUCH } from '../config/motion.ts';
import { Spring } from '../core/spring.ts';

const JOINTS = ['Proximal', 'Intermediate', 'Distal'] as const;
const THUMB = ['ThumbMetacarpal', 'ThumbProximal', 'ThumbDistal'] as const;
export const DIGITS = [...THUMB, ...FINGERS.flatMap((finger) => JOINTS.map((joint) => `${finger}${joint}` as const))];
const UP = new THREE.Vector3(0, 1, 0);
const FORWARD = new THREE.Vector3(0, 0, 1);

// 손 하나의 리그. 손가락마다 굽힘과 벌림을 따로 갖고, 손끝이 책상이나 글쇠에 닿도록 손가락마다 푼다.
export class HandRig {
  private chains: Record<Finger, THREE.Object3D[]>;
  private sign: number; // 안쪽으로 굽는 방향
  private side: number;
  private bends = Object.fromEntries(FINGERS.map((f) => [f, new Spring()])) as Record<Finger, Spring>;

  constructor(vrm: VRM, arm: Arm, side: number) {
    this.sign = arm === 'right' ? 1 : -1;
    this.side = side;
    const bone = (name: string) => vrm.humanoid.getNormalizedBoneNode(`${arm}${name}` as VRMHumanBoneName)!;
    this.chains = Object.fromEntries(FINGERS.map((f) => [f, JOINTS.map((joint) => bone(`${f}${joint}`))])) as Record<Finger, THREE.Object3D[]>;
  }

  // 손 모양을 마디 열다섯 개의 회전으로 바꾼다. 엄지는 사람의 편한 손(rest)과 손 옆에 편 엄지를 섞어 시작한다
  shape(grip: Grip, rest: (name: string) => THREE.Quaternion | null): THREE.Quaternion[] {
    const [inward, bend, beside = 0] = grip.thumb;
    const thumb = THUMB.map((name, j) => {
      const q = (rest(name) ?? new THREE.Quaternion()).slerp(new THREE.Quaternion(), beside);
      return j ? q.multiply(this.curl(bend * (j === 1 ? 0.6 : 1))) : q.premultiply(this.sway(-inward));
    });
    return [...thumb, ...FINGERS.flatMap((f) => {
      const [first, middle, last, spread] = grip[f];
      return [this.sway(spread).multiply(this.curl(first)), this.curl(middle), this.curl(last)];
    })];
  }

  // 손끝을 바닥에 댄다. lift는 바닥에서 띄울 높이(미터)다
  touch(ground: (tip: THREE.Vector3) => number, lift: (finger: Finger) => number, weight: number, dt: number) {
    for (const finger of FINGERS) {
      const [first, middle, last] = this.chains[finger];
      const base = [first.quaternion.clone(), middle.quaternion.clone()];
      const bend = (angle: number) => {
        first.quaternion.copy(base[0]).multiply(this.curl(angle));
        middle.quaternion.copy(base[1]).multiply(this.curl(angle * TOUCH.follow));
        first.updateMatrixWorld(true);
      };
      const gap = (angle: number) => {
        bend(angle);
        const tip = this.tip(middle, last);
        return tip.y - ground(tip) - TOUCH.skin - lift(finger);
      };
      let want = 0;
      if (weight > 0.01) {
        // 굽힐수록 손끝이 내려가므로 반씩 좁혀 가면 닿는 각도가 나온다
        let [lo, hi] = TOUCH.range;
        for (let i = 0; i < 7; i++) {
          want = (lo + hi) / 2;
          if (gap(want) > 0) lo = want;
          else hi = want;
        }
      }
      bend(this.bends[finger].to(want * weight, TOUCH.speed, dt));
    }
  }

  private tip(middle: THREE.Object3D, last: THREE.Object3D) {
    const end = last.getWorldPosition(new THREE.Vector3());
    const length = end.distanceTo(middle.getWorldPosition(new THREE.Vector3())) * TOUCH.tip;
    const along = new THREE.Vector3(-this.sign * this.side, 0, 0).applyQuaternion(last.getWorldQuaternion(new THREE.Quaternion()));
    return end.addScaledVector(along, length);
  }

  private curl = (angle: number) => new THREE.Quaternion().setFromAxisAngle(FORWARD, angle * this.sign * this.side);
  private sway = (angle: number) => new THREE.Quaternion().setFromAxisAngle(UP, angle * this.sign);
}

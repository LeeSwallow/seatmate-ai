import * as THREE from 'three';
import type { VRMHumanBoneName } from '@pixiv/three-vrm';

type Clip = { duration: number; frames: number; bones: Partial<Record<VRMHumanBoneName, number[]>> };
export type Library = Record<string, Clip>;

// 사람이 움직인 기록(public/motions.json)을 읽는 곳. 시각을 주면 그때 뼈의 회전을 돌려준다.
export class MotionLibrary {
  private clips: Library;
  private side: number;

  constructor(clips: Library, side: number) {
    this.clips = clips;
    this.side = side;
  }

  get names() {
    return Object.keys(this.clips);
  }

  duration(name: string) {
    return this.clips[name]?.duration ?? 0;
  }

  sample(name: string, bone: VRMHumanBoneName, time: number, loop = true): THREE.Quaternion | null {
    const clip = this.clips[name];
    const track = clip?.bones[bone];
    if (!track) return null;
    const at = Math.max(0, loop ? time % clip.duration : Math.min(time, clip.duration)) / clip.duration * clip.frames;
    const read = (i: number) => new THREE.Quaternion(...(track.slice(i * 4, i * 4 + 4) as [number, number, number, number]));
    const a = Math.min(Math.floor(at), clip.frames - 1);
    const b = loop ? (a + 1) % clip.frames : Math.min(a + 1, clip.frames - 1);
    const q = read(a).slerp(read(b), at - Math.floor(at));
    return this.side < 0 ? q.set(-q.x, q.y, -q.z, q.w) : q; // VRM 0.x는 앞뒤와 좌우 축이 반대다
  }

  // 첫 자세에서 얼마나 움직였는지만 돌려준다. 고개처럼 시선과 섞어 써야 하는 뼈에 쓴다
  change(name: string, bone: VRMHumanBoneName, time: number, from: number, loop: boolean) {
    const now = this.sample(name, bone, time, loop);
    const start = this.sample(name, bone, from, loop);
    return now && start ? start.invert().multiply(now) : null;
  }
}

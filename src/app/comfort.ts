// 쓰다듬을 때 하린이 편안해지는 정도(0~1). 쓸어 줄 때마다 오르고, 손을 떼면 천천히 가라앉는다.
// 가까운 사이일수록 빨리, 끝까지 오른다. 처음 만난 사이에서는 어색해서 조금만 오른다.
import { PET } from '../config/motion.ts';

export class Comfort {
  private value = 0;
  private left: number | null = null; // 손을 뗀 때(밀리초). 손을 얹고 있는 동안에는 null

  // close: 얼마나 가까운 사이인지(0~1), now: 지금(밀리초). 쓸어 준 뒤의 값을 돌려준다
  stroke(close: number, now: number): number {
    const top = PET.shy + (1 - PET.shy) * close;
    this.value = Math.min(top, this.at(now) + PET.gain * (0.5 + close / 2));
    this.left = null;
    return this.value;
  }

  leave(now: number) {
    this.value = this.at(now);
    this.left = now;
  }

  at(now: number): number {
    return this.left === null ? this.value : Math.max(0, this.value - (PET.fade * (now - this.left)) / 1000);
  }
}

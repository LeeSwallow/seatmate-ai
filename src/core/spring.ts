import * as THREE from 'three';

// 임계 감쇠 스프링. 천천히 출발해 천천히 멈추므로 고개나 몸이 튀지 않고 머리카락도 얌전하다.
// omega가 클수록 빨리 따라간다. 어떤 간격으로 불러도 발산하지 않는다.
export class Spring {
  value: number;
  private speed = 0;

  constructor(value = 0) {
    this.value = value;
  }

  to(target: number, omega: number, dt: number) {
    const gap = this.value - target;
    const push = (this.speed + omega * gap) * dt;
    const fade = Math.exp(-omega * dt);
    this.speed = (this.speed - omega * push) * fade;
    this.value = target + (gap + push) * fade;
    return this.value;
  }
}

// 회전을 따라가는 스프링. 각도 세 개를 따로 움직이면 도중에 관절이 비틀리므로 쿼터니언으로 잇는다
export class Turn {
  readonly value = new THREE.Quaternion();
  private parts: Spring[];

  constructor(start: THREE.Quaternion) {
    this.value.copy(start);
    this.parts = start.toArray().map((v) => new Spring(v));
  }

  to(target: THREE.Quaternion, omega: number, dt: number) {
    const near = this.value.dot(target) < 0 ? -1 : 1; // 짧은 쪽으로 돈다
    this.parts.forEach((part, i) => part.to(target.toArray()[i] * near, omega, dt));
    return this.value.fromArray(this.parts.map((part) => part.value)).normalize();
  }
}

export const springs = <K extends string>(...keys: K[]) => Object.fromEntries(keys.map((k) => [k, new Spring()])) as Record<K, Spring>;

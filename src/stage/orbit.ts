// 손으로 둘러보기. 끌면 하린 둘레로 돌고, 두 손가락이나 휠로 다가가고 물러난다. 구도가 바뀌면 제자리로 돌아온다.
import * as THREE from 'three';
import { ORBIT } from '../config/camera.ts';

const RAD = Math.PI / 180;

export class Orbit {
  on = true; // 둘러볼 수 있는 구도인가
  held = false; // 하린을 쓰다듬는 동안은 끌어도 돌지 않는다
  private want = { yaw: 0, pitch: 0, zoom: 1 };
  private fingers = new Map<number, { x: number; y: number }>();
  private travel = 0; // 이번에 끈 거리
  private polar = new THREE.Spherical();

  constructor(canvas: HTMLCanvasElement) {
    canvas.addEventListener('pointerdown', (ev) => {
      if (ev.button) return;
      if (!this.fingers.size) this.travel = 0;
      this.fingers.set(ev.pointerId, { x: ev.clientX, y: ev.clientY });
    });
    addEventListener('pointermove', (ev) => {
      const last = this.fingers.get(ev.pointerId);
      if (!last || !this.on || this.held) return;
      const before = this.spread();
      const [dx, dy] = [ev.clientX - last.x, ev.clientY - last.y];
      this.fingers.set(ev.pointerId, { x: ev.clientX, y: ev.clientY });
      this.travel += Math.hypot(dx, dy);
      if (this.travel < ORBIT.slop) return; // 누르려다 조금 움직인 손가락
      if (!canvas.hasPointerCapture(ev.pointerId)) canvas.setPointerCapture(ev.pointerId);
      if (this.fingers.size > 1) return this.scale(before / this.spread());
      const turn = ORBIT.turn / Math.min(innerWidth, innerHeight);
      this.want.yaw -= dx * turn;
      this.want.pitch += dy * turn * 0.6;
    });
    for (const type of ['pointerup', 'pointercancel'] as const) addEventListener(type, (ev) => this.fingers.delete(ev.pointerId));
    // 끌고 난 뒤의 클릭은 누른 것으로 치지 않는다
    canvas.addEventListener('click', (ev) => this.travel >= ORBIT.slop && ev.stopImmediatePropagation(), { capture: true });
    canvas.addEventListener('wheel', (ev) => {
      if (!this.on) return;
      ev.preventDefault();
      this.scale(Math.exp(THREE.MathUtils.clamp(ev.deltaY, -60, 60) * ORBIT.wheel));
    }, { passive: false });
  }

  get dragging() {
    return this.fingers.size > 0 && this.travel >= ORBIT.slop;
  }

  reset() {
    this.want = { yaw: 0, pitch: 0, zoom: 1 };
  }

  private spread() {
    const [a, b] = [...this.fingers.values()];
    return a && b ? Math.max(1, Math.hypot(a.x - b.x, a.y - b.y)) : 1;
  }

  private scale(by: number) {
    this.want.zoom = THREE.MathUtils.clamp(this.want.zoom * by, ...ORBIT.zoom);
  }

  // 원래 자리(spot)를 focus 둘레로 돌린다. 벽, 책상, 하린의 화면을 뚫지 않는 데까지만 간다
  apply(spot: THREE.Vector3, focus: THREE.Vector3) {
    if (!this.on) return;
    const { want, polar } = this;
    polar.setFromVector3(spot.clone().sub(focus));
    const yaw = THREE.MathUtils.clamp(polar.theta + want.yaw * RAD, ORBIT.yaw[0] * RAD, ORBIT.yaw[1] * RAD);
    const phi = THREE.MathUtils.clamp(polar.phi - want.pitch * RAD, (90 - ORBIT.pitch[1]) * RAD, (90 - ORBIT.pitch[0]) * RAD);
    want.yaw = (yaw - polar.theta) / RAD; // 끝에 닿은 뒤 되돌릴 때 헛돌지 않는다
    want.pitch = (polar.phi - phi) / RAD;
    polar.set(polar.radius * want.zoom, phi, yaw);
    spot.setFromSpherical(polar).add(focus);
    spot.clamp(ORBIT.room.min, ORBIT.room.max);
  }
}

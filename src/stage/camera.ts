import * as THREE from 'three';
import { CAMERA, CUTS, FIT, HEAD, MONITOR, ORBIT, SHOTS, VEIL, type Cut, type Shot } from '../config/camera.ts';
import { Machine } from '../core/machine.ts';
import type { MachineManager } from '../core/manager.ts';
import { springs } from '../core/spring.ts';
import { fit, follow } from './framing.ts';
import { Orbit } from './orbit.ts';

export type Rect = { left: number; top: number; width: number; height: number };
type State = 'steady' | 'moving' | 'covered' | 'revealing';

// 구도를 옮기는 사람. 화면을 덮었다 걷는 전환도 여기서 한다.
export class CameraRig {
  readonly camera = new THREE.PerspectiveCamera(SHOTS.seat.fov, 1, 0.1, 30);
  readonly machine: Machine<State, 'MOVE' | 'COVER' | 'OPEN'>;
  shot: Shot = 'seat';
  still = false; // 움직임을 줄인 화면
  near = 0; // 몸짓에 따라 다가가는 정도
  head: () => THREE.Vector3 | null = () => null; // 하린의 얼굴이 있는 곳. 얼굴을 보는 구도가 화면이 좁을 때 따라간다
  inset = { right: 0, bottom: 0 }; // 화면을 덮은 창만큼 장면을 옮겨, 하린이 남은 자리의 가운데에 오게 한다
  private anchor = new THREE.Vector3(...HEAD); // 얼굴을 보는 구도가 기준으로 삼는 곳. 얼굴을 여유를 두고 따라간다
  private jump = true;
  private turn = 0; // 늦게 도착한 전환이 새 구도를 덮어쓰지 않게 한다
  private aimed = new THREE.Vector3();
  private shift = springs('x', 'y', 'zoom');
  get focus() {
    return this.camera.position.distanceTo(this.aimed);
  }
  readonly orbit: Orbit;
  private pointer = { x: 0, y: 0 };
  private veil = Object.assign(document.createElement('div'), { ariaHidden: 'true' });
  private onMonitor: (rect: Rect | null) => void = () => {};
  private shown = '';
  private seat: THREE.Object3D;

  constructor(canvas: HTMLCanvasElement, machines: MachineManager, seat: THREE.Object3D) {
    this.seat = seat;
    this.orbit = new Orbit(canvas);
    Object.assign(this.veil.style, { position: 'fixed', inset: '0', opacity: '0', pointerEvents: 'none' });
    canvas.after(this.veil);
    this.machine = machines.add(new Machine<State, 'MOVE' | 'COVER' | 'OPEN'>('camera', '카메라', 'steady', {
      steady: { label: '멈춤', on: { MOVE: 'moving', COVER: 'covered' } },
      moving: { label: '옮기는 중', on: { MOVE: 'moving', COVER: 'covered' }, after: { time: CAMERA.travel, to: 'steady' } },
      covered: { label: '덮는 중', on: { MOVE: 'moving', COVER: 'covered', OPEN: 'revealing' } },
      revealing: { label: '걷는 중', on: { MOVE: 'moving', COVER: 'covered' }, after: { time: VEIL.reveal, to: 'steady' } },
    }));
    // 덮개는 상태만 보고 움직인다
    this.machine.onChange(({ to }) => {
      const dark = to === 'covered';
      this.veil.style.transition = `opacity ${dark ? VEIL.cover : VEIL.reveal}s ${dark ? 'ease-in' : 'ease-out'}`;
      this.veil.style.opacity = dark ? '1' : '0';
    });
    addEventListener('pointermove', (ev) => {
      if (ev.pointerType !== 'mouse' || this.orbit.dragging) return; // 손가락으로 끄는 것은 orbit이 맡는다
      this.pointer = { x: ev.clientX / innerWidth - 0.5, y: ev.clientY / innerHeight - 0.5 };
    });
    addEventListener('resize', () => this.resize());
    this.resize();
    this.update(0);
  }

  // 화면이 덮여 구도가 바뀐 때(덮지 않으면 바로) 끝난다. 화면을 안 보고 있어도 이야기가 멈추지 않게 시계로 잰다
  async setShot(name: Shot, cut: Cut = 'move') {
    const id = ++this.turn;
    if (name === this.shot && !this.machine.is('covered')) return;
    this.orbit.reset();
    const { veil } = CUTS[cut];
    if (veil && !this.still) {
      this.veil.style.background = veil;
      this.machine.send('COVER');
      await new Promise((done) => setTimeout(done, VEIL.cover * 1000));
      if (id !== this.turn) return;
      this.shot = name;
      this.jump = true;
      this.machine.send('OPEN');
      return;
    }
    this.shot = name;
    this.jump = cut !== 'move' || this.still;
    this.machine.send('MOVE');
  }

  // 모니터를 정면으로 볼 때, 화면에서 모니터가 차지하는 자리를 알려 준다
  watchMonitor(listener: (rect: Rect | null) => void) {
    this.onMonitor = listener;
    this.shown = '';
  }

  private resize() {
    this.camera.aspect = innerWidth / innerHeight;
    this.camera.updateProjectionMatrix();
  }

  update(dt: number) {
    const { camera, shift } = this;
    this.machine.update(dt);
    const front = this.shot === 'monitor';
    const { from: spot, to: focus, fov } = front ? { from: new THREE.Vector3(...SHOTS.monitor.from), to: new THREE.Vector3(...SHOTS.monitor.to), fov: SHOTS.monitor.fov } : fit(SHOTS[this.shot], camera.aspect, this.face());
    this.orbit.on = ORBIT.shots.includes(this.shot);
    shift.zoom.to(front || this.still ? 0 : this.near, CAMERA.zoom.speed, dt);
    const zoom = shift.zoom.value;
    if (front) {
      // 모니터가 화면을 같은 비율로 채우는 거리
      const half = Math.tan(THREE.MathUtils.degToRad(fov / 2));
      const away = Math.max(MONITOR.height, MONITOR.width / camera.aspect) / MONITOR.fill / 2 / half;
      spot.x = focus.x - away;
    } else {
      focus.y += zoom * CAMERA.zoom.up;
      this.orbit.apply(spot, focus);
      if (!this.still) {
        const sway = Math.min(1, fov / SHOTS.seat.fov); // 가까이 볼수록 시점이 덜 흔들린다
        spot.x += this.pointer.x * CAMERA.sway.x * sway;
        spot.y -= this.pointer.y * CAMERA.sway.y * sway;
      }
      spot.lerp(focus, zoom * CAMERA.zoom.near);
    }
    const k = this.jump ? 1 : 1 - Math.exp(-dt * this.follow());
    this.jump = false;
    camera.position.lerp(spot, k);
    this.aimed.lerp(focus, k);
    camera.fov += (fov - camera.fov) * k;
    camera.lookAt(this.aimed);
    shift.x.to(front ? 0 : this.inset.right / 2, CAMERA.inset, dt);
    shift.y.to(front ? 0 : this.inset.bottom / 2, CAMERA.inset, dt);
    camera.setViewOffset(innerWidth, innerHeight, shift.x.value, shift.y.value, innerWidth, innerHeight);
    this.reportMonitor(front && this.machine.is('steady'));
  }

  private face() {
    const head = this.head();
    if (!head) return this.anchor;
    return this.jump ? this.anchor.copy(head) : follow(this.anchor, head, FIT.slack);
  }

  // 옮기기 시작할 때 갑자기 튀어 나가지 않게 빠르기를 서서히 올린다
  private follow() {
    return this.machine.is('moving') ? CAMERA.follow * Math.min(1, this.machine.time / 0.45) : CAMERA.follow;
  }

  private reportMonitor(visible: boolean) {
    let rect: Rect | null = null;
    if (visible) {
      this.camera.updateMatrixWorld();
      const corner = (x: number, y: number) => this.seat.localToWorld(new THREE.Vector3(MONITOR.x + (x * MONITOR.width) / 2, MONITOR.y + (y * MONITOR.height) / 2, MONITOR.z)).project(this.camera);
      const [a, b] = [corner(1, 1), corner(-1, -1)];
      const [x, y] = [[a.x, b.x], [-a.y, -b.y]].map((pair, i) => pair.map((v) => ((v + 1) / 2) * (i ? innerHeight : innerWidth)));
      rect = { left: Math.round(x[0]), top: Math.round(y[0]), width: Math.round(x[1] - x[0]), height: Math.round(y[1] - y[0]) };
    }
    const key = JSON.stringify(rect);
    if (key === this.shown) return;
    this.shown = key;
    this.onMonitor(rect);
  }
}

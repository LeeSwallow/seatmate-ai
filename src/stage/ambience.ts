// 물건의 겉면에 비치는 방. 밝은 창과 스탠드만 있는 작은 방을 그려 두고 재질이 그것을 비추게 한다.
// 시간이 흘러 빛이 달라졌을 때만 다시 그린다.
import * as THREE from 'three';
import { AMBIENCE } from '../config/film.ts';
import type { Light } from '../light.ts';

export class Ambience {
  private scene = new THREE.Scene();
  private walls = new THREE.MeshBasicMaterial({ side: THREE.BackSide });
  private panes = [0, 1].map(() => new THREE.MeshBasicMaterial({ side: THREE.DoubleSide }));
  private lamp = new THREE.MeshBasicMaterial();
  private maker: THREE.PMREMGenerator;
  private image: THREE.WebGLRenderTarget | null = null;
  private key = '';
  private rest = 0;

  constructor(renderer: THREE.WebGLRenderer) {
    this.maker = new THREE.PMREMGenerator(renderer);
    this.scene.add(new THREE.Mesh(new THREE.BoxGeometry(11, 5, 6), this.walls));
    // 창은 위아래 두 칸. 아래는 지평선, 위는 하늘빛이다
    this.panes.forEach((material, i) => {
      for (let x = -3.7; x < 3.8; x += 1) {
        const pane = new THREE.Mesh(new THREE.PlaneGeometry(0.9, 0.7), material);
        pane.position.set(x, 0.15 + i * 0.8, -2.4);
        this.scene.add(pane);
      }
    });
    const lamp = new THREE.Mesh(new THREE.SphereGeometry(0.16, 16, 12), this.lamp);
    lamp.position.set(0.8, 0.3, -0.75);
    this.scene.add(lamp);
  }

  update(target: THREE.Scene, light: Light, on: boolean, dt: number) {
    this.rest -= dt;
    target.environmentIntensity = on ? AMBIENCE.strength : 0;
    if (!on || this.rest > 0) return;
    const key = [light.top.getHexString(), light.bottom.getHexString(), light.room.getHexString(), light.sunPower.toFixed(1), light.lamp.toFixed(1)].join();
    if (key === this.key) return;
    this.key = key;
    this.rest = AMBIENCE.rest;
    const day = Math.min(1, light.sunPower / 6);
    this.walls.color.copy(light.room).multiplyScalar(AMBIENCE.walls * (0.35 + day * 0.65));
    this.panes[0].color.copy(light.bottom).multiplyScalar(AMBIENCE.window * (0.25 + day));
    this.panes[1].color.copy(light.top).lerp(light.bottom, 0.4).multiplyScalar(AMBIENCE.window * (0.25 + day));
    this.lamp.color.set('#ffb469').multiplyScalar(light.lamp * AMBIENCE.lamp);
    const old = this.image;
    this.image = this.maker.fromScene(this.scene, 0.03, 0.1, 20, { size: 128 });
    target.environment = this.image.texture;
    old?.dispose();
  }
}

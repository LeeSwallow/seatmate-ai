import * as THREE from 'three';

const COUNT = 22;
const LIFE = 3;

// 단계가 오를 때 떠오르는 하트
export class Hearts {
  private items;

  constructor(scene: THREE.Scene) {
    const canvas = Object.assign(document.createElement('canvas'), { width: 64, height: 64 });
    const g = canvas.getContext('2d')!;
    g.fillStyle = '#ff6f7d';
    g.beginPath();
    g.moveTo(32, 56);
    g.bezierCurveTo(-8, 28, 12, 2, 32, 20);
    g.bezierCurveTo(52, 2, 72, 28, 32, 56);
    g.fill();
    const map = new THREE.CanvasTexture(canvas);
    map.colorSpace = THREE.SRGBColorSpace;
    this.items = Array.from({ length: COUNT }, () => {
      const sprite = new THREE.Sprite(new THREE.SpriteMaterial({ map, transparent: true, depthWrite: false }));
      sprite.visible = false;
      scene.add(sprite);
      return { sprite, life: 0, x: 0 };
    });
  }

  launch() {
    for (const [i, item] of this.items.entries()) {
      item.x = (Math.random() - 0.5) * 1.1;
      item.life = -i * 0.09;
      item.sprite.scale.setScalar(0.035 + Math.random() * 0.045);
      item.sprite.material.opacity = 0;
      item.sprite.visible = true;
    }
  }

  update(dt: number) {
    for (const item of this.items) {
      if (!item.sprite.visible) continue;
      item.life += dt;
      if (item.life < 0) continue;
      const t = item.life / LIFE;
      item.sprite.position.set(item.x + Math.sin(item.life * 2 + item.x * 9) * 0.04, 0.8 + t * 0.9, 0.25);
      item.sprite.material.opacity = Math.max(0, Math.sin(Math.PI * Math.min(1, t)));
      if (t >= 1) item.sprite.visible = false;
    }
  }
}

import * as THREE from 'three';
import type { VRM } from '@pixiv/three-vrm';
import { createAtlas, type Atlas, type Piece } from './atlas.ts';
import { LOOKS_WORN, type Look, type Outfit, type Spot } from './looks.ts';

type Dressed = THREE.Material & { map: THREE.Texture | null; shadeMultiplyTexture?: THREE.Texture | null };
type Cloth = { part: keyof Look; materials: Dressed[]; pieces: Piece[]; original: THREE.Texture };
const PARTS: [keyof Look, RegExp][] = [['top', /Tops/], ['bottom', /Bottoms/], ['body', /Body.*SKIN/]];
const SIZE: Record<keyof Look, number> = { top: 1536, bottom: 1024, body: 2048 };

// 옷장. 모델 파일은 그대로 두고, 옷감 그림만 새로 그려 갈아입힌다. 한 번 그린 옷은 남겨 두고 다시 쓴다.
export class Wardrobe {
  private cloths: Cloth[] = [];
  private atlases = new Map<Cloth, Atlas>();
  private drawn = new Map<string, THREE.Texture>();
  private worn: Outfit = 'cardigan';

  constructor(vrm: VRM) {
    const front = vrm.meta.metaVersion === '0' ? -1 : 1; // VRM 0.x 모델은 뒤쪽(-z)을 보고 서 있다
    vrm.scene.traverse((o) => {
      if (!(o instanceof THREE.Mesh)) return;
      for (const material of [o.material].flat() as Dressed[]) {
        const part = PARTS.find(([, name]) => name.test(material.name))?.[0];
        if (!part || !material.map) continue;
        let cloth = this.cloths.find((c) => c.part === part);
        if (!cloth) this.cloths.push((cloth = { part, materials: [], pieces: [], original: material.map }));
        if (!cloth.materials.includes(material)) cloth.materials.push(material);
        const { position, normal, uv } = o.geometry.attributes;
        const index = o.geometry.index!.array;
        if (!cloth.pieces.some((p) => p.index === index)) cloth.pieces.push({ position: read(position, 3), normal: read(normal, 3, front), uv: read(uv, 2), index });
      }
    });
  }

  wear(outfit: Outfit) {
    if (outfit === this.worn) return;
    this.worn = outfit;
    const look = LOOKS_WORN[outfit];
    for (const cloth of this.cloths) {
      const texture = look ? this.draw(cloth, look, outfit) : cloth.original;
      for (const material of cloth.materials) {
        material.map = texture;
        if (material.shadeMultiplyTexture) material.shadeMultiplyTexture = texture;
      }
    }
  }

  private draw(cloth: Cloth, look: Look, outfit: Outfit): THREE.Texture {
    const key = `${outfit}-${cloth.part}`;
    const made = this.drawn.get(key);
    if (made) return made;
    const size = SIZE[cloth.part];
    const canvas = Object.assign(document.createElement('canvas'), { width: size, height: size });
    const g = canvas.getContext('2d', { willReadFrequently: true })!;
    g.drawImage(cloth.original.image as CanvasImageSource, 0, 0, size, size);
    const picture = g.getImageData(0, 0, size, size);
    const { data } = picture;
    let atlas = this.atlases.get(cloth);
    if (!atlas) this.atlases.set(cloth, (atlas = createAtlas(cloth.pieces, size)));
    const folds = cloth.part === 'top' ? foldsOf(data, size) : null;
    const spot: Spot = { x: 0, y: 0, z: 0, side: 0, front: true, u: 0, v: 0, light: 1 };
    for (let i = 0; i < size * size; i++) {
      const x = atlas.at[i * 4];
      if (Number.isNaN(x)) continue;
      spot.x = x;
      spot.y = atlas.at[i * 4 + 1];
      spot.z = atlas.at[i * 4 + 2];
      spot.side = Math.abs(x);
      spot.front = atlas.at[i * 4 + 3] > 0;
      spot.u = (i % size) / size;
      spot.v = i / size / size;
      spot.light = folds ? folds[i] : 1;
      const paint = look[cloth.part](spot);
      if (!paint) continue;
      for (let k = 0; k < 4; k++) data[i * 4 + k] = paint[k] * 255;
    }
    g.putImageData(picture, 0, 0);
    // clone()은 원래 그림과 저장 공간을 함께 쓰므로 새로 만든다
    const { flipY, colorSpace, wrapS, wrapT, channel } = cloth.original;
    const texture = Object.assign(new THREE.CanvasTexture(canvas), { flipY, colorSpace, wrapS, wrapT, channel, anisotropy: 8 });
    this.drawn.set(key, texture);
    return texture;
  }
}

const read = (a: THREE.BufferAttribute | THREE.InterleavedBufferAttribute, size: number, flip = 1) => {
  const out = new Float32Array(a.count * size);
  for (let i = 0; i < a.count; i++) for (let k = 0; k < size; k++) out[i * size + k] = a.getComponent(i, k) * (k === 2 ? flip : 1);
  return out;
};

// 원래 옷 그림에서 주름의 명암만 남긴다. 리본과 단추는 빼고, 천이 없던 곳은 평평하다고 본다
function foldsOf(data: Uint8ClampedArray, size: number): Float32Array {
  const out = new Float32Array(size * size).fill(1);
  for (let i = 0; i < out.length; i++) {
    const [r, g, b] = [data[i * 4], data[i * 4 + 1], data[i * 4 + 2]];
    if (data[i * 4 + 3] < 250 || r < 190 || r - b > 45 || b > r) continue;
    out[i] = Math.min(1.02, 0.35 + 0.65 * ((r + g + b) / 3 / 242));
  }
  return out;
}

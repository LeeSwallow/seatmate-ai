import * as THREE from 'three';
import type { VRM } from '@pixiv/three-vrm';
import { createAtlas, type Atlas, type Piece } from './atlas.ts';
import { HAIRS, dye, type Hair } from './hair.ts';
import { OUTFITS, type Outfit } from './outfits/index.ts';
import type { Look, Spot } from './paint.ts';

// 꾸밀 수 있는 자리. 재질 이름으로 모델의 어느 부분인지 가린다. 자리를 늘리려면 여기에 한 줄 넣고 wear에서 그릴 방법을 정한다
const SLOTS = { top: /Tops/, bottom: /Bottoms/, body: /Body.*SKIN/, hair: /_HAIR/ };
type Slot = keyof typeof SLOTS;
// 옷감 그림의 크기. 적지 않은 자리는 원래 그림의 크기를 쓴다
const SIZE: Partial<Record<Slot, number>> = { top: 1536, bottom: 1024, body: 2048 };
// 무엇을 입고 어떻게 꾸몄는가
export type Style = { outfit: Outfit; hair: Hair };

type Dressed = THREE.Material & { map: THREE.Texture | null; shadeMultiplyTexture?: THREE.Texture | null };
// 그림 한 장과 그 그림을 쓰는 재질들. pieces는 그림의 점이 몸의 어디인지 알아야 하는 자리(옷)만 읽는다
type Cloth = { slot: Slot; materials: Dressed[]; pieces: Piece[]; original: THREE.Texture };
type Draw = (data: Uint8ClampedArray, width: number) => void;

// 옷장. 모델 파일은 그대로 두고, 그림만 새로 그려 갈아입힌다. 한 번 그린 그림은 남겨 두고 다시 쓴다.
export class Wardrobe {
  private cloths: Cloth[] = [];
  private atlases = new Map<Cloth, Atlas>();
  private drawn = new Map<string, THREE.Texture>();

  constructor(vrm: VRM) {
    const front = vrm.meta.metaVersion === '0' ? -1 : 1; // VRM 0.x 모델은 뒤쪽(-z)을 보고 서 있다
    vrm.scene.traverse((o) => {
      if (!(o instanceof THREE.Mesh)) return;
      for (const material of [o.material].flat() as Dressed[]) {
        const slot = (Object.keys(SLOTS) as Slot[]).find((name) => SLOTS[name].test(material.name));
        if (!slot || !material.map) continue;
        let cloth = this.cloths.find((c) => c.original === material.map);
        if (!cloth) this.cloths.push((cloth = { slot, materials: [], pieces: [], original: material.map }));
        if (!cloth.materials.includes(material)) cloth.materials.push(material);
        if (slot === 'hair') continue;
        const { position, normal, uv } = o.geometry.attributes;
        const index = o.geometry.index!.array;
        if (!cloth.pieces.some((p) => p.index === index)) cloth.pieces.push({ position: read(position, 3), normal: read(normal, 3, front), uv: read(uv, 2), index });
      }
    });
  }

  wear({ outfit, hair }: Style) {
    const { look } = OUTFITS[outfit];
    const { color } = HAIRS[hair];
    this.cloths.forEach((cloth, i) => {
      const { slot } = cloth;
      const texture =
        slot === 'hair'
          ? color ? this.draw(cloth, `${i}-${hair}`, (data) => dye(data, color)) : cloth.original
          : look ? this.draw(cloth, `${i}-${outfit}`, (data, size) => this.paint(cloth, look[slot], data, size)) : cloth.original;
      for (const material of cloth.materials) {
        if (material.map === texture) continue;
        material.map = texture;
        if (material.shadeMultiplyTexture) material.shadeMultiplyTexture = texture;
      }
    });
  }

  // 원래 그림 위에 새로 그린다
  private draw(cloth: Cloth, key: string, draw: Draw): THREE.Texture {
    const made = this.drawn.get(key);
    if (made) return made;
    const image = cloth.original.image as CanvasImageSource & { width: number; height: number };
    const width = SIZE[cloth.slot] ?? image.width;
    const height = SIZE[cloth.slot] ?? image.height;
    const canvas = Object.assign(document.createElement('canvas'), { width, height });
    const g = canvas.getContext('2d', { willReadFrequently: true })!;
    g.drawImage(image, 0, 0, width, height);
    const picture = g.getImageData(0, 0, width, height);
    draw(picture.data, width);
    g.putImageData(picture, 0, 0);
    // clone()은 원래 그림과 저장 공간을 함께 쓰므로 새로 만든다
    const { flipY, colorSpace, wrapS, wrapT, channel } = cloth.original;
    const texture = Object.assign(new THREE.CanvasTexture(canvas), { flipY, colorSpace, wrapS, wrapT, channel, anisotropy: 8 });
    this.drawn.set(key, texture);
    return texture;
  }

  // 옷감: 그림의 점마다 몸의 어디인지 보고 색을 정한다
  private paint(cloth: Cloth, painter: Look[keyof Look], data: Uint8ClampedArray, size: number) {
    let atlas = this.atlases.get(cloth);
    if (!atlas) this.atlases.set(cloth, (atlas = createAtlas(cloth.pieces, size)));
    const folds = cloth.slot === 'top' ? foldsOf(data, size) : null;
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
      const color = painter(spot);
      if (!color) continue;
      for (let k = 0; k < 4; k++) data[i * 4 + k] = color[k] * 255;
    }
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

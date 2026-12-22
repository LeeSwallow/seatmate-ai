// 받아 온 가구를 방의 다른 물건과 같은 재질, 같은 외곽선으로 바꿔 놓는다.
import * as THREE from 'three';
import { GLTFLoader } from 'three/addons/loaders/GLTFLoader.js';
import { mergeVertices } from 'three/addons/utils/BufferGeometryUtils.js';
import type { Extra, ModelName, Piece } from '../config/furniture.ts';
import { download } from '../loading/screen.ts';
import type { Report } from '../loading/loader.ts';
import { books, group, outline, paint, plain, plant } from '../props.ts';
import { contact } from './interior.ts';

const URL = '/furniture.glb';
const EXTRAS: Record<Extra, () => THREE.Object3D> = { plant, books };
export type Models = Map<ModelName, THREE.Object3D>;

export async function loadFurniture(report: Report): Promise<Models> {
  const { scene } = await new GLTFLoader().parseAsync(await download(URL, report), '/');
  return new Map(scene.children.map((o) => [o.name as ModelName, o]));
}

// 외곽선은 모서리가 벌어지지 않게, 각진 면의 꼭짓점을 합쳐 부드러운 법선으로 부풀린다
function hull(solid: THREE.BufferGeometry) {
  const bare = new THREE.BufferGeometry().setAttribute('position', solid.attributes.position).setIndex(solid.index);
  const merged = mergeVertices(bare, 1e-4);
  merged.computeVertexNormals();
  return merged;
}

function dress(model: THREE.Object3D, body: string, top: string, scale: number) {
  const copy = model.clone();
  const solids: THREE.Mesh[] = [];
  copy.traverse((o) => {
    if (o instanceof THREE.Mesh) solids.push(o);
  });
  for (const o of solids) {
    const { name, map } = o.material as THREE.MeshStandardMaterial;
    if (name.startsWith('picture')) {
      o.material = paint('#ffffff', { map: map ?? undefined, rough: 0.5 });
      plain(o);
      continue;
    }
    o.material = paint(name.startsWith('top') ? top : body, { rough: 0.65 });
    o.userData.hull = hull(o.geometry);
  }
  return outline(copy, 0.0014 / scale);
}

// 놓을 물건을 모두 만든다. 그림자와 자리 잡기는 방이 한다
export function arrange(models: Models, pieces: Piece[]) {
  return pieces.flatMap((piece) => {
    const { at: [x, y, z], turn = 0, scale = 1 } = piece;
    const size: [number, number, number] = typeof scale === 'number' ? [scale, scale, scale] : scale;
    let body: THREE.Object3D;
    if ('extra' in piece) body = EXTRAS[piece.extra]();
    else {
      const model = models.get(piece.model);
      if (!model) return [];
      body = dress(model, piece.body, piece.top ?? piece.body, size[0]);
    }
    const holder = group(body);
    holder.scale.set(...size);
    holder.rotation.y = turn;
    const shade = 'model' in piece && piece.shade ? contact(...piece.shade, 0.9) : null;
    return [{ body: holder, shade, x, y, z }];
  });
}

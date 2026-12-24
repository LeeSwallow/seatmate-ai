import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import test from 'node:test';
import { HAIRS, dye } from '../src/wardrobe/hair.ts';
import { OUTFITS } from '../src/wardrobe/outfits/index.ts';
import type { Spot } from '../src/wardrobe/paint.ts';

// 모델 파일에서 재질 이름이 맞는 조각의 꼭짓점을 읽는다
function vertices(material: RegExp): number[][] {
  const file = readFileSync(new URL('../public/character.vrm', import.meta.url));
  const size = file.readUInt32LE(12);
  const json = JSON.parse(file.subarray(20, 20 + size).toString());
  const start = 20 + size + 8;
  const out: number[][] = [];
  for (const mesh of json.meshes)
    for (const part of mesh.primitives) {
      if (!material.test(json.materials[part.material].name)) continue;
      const read = (id: number) => {
        const accessor = json.accessors[id];
        const view = json.bufferViews[accessor.bufferView];
        return { accessor, view, at: start + (view.byteOffset ?? 0) + (accessor.byteOffset ?? 0) };
      };
      const index = read(part.indices);
      const position = read(part.attributes.POSITION);
      const uv = read(part.attributes.TEXCOORD_0);
      const stride = position.view.byteStride ?? 12;
      const step = uv.view.byteStride ?? 8;
      const used = new Set<number>();
      for (let i = 0; i < index.accessor.count; i++) used.add(file.readUInt32LE(index.at + i * 4));
      for (const i of used) out.push([...[0, 4, 8].map((k) => file.readFloatLE(position.at + i * stride + k)), file.readFloatLE(uv.at + i * step), file.readFloatLE(uv.at + i * step + 4)]);
    }
  return out;
}

test('옷은 머리카락 밑의 두피를 칠하지 않는다', () => {
  const scalp = vertices(/Body.*SKIN/).filter(([, y]) => y > 1.4);
  assert.ok(scalp.length > 50, '몸 메시에 두피 조각이 있다');
  for (const [name, { look }] of Object.entries(OUTFITS)) {
    if (!look) continue;
    for (const [x, y, z] of scalp)
      for (const front of [true, false]) {
        const spot: Spot = { x, y, z, side: Math.abs(x), front, u: 0.5, v: 0.9, light: 1 };
        assert.equal(look.body(spot), null, `${name}: 높이 ${y.toFixed(2)}, 옆 ${x.toFixed(2)}`);
      }
  }
});

test('소매는 팔 안쪽까지 천이 있다', () => {
  const arm = vertices(/Tops/).filter(([x]) => Math.abs(x) > 0.16 && Math.abs(x) < 0.5);
  assert.ok(arm.length > 100);
  for (const [name, { look }] of Object.entries(OUTFITS)) {
    if (!look) continue;
    for (const [x, y, z, u, v] of arm) {
      const paint = look.top({ x, y, z, side: Math.abs(x), front: true, u, v, light: 1 });
      assert.equal(paint?.[3], 1, `${name}: 옆 ${x.toFixed(2)}, 높이 ${y.toFixed(2)}`);
    }
  }
});

test('옷은 가슴과 어깨의 맨살을 가린다', () => {
  for (const { look } of Object.values(OUTFITS)) {
    if (!look) continue;
    const spot: Spot = { x: 0.1, y: 1.2, z: 0.05, side: 0.1, front: true, u: 0.5, v: 0.5, light: 1 };
    assert.ok(look.body(spot));
  }
});

test('머리를 물들여도 명암의 차례와 투명도는 그대로다', () => {
  for (const { color } of Object.values(HAIRS)) {
    if (!color) continue;
    const data = new Uint8ClampedArray([40, 27, 27, 255, 93, 63, 63, 128, 140, 95, 95, 0]);
    dye(data, color);
    assert.deepEqual([data[3], data[7], data[11]], [255, 128, 0]);
    assert.ok(data[0] < data[4] && data[4] < data[8]);
    assert.ok(Math.abs(data[4] - color[0] * 255) <= 1, '원래 색이던 곳이 새 색이 된다');
  }
});

test('밝게 물들여도 뿌리는 어둡게 남지 않고, 회색빛 머리끝에 딴 색이 돌지 않는다', () => {
  const light = ([r, g, b]: number[]) => 0.299 * r + 0.587 * g + 0.114 * b;
  const blonde = HAIRS.blonde.color.map((c) => c * 255);
  // 모델의 머리카락 그림에서 가장 어두운 뿌리와, 따로 그려진 회색빛 머리끝
  const data = new Uint8ClampedArray([42, 20, 21, 255, 121, 131, 130, 255]);
  dye(data, HAIRS.blonde.color);
  const [root, tip] = [[...data.slice(0, 3)], [...data.slice(4, 7)]];
  assert.ok(light(root) > light(blonde) * 0.5, `뿌리 ${root}`);
  // 밝은 곳이 하얗게 날아가면 색이 바랜다. 빨강, 초록, 파랑의 비율이 새 색 그대로여야 한다
  for (const k of [1, 2]) assert.ok(Math.abs(tip[k] / tip[0] - blonde[k] / blonde[0]) < 0.02, `머리끝 ${tip}`);
});

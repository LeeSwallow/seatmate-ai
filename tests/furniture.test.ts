import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import test from 'node:test';
import { FURNITURE } from '../src/config/furniture.ts';

const file = readFileSync(new URL('../public/furniture.glb', import.meta.url));
const glb = JSON.parse(file.subarray(20, 20 + file.readUInt32LE(12)).toString()) as { nodes: { name: string }[] };

test('배치표에 적은 가구는 모두 파일에 있고, 파일에 안 쓰는 가구는 없다', () => {
  const placed = new Set(Object.values(FURNITURE).flat().flatMap((p) => ('model' in p ? [p.model as string] : [])));
  assert.deepEqual([...placed].sort(), glb.nodes.map((n) => n.name).sort());
});

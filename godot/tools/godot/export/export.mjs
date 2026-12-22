// 웹 앱(Study-Companion)의 설정 표와 대본을 Godot이 읽는 JSON으로 옮긴다. 웹 쪽 파일은 읽기만 한다.
//   node tools/godot/export/export.mjs [웹 앱 폴더] [godot 폴더]
import { readFileSync, writeFileSync, copyFileSync, mkdirSync } from 'node:fs';
import { pathToFileURL } from 'node:url';
import { deflateSync, inflateSync, crc32 } from 'node:zlib';
import { join } from 'node:path';

const web = process.argv[2] ?? 'D:/Workspace/Projects/Study-Companion';
const godot = process.argv[3] ?? join(import.meta.dirname, '../../..');
const from = (path) => import(pathToFileURL(join(web, path)).href);
const out = join(godot, 'app/data');
mkdirSync(join(godot, 'assets/character/outfits'), { recursive: true });

// 함수나 undefined가 섞이면 조용히 사라지므로 찾아서 알린다
const lost = [];
const save = (name, value) => {
  const seen = (v, path) => {
    if (typeof v === 'function') lost.push(`${name}${path}`);
    else if (v && typeof v === 'object') for (const [k, x] of Object.entries(v)) seen(x, `${path}.${k}`);
  };
  seen(value, '');
  writeFileSync(join(out, `${name}.json`), JSON.stringify(value, null, 1));
  console.log(name, JSON.stringify(value).length);
};

const { SHOTS, PORTRAIT, ORBIT, CUTS, VEIL, CAMERA, MONITOR } = await from('src/config/camera.ts');
const { DESK, KEYBOARD, MOUSE, HER_MONITOR, SURFACES } = await from('src/config/desk.ts');
const film = await from('src/config/film.ts');
const motion = await from('src/config/motion.ts');
const poses = await from('src/config/poses.ts');
const { EMOTIONS } = await from('src/emotions.ts');
const { lightAt } = await from('src/light.ts');
const before = JSON.parse(JSON.stringify({ SHOTS, MONITOR, HER_MONITOR, LOOKS: poses.LOOKS }));
const { furnish } = await from('src/config/places.ts');
const plain = (v) => JSON.parse(JSON.stringify(v));

save('camera', { shots: before.SHOTS, portrait: PORTRAIT, orbit: ORBIT, cuts: CUTS, veil: VEIL, camera: CAMERA, blur: film.BLUR });
save('desk', { desk: DESK, keyboard: KEYBOARD, mouse: MOUSE, her_monitor: before.HER_MONITOR, monitor: before.MONITOR, surfaces: SURFACES });
save('film', { film: film.FILM, pace: film.PACE, ambience: film.AMBIENCE, gloss: film.GLOSS, bulbs: film.BULBS });
save('motion', plain(motion));
save('poses', { hands: poses.HANDS, rest: poses.REST, typing: poses.TYPING, browsing: poses.BROWSING, gestures: poses.GESTURES, grips: poses.GRIPS, talk_clip: poses.TALK_CLIP, hand_rest: poses.HAND_REST, beats: poses.BEATS, lifted: poses.LIFTED, looks: before.LOOKS });
save('emotions', EMOTIONS);
const hours = [0, 5, 6.5, 9, 13, 16.5, 18.3, 19.7, 21.5];
save('light', hours.map((hour) => Object.fromEntries([['hour', hour], ...Object.entries(lightAt(hour)).map(([k, v]) => [k, v?.isColor ? `#${v.getHexString()}` : v])])));
// 대학교에서 바뀌는 값
furnish('campus');
save('campus', { shots: { monitor: SHOTS.monitor }, monitor: plain(MONITOR), her_monitor: plain(HER_MONITOR), looks: { work: poses.LOOKS.work } });

// 대본
const story = await from('src/story.ts');
const campus = await from('src/campus.ts');
save('story_office', { scenes: story.SCENES, chat: story.CHAT_FALLBACK });
save('story_campus', { scenes: campus.CAMPUS_SCENES, chat: campus.CAMPUS_CHAT });
const machines = await from('src/app/machines.ts');
save('machines', Object.fromEntries(Object.entries(machines).filter(([, f]) => typeof f === 'function').map(([k, f]) => { const m = f('idle'); return [m.name, { label: m.label, initial: m.state, table: m.table }]; })));
copyFileSync(join(web, 'public/motions.json'), join(out, 'motions.json'));
copyFileSync(join(web, 'public/character.vrm'), join(godot, 'assets/character/character.vrm'));
copyFileSync(join(web, 'public/furniture.glb'), join(godot, 'assets/furniture.glb'));

// ---------- 옷: 화가 함수를 여기서 돌려 그림 파일로 굽는다 ----------
const { createAtlas } = await from('src/wardrobe/atlas.ts');
const { OUTFITS } = await from('src/wardrobe/outfits/index.ts');
const { HAIRS, dye } = await from('src/wardrobe/hair.ts');
const file = readFileSync(join(web, 'public/character.vrm'));
const jsonLength = file.readUInt32LE(12);
const gltf = JSON.parse(file.subarray(20, 20 + jsonLength).toString('utf8'));
const bin = file.subarray(20 + jsonLength + 8);
const view = (i) => { const v = gltf.bufferViews[i]; return bin.subarray(v.byteOffset ?? 0, (v.byteOffset ?? 0) + v.byteLength); };
const TYPES = { 5126: [Float32Array, 4], 5125: [Uint32Array, 4], 5123: [Uint16Array, 2] };
const accessor = (i) => {
  const a = gltf.accessors[i];
  const [Type, bytes] = TYPES[a.componentType];
  const size = { SCALAR: 1, VEC2: 2, VEC3: 3, VEC4: 4 }[a.type];
  const v = gltf.bufferViews[a.bufferView];
  const stride = v.byteStride ?? size * bytes;
  const data = view(a.bufferView);
  const r = new Type(a.count * size);
  const get = { 5126: 'readFloatLE', 5125: 'readUInt32LE', 5123: 'readUInt16LE' }[a.componentType];
  for (let n = 0; n < a.count; n++) for (let k = 0; k < size; k++) r[n * size + k] = data[get]((a.byteOffset ?? 0) + n * stride + k * bytes);
  return r;
};

function readPng(png) {
  let [at, width, height, type, depth] = [8, 0, 0, 0, 0];
  const parts = [];
  while (at < png.length) {
    const size = png.readUInt32BE(at);
    const kind = png.toString('latin1', at + 4, at + 8);
    const body = png.subarray(at + 8, at + 8 + size);
    if (kind === 'IHDR') [width, height, depth, type] = [body.readUInt32BE(0), body.readUInt32BE(4), body[8], body[9]];
    if (kind === 'IDAT') parts.push(body);
    at += size + 12;
  }
  if (depth !== 8 || ![2, 6].includes(type)) throw new Error(`png ${depth}/${type}`);
  const n = type === 6 ? 4 : 3;
  const raw = inflateSync(Buffer.concat(parts));
  const row = width * n;
  const px = new Uint8ClampedArray(width * height * 4);
  let last = new Uint8Array(row);
  for (let y = 0; y < height; y++) {
    const filter = raw[y * (row + 1)];
    const line = Uint8Array.from(raw.subarray(y * (row + 1) + 1, (y + 1) * (row + 1)));
    for (let x = 0; x < row; x++) {
      const [a, b, c] = [x >= n ? line[x - n] : 0, last[x], x >= n ? last[x - n] : 0];
      const p = a + b - c;
      const [pa, pb, pc] = [Math.abs(p - a), Math.abs(p - b), Math.abs(p - c)];
      line[x] += [0, a, b, (a + b) >> 1, pa <= pb && pa <= pc ? a : pb <= pc ? b : c][filter];
    }
    for (let x = 0; x < width; x++) { for (let k = 0; k < 3; k++) px[(y * width + x) * 4 + k] = line[x * n + k]; px[(y * width + x) * 4 + 3] = n === 4 ? line[x * 4 + 3] : 255; }
    last = line;
  }
  return { width, height, px };
}
function writePng(path, { width, height, px }) {
  const chunk = (kind, body) => { const b = Buffer.concat([Buffer.from(kind, 'latin1'), body]); const o = Buffer.alloc(b.length + 8); o.writeUInt32BE(body.length, 0); b.copy(o, 4); o.writeUInt32BE(crc32(b), b.length + 4); return o; };
  const raw = Buffer.alloc(height * (width * 4 + 1));
  for (let y = 0; y < height; y++) Buffer.from(px.buffer, y * width * 4, width * 4).copy(raw, y * (width * 4 + 1) + 1);
  const head = Buffer.alloc(13); head.writeUInt32BE(width, 0); head.writeUInt32BE(height, 4); head[8] = 8; head[9] = 6;
  writeFileSync(path, Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk('IHDR', head), chunk('IDAT', deflateSync(raw, { level: 6 })), chunk('IEND', Buffer.alloc(0))]));
}

const SLOTS = { top: /Tops/, bottom: /Bottoms/, body: /Body.*SKIN/, hair: /_HAIR/ };
const cloths = new Map(); // 그림 번호 → { slot, pieces }
for (const mesh of gltf.meshes) for (const p of mesh.primitives) {
  const m = gltf.materials[p.material];
  const slot = Object.keys(SLOTS).find((s) => SLOTS[s].test(m.name));
  const texture = m.pbrMetallicRoughness?.baseColorTexture?.index;
  if (!slot || texture === undefined) continue;
  const image = gltf.textures[texture].source;
  const cloth = cloths.get(image) ?? { slot, pieces: [], names: new Set() };
  cloths.set(image, cloth);
  cloth.names.add(m.name);
  if (slot === 'hair') continue;
  const normal = accessor(p.attributes.NORMAL).map((v, i) => (i % 3 === 2 ? -v : v)); // VRM 0.x는 -z를 본다
  cloth.pieces.push({ position: accessor(p.attributes.POSITION), normal, uv: accessor(p.attributes.TEXCOORD_0), index: accessor(p.indices) });
}
// 원래 옷 그림에서 주름의 명암만 남긴다 (src/wardrobe/wardrobe.ts의 foldsOf와 같다)
const foldsOf = (d, n) => { const o = new Float32Array(n).fill(1); for (let i = 0; i < n; i++) { const [r, g, b] = [d[i * 4], d[i * 4 + 1], d[i * 4 + 2]]; if (d[i * 4 + 3] < 250 || r < 190 || r - b > 45 || b > r) continue; o[i] = Math.min(1.02, 0.35 + 0.65 * ((r + g + b) / 3 / 242)); } return o; };
const list = {};
for (const [image, { slot, pieces, names }] of cloths) {
  const original = readPng(view(gltf.images[image].bufferView));
  const { width, height } = original;
  const materials = [...names];
  if (slot === 'hair') {
    for (const [name, { color }] of Object.entries(HAIRS)) {
      if (!color) continue;
      const px = original.px.slice();
      dye(px, color);
      const to = `hair_${image}_${name}.png`;
      writePng(join(godot, 'assets/character/outfits', to), { width, height, px });
      ((list.hair ??= {})[name] ??= []).push({ materials, file: to });
    }
    continue;
  }
  if (width !== height) throw new Error(`정사각형이 아닌 그림: ${width}x${height}`);
  const atlas = createAtlas(pieces, width);
  for (const [name, { look }] of Object.entries(OUTFITS)) {
    if (!look) continue;
    const px = original.px.slice();
    const folds = slot === 'top' ? foldsOf(px, width * height) : null;
    for (let i = 0; i < width * height; i++) {
      const x = atlas.at[i * 4];
      if (Number.isNaN(x)) continue;
      const color = look[slot]({ x, y: atlas.at[i * 4 + 1], z: atlas.at[i * 4 + 2], side: Math.abs(x), front: atlas.at[i * 4 + 3] > 0, u: (i % width) / width, v: i / width / width, light: folds ? folds[i] : 1 });
      if (color) for (let k = 0; k < 4; k++) px[i * 4 + k] = color[k] * 255;
    }
    const to = `${slot}_${name}.png`;
    writePng(join(godot, 'assets/character/outfits', to), { width, height, px });
    ((list.outfits ??= {})[name] ??= []).push({ materials, file: to });
    console.log('outfit', to, width);
  }
}
save('wardrobe', list);
console.log('함수라서 옮기지 못한 값:', lost.length ? lost : '없음');

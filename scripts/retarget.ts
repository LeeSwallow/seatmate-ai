// 사람 모션(GLB)을 하린의 뼈대에 맞는 작은 JSON으로 바꾼다.
// 사용: node scripts/retarget.ts <캐릭터.vrm> <기준 자세.glb> <출력.json> <이름=파일.glb> ...
// 뼈 이름은 Unreal 방식(spine_01, upperarm_l ...)이면 그대로 된다.
import { readFileSync, writeFileSync } from 'node:fs';
import * as THREE from 'three';
import { GLTFLoader } from 'three/addons/loaders/GLTFLoader.js';
import { MeshoptDecoder } from 'three/addons/libs/meshopt_decoder.module.js';

const FPS = 20;
const SIDES = [['l', 'left'], ['r', 'right']] as const;
const FINGERS = [['thumb', 'Thumb'], ['index', 'Index'], ['middle', 'Middle'], ['ring', 'Ring'], ['pinky', 'Little']] as const;
const KNUCKLES = ['Proximal', 'Intermediate', 'Distal'];
const THUMB = ['Metacarpal', 'Proximal', 'Distal'];
// [원본 뼈, VRM 뼈, 부모 VRM 뼈, 방향을 정하는 원본 자식 뼈]
const BONES: [string, string, string | null, string][] = [
  ['spine_01', 'spine', null, 'spine_02'], ['spine_02', 'chest', 'spine', 'spine_03'], ['spine_03', 'upperChest', 'chest', 'neck_01'],
  ['neck_01', 'neck', 'upperChest', 'head'], ['head', 'head', 'neck', 'head_leaf'],
];
for (const [s, side] of SIDES) {
  BONES.push([`clavicle_${s}`, `${side}Shoulder`, 'upperChest', `upperarm_${s}`], [`upperarm_${s}`, `${side}UpperArm`, `${side}Shoulder`, `lowerarm_${s}`],
    [`lowerarm_${s}`, `${side}LowerArm`, `${side}UpperArm`, `hand_${s}`], [`hand_${s}`, `${side}Hand`, `${side}LowerArm`, `middle_01_${s}`]);
  for (const [from, to] of FINGERS)
    for (const [i, part] of (to === 'Thumb' ? THUMB : KNUCKLES).entries())
      BONES.push([`${from}_0${i + 1}_${s}`, `${side}${to}${part}`, i ? `${side}${to}${(to === 'Thumb' ? THUMB : KNUCKLES)[i - 1]}` : `${side}Hand`, i < 2 ? `${from}_0${i + 2}_${s}` : `${from}_04_leaf_${s}`]);
}

const load = (file: string) => new Promise<{ scene: THREE.Group; animations: THREE.AnimationClip[] }>((done, fail) => {
  const b = readFileSync(file);
  new GLTFLoader().setMeshoptDecoder(MeshoptDecoder).parse(b.buffer.slice(b.byteOffset, b.byteOffset + b.byteLength) as ArrayBuffer, '', done, fail);
});
const node = (root: THREE.Object3D, name: string) => root.getObjectByName(name) ?? (() => { throw new Error(`뼈가 없습니다: ${name}`); })();
const turn = (o: THREE.Object3D) => o.getWorldQuaternion(new THREE.Quaternion());
const spot = (o: THREE.Object3D) => o.getWorldPosition(new THREE.Vector3());

const [vrmFile, restFile, out, ...clips] = process.argv.slice(2);
const rest = await load(restFile);
if (rest.animations[0]) {
  const mixer = new THREE.AnimationMixer(rest.scene);
  mixer.clipAction(rest.animations[0]).play();
  mixer.setTime(0);
}
rest.scene.updateMatrixWorld(true);
const toe = spot(node(rest.scene, 'ball_l')).sub(spot(node(rest.scene, 'foot_l')));
if (toe.z < Math.abs(toe.x)) throw new Error('기준 자세가 +z를 보고 있지 않습니다');

// 하린의 뼈가 놓인 자리. +z를 보는 방향으로 맞춰 읽는다
function readVrm(file: string) {
  const b = readFileSync(file);
  const json = JSON.parse(b.subarray(20, 20 + b.readUInt32LE(12)).toString());
  const old = json.extensions.VRM;
  const nodes: THREE.Object3D[] = json.nodes.map((n: { translation?: number[]; rotation?: number[]; scale?: number[] }) => {
    const o = new THREE.Object3D();
    if (n.translation) o.position.fromArray(n.translation);
    if (n.rotation) o.quaternion.fromArray(n.rotation as [number, number, number, number]);
    if (n.scale) o.scale.fromArray(n.scale);
    return o;
  });
  json.nodes.forEach((n: { children?: number[] }, i: number) => n.children?.forEach((c) => nodes[i].add(nodes[c])));
  const root = new THREE.Group().add(...nodes.filter((o) => !o.parent));
  if (old) root.rotation.y = Math.PI;
  root.updateMatrixWorld(true);
  const rename = (bone: string) => (old ? bone.replace('ThumbProximal', 'ThumbMetacarpal').replace('ThumbIntermediate', 'ThumbProximal') : bone);
  const map: [string, number][] = old
    ? old.humanoid.humanBones.map((h: { bone: string; node: number }) => [rename(h.bone), h.node])
    : Object.entries(json.extensions.VRMC_vrm.humanoid.humanBones).map(([bone, h]) => [bone, (h as { node: number }).node]);
  return new Map(map.map(([bone, i]) => [bone, nodes[i]]));
}
const harin = readVrm(vrmFile);
const own = (name: string) => harin.get(name) ?? (() => { throw new Error(`캐릭터에 뼈가 없습니다: ${name}`); })();

// 손바닥이 보는 방향. 손목과 검지, 새끼손가락의 뿌리로 구한다
const palm = (wrist: THREE.Vector3, index: THREE.Vector3, little: THREE.Vector3, side: string) =>
  index.clone().sub(wrist).cross(little.clone().sub(wrist)).normalize().multiplyScalar(side === 'left' ? 1 : -1);
const palms = Object.fromEntries(SIDES.map(([s, side]) => [side, {
  from: palm(spot(node(rest.scene, `hand_${s}`)), spot(node(rest.scene, `index_01_${s}`)), spot(node(rest.scene, `pinky_01_${s}`)), side),
  to: palm(spot(own(`${side}Hand`)), spot(own(`${side}IndexProximal`)), spot(own(`${side}LittleProximal`)), side),
}]));
for (const [side, p] of Object.entries(palms)) console.log(side, '손바닥', p.from.toArray().map((v) => v.toFixed(2)).join(' '), '/', p.to.toArray().map((v) => v.toFixed(2)).join(' '));
const frame = (dir: THREE.Vector3, normal: THREE.Vector3) => {
  const x = dir.clone().normalize();
  const z = x.clone().cross(normal).normalize();
  return new THREE.Quaternion().setFromRotationMatrix(new THREE.Matrix4().makeBasis(x, z.clone().cross(x), z));
};
// 뼈마다 '뻗은 방향'과 '손바닥 방향'을 원본과 하린에게서 따로 재서 맞춘다. 손 모양과 팔 길이가 달라도 같은 손짓이 된다
const base = new Map(BONES.map(([from, to, , child]) => {
  const bone = node(rest.scene, from);
  const undo = turn(bone).invert();
  if (!/Arm|Hand|Thumb|Index|Middle|Ring|Little/.test(to)) return [to, undo] as const;
  const side = to.startsWith('left') ? 'left' : 'right';
  const next = BONES.find(([, , parent, ]) => parent === to)?.[1];
  const target = to.endsWith('Hand') ? `${side}MiddleProximal` : next;
  const mine = own(to);
  // 끝마디는 다음 뼈가 없으므로 앞마디의 방향을 쓴다
  const dir = target ? spot(own(target)).sub(spot(mine)) : spot(mine).sub(spot(mine.parent!));
  const source = target ? spot(node(rest.scene, to.endsWith('Hand') ? `middle_01_${side[0]}` : child)).sub(spot(bone)) : spot(bone).sub(spot(bone.parent!));
  return [to, undo.multiply(frame(source, palms[side].from)).multiply(frame(dir, palms[side].to).invert())] as const;
}));

const motions: Record<string, { duration: number; frames: number; bones: Record<string, number[]> }> = {};
for (const item of clips) {
  const [name, file] = item.split('=');
  const { scene, animations } = await load(file);
  const mixer = new THREE.AnimationMixer(scene);
  mixer.clipAction(animations[0]).play();
  const { duration } = animations[0];
  const frames = Math.max(2, Math.round(duration * FPS));
  const bones: Record<string, number[]> = Object.fromEntries(BONES.map(([, to]) => [to, []]));
  for (let f = 0; f < frames; f++) {
    mixer.setTime((f / frames) * duration);
    scene.updateMatrixWorld(true);
    const global = new Map<string, THREE.Quaternion>();
    const hips = turn(node(scene, 'pelvis')).multiply(turn(node(rest.scene, 'pelvis')).invert());
    for (const [from, to, parent] of BONES) {
      const q = turn(node(scene, from)).multiply(base.get(to)!);
      global.set(to, q);
      const local = (parent ? global.get(parent)!.clone() : hips).invert().multiply(q);
      const past = bones[to].slice(-4);
      if (past.length && local.dot(new THREE.Quaternion(...(past as [number, number, number, number]))) < 0) local.set(-local.x, -local.y, -local.z, -local.w);
      bones[to].push(...local.toArray().map((v) => Math.round(v * 1e4) / 1e4));
    }
  }
  motions[name] = { duration: Math.round(duration * 1000) / 1000, frames, bones };
  console.log(name, `${duration.toFixed(2)}초`, `${frames}장`);
}
writeFileSync(out, JSON.stringify(motions));

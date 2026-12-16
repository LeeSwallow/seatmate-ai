import * as THREE from 'three';
import { GLTFLoader } from 'three/addons/loaders/GLTFLoader.js';
import { VRMLoaderPlugin, VRMUtils, type VRM, type VRMHumanBoneName } from '@pixiv/three-vrm';
import type { Emotion, Gesture } from '../shared/rules.ts';
import { Character } from './character/character.ts';
import type { Cut, Shot } from './config/camera.ts';
import { FRAME } from './config/motion.ts';
import { GESTURES, type Look } from './config/poses.ts';
import { MachineManager } from './core/manager.ts';
import type { Library } from './character/motion.ts';
import type { Place } from '../shared/place.ts';
import { furnish } from './config/places.ts';
import { createRoom } from './room.ts';
import { Wardrobe } from './wardrobe/wardrobe.ts';
import type { Outfit } from './wardrobe/looks.ts';
import { CameraRig, type Rect } from './stage/camera.ts';
import { Exposure } from './stage/exposure.ts';
import { Hearts } from './stage/hearts.ts';

export type { Cut, Look, Rect, Shot };
export type Touch = 'headpat' | 'poke' | 'cheek' | 'refuse'; // refuse: 몸에 손대려 할 때. 하린이 거절한다

// 전용 캐릭터로 바꿀 때: public/character.vrm 파일만 교체하면 된다.
const CHARACTER_URL = '/character.vrm';
const MOTIONS_URL = '/motions.json'; // scripts/retarget.ts로 만든다. 없으면 코드로 만든 자세만 쓴다
const SEAT_HEIGHT = 0.605;
const CELEBRATE = { time: 4, zoom: 0.6 };

// 3D 화면의 창구. 바깥에서는 여기 있는 함수만 부르고, 안쪽 부품은 서로의 속을 모른다.
export function createScene(canvas: HTMLCanvasElement, machines = new MachineManager(), place: Place = 'office') {
  furnish(place);
  const renderer = new THREE.WebGLRenderer({ canvas, antialias: true });
  renderer.setPixelRatio(Math.min(devicePixelRatio, 2));
  renderer.shadowMap.enabled = true;
  renderer.shadowMap.type = THREE.PCFShadowMap;
  const scene = new THREE.Scene();
  const room = createRoom(scene, canvas, place);
  const rig = new CameraRig(canvas, machines, room.seat);
  const exposure = new Exposure();
  const hearts = new Hearts(scene);
  const calm = matchMedia('(prefers-reduced-motion: reduce)');
  let harin: Character | null = null;
  let wardrobe: Wardrobe | null = null;
  let outfit: Outfit = 'cardigan';
  let celebrating = 0;

  const resize = () => renderer.setSize(innerWidth, innerHeight, false);
  addEventListener('resize', resize);
  resize();

  async function load(onProgress?: (ratio: number) => void) {
    const loader = new GLTFLoader();
    loader.register((parser) => new VRMLoaderPlugin(parser));
    const clips: Promise<Library> = fetch(MOTIONS_URL).then((r) => (r.ok ? r.json() : {})).catch(() => ({}));
    const gltf = await loader.loadAsync(CHARACTER_URL, (e) => {
      if (e.total) onProgress?.(e.loaded / e.total);
    });
    const model = gltf.userData.vrm as VRM;
    VRMUtils.removeUnnecessaryVertices(gltf.scene);
    VRMUtils.combineSkeletons(gltf.scene);
    VRMUtils.rotateVRM0(model);
    model.scene.traverse((o) => {
      o.frustumCulled = false;
      o.castShadow = true;
    });
    wardrobe = new Wardrobe(model);
    wardrobe.wear(outfit);
    exposure.watch(model);
    const character = new Character(model, machines, await clips, { seat: room.seat, chair: room.chair, camera: rig.camera });
    character.sit(scene, SEAT_HEIGHT);
    harin = character;
  }

  const timer = new THREE.Timer();
  let pending = 0;
  renderer.setAnimationLoop(() => {
    timer.update();
    pending += timer.getDelta();
    if (pending < FRAME) return;
    const dt = Math.min(pending, 0.1);
    pending = 0;
    celebrating = Math.max(0, celebrating - dt);
    rig.still = calm.matches;
    rig.near = Math.max(harin ? GESTURES[harin.gestures.current].zoom : 0, celebrating ? CELEBRATE.zoom : 0);
    room.update(dt, calm.matches);
    hearts.update(dt);
    rig.update(dt);
    harin?.update(dt, calm.matches);
    exposure.update(room.light());
    renderer.render(scene, rig.camera);
  });

  // 화면에서 누른 곳이 머리, 볼, 어깨인지 알려 준다
  function touchAt(x: number, y: number): Touch | null {
    if (!harin || rig.shot === 'monitor') return null;
    const { humanoid } = harin.vrm;
    const spot = (name: VRMHumanBoneName, up = 0): [number, number] | null => {
      const p = humanoid.getRawBoneNode(name)?.getWorldPosition(new THREE.Vector3());
      if (!p) return null;
      p.y += up;
      p.project(rig.camera);
      return [((p.x + 1) / 2) * innerWidth, ((1 - p.y) / 2) * innerHeight];
    };
    const head = spot('head', 0.1);
    const neck = spot('head', -0.05);
    if (!head || !neck) return null;
    const size = Math.hypot(head[0] - neck[0], head[1] - neck[1]); // 화면 속 15cm
    const within = (p: [number, number] | null, r: number) => p !== null && Math.hypot(p[0] - x, p[1] - y) < size * r;
    if (within(spot('leftEye', -0.05), 0.32) || within(spot('rightEye', -0.05), 0.32)) return 'cheek';
    if (within(head, 1)) return 'headpat';
    if (within(spot('leftUpperArm'), 0.7) || within(spot('rightUpperArm'), 0.7)) return 'poke';
    if (within(spot('chest'), 0.9) || within(spot('spine'), 0.8)) return 'refuse';
    return null;
  }

  return {
    machines,
    load,
    touchAt,
    setTheme: room.setTheme,
    setNote: room.setNote,
    setShot: (name: Shot, cut?: Cut) => rig.setShot(name, cut),
    // 모니터를 보는 동안 그 화면의 자리를 알려 준다. 다른 곳을 보거나 도는 중이면 null이다
    onMonitor: (listener: (rect: Rect | null) => void) => rig.watchMonitor(listener),
    setInset(covered: { right: number; bottom: number }) {
      rig.inset = { ...covered };
    },
    // 씬이 시선을 정한다. null이면 감정에 맡긴다
    setLook: (at: Look | null): void => harin?.look(at),
    setGesture: (name: Gesture, force = false): void => harin?.play(name, force),
    setEmotion(name: Emotion) {
      if (harin) harin.emotion = name;
    },
    setTalking: (value: boolean): void => void harin?.activity.send(value ? 'SPEAK' : 'HUSH'),
    setWorking: (value: boolean): void => void harin?.activity.send(value ? 'WORK' : 'REST'),
    wear(next: Outfit) {
      outfit = next;
      wardrobe?.wear(next);
    },
    // 힐끔 보다가 눈이 마주치면 일하던 하린이 작게 웃는다
    notice: (): void => void harin?.gaze.machine.send('NOTICE'),
    celebrate() {
      celebrating = CELEBRATE.time;
      if (!calm.matches) hearts.launch();
    },
  };
}

export type Stage = ReturnType<typeof createScene>;

import * as THREE from 'three';
import { GLTFLoader } from 'three/addons/loaders/GLTFLoader.js';
import { VRMLoaderPlugin, VRMUtils, type VRM, type VRMHumanBoneName } from '@pixiv/three-vrm';
import type { Emotion, Gesture } from '../shared/rules.ts';
import { Character } from './character/character.ts';
import { ANGLES, FIT, MONITOR, SHOTS, type Cut, type Shot } from './config/camera.ts';
import { FRAME } from './config/motion.ts';
import { GESTURES, type Look } from './config/poses.ts';
import { MachineManager } from './core/manager.ts';
import type { Library } from './character/motion.ts';
import { download, painted } from './loading/screen.ts';
import type { Report } from './loading/loader.ts';
import { Ambience } from './stage/ambience.ts';
import type { Place } from '../shared/place.ts';
import { furnish } from './config/places.ts';
import { createRoom } from './room.ts';
import { loadFurniture } from './stage/furniture.ts';
import { FURNITURE } from './config/furniture.ts';
import { Wardrobe, type Style } from './wardrobe/wardrobe.ts';
import { CameraRig, type Rect } from './stage/camera.ts';
import { BLUR } from './config/film.ts';
import { DESK, HER_MONITOR } from './config/desk.ts';
import { Film } from './stage/film.ts';
import { Gloss } from './stage/gloss.ts';
import { Pace } from './stage/pace.ts';
import { Exposure } from './stage/exposure.ts';
import { Hearts } from './stage/hearts.ts';

export type { Cut, Look, Rect, Shot };
export type SpotName = 'talk' | 'tasks' | 'mine' | 'music' | 'lamp' | 'window'; // 장면에서 누르는 것. tasks는 하린의 화면, mine은 내 화면
export type SpotPlaces = Partial<Record<SpotName, [x: number, y: number]>>; // 카메라 뒤에 있는 것은 빠진다
export type Touch = 'headpat' | 'poke' | 'cheek' | 'refuse'; // refuse: 몸에 손대려 할 때. 하린이 거절한다
export type Pressed = Touch | 'talk' | 'tasks' | 'mine'; // 말을 걸거나 화면을 누른 것까지

// 전용 캐릭터로 바꿀 때: public/character.vrm 파일만 교체하면 된다.
const CHARACTER_URL = '/character.vrm';
const MOTIONS_URL = '/motions.json'; // scripts/retarget.ts로 만든다. 없으면 코드로 만든 자세만 쓴다
const SEAT_HEIGHT = 0.605;
const WARM: Shot[] = ['wide', 'window', 'monitor', 'desk', 'close']; // 처음 보일 때 끊기지 않게 미리 그려 둘 구도
const CELEBRATE = { time: 4, zoom: 0.6 };

// 3D 화면의 창구. 바깥에서는 여기 있는 함수만 부르고, 안쪽 부품은 서로의 속을 모른다.
export function createScene(canvas: HTMLCanvasElement, machines = new MachineManager(), place: Place = 'office') {
  furnish(place);
  const renderer = new THREE.WebGLRenderer({ canvas, antialias: true });
  renderer.shadowMap.enabled = true;
  renderer.shadowMap.type = THREE.PCFShadowMap;
  const scene = new THREE.Scene();
  const room = createRoom(scene, canvas, place);
  const rig = new CameraRig(canvas, machines, room.seat);
  rig.head = () => harin?.vrm.humanoid.getRawBoneNode('head')?.getWorldPosition(new THREE.Vector3()).add(new THREE.Vector3(0, FIT.face, 0)) ?? null;
  const exposure = new Exposure();
  const hearts = new Hearts(scene);
  const calm = matchMedia('(prefers-reduced-motion: reduce)');
  let harin: Character | null = null;
  let working = false;
  let wardrobe: Wardrobe | null = null;
  let style: Style = { outfit: 'cardigan', hair: 'brown' };
  let celebrating = 0;

  const film = new Film();
  const gloss = new Gloss(DESK);
  const ambience = new Ambience(renderer);
  const pace = new Pace();
  gloss.watch(scene);
  let rich = true; // 카메라 효과와 책상 반사를 쓰는가
  let frame = 0;
  let onSpots: (at: SpotPlaces | null) => void = () => {};

  const resize = () => {
    renderer.setPixelRatio(Math.min(devicePixelRatio, rich ? pace.now.pixels : 2));
    renderer.setSize(innerWidth, innerHeight, false);
    if (rich) film.resize(canvas.width, canvas.height);
  };
  addEventListener('resize', resize);
  resize();

  let clips: Library = {};
  async function loadMotions() {
    const res = await fetch(MOTIONS_URL);
    if (!res.ok) throw new Error(`${MOTIONS_URL}: ${res.status}`);
    clips = (await res.json()) as Library;
  }

  const loadRoom = async (report: Report) => {
    if (FURNITURE[place].length) room.furnish(await loadFurniture(report));
  };

  async function loadCharacter(report: Report) {
    const loader = new GLTFLoader();
    loader.register((parser) => new VRMLoaderPlugin(parser));
    const file = await download(CHARACTER_URL, report);
    report(0.9);
    await painted();
    const gltf = await loader.parseAsync(file, '/');
    const model = gltf.userData.vrm as VRM;
    VRMUtils.removeUnnecessaryVertices(gltf.scene);
    VRMUtils.combineSkeletons(gltf.scene);
    VRMUtils.rotateVRM0(model);
    model.scene.traverse((o) => {
      o.frustumCulled = false;
      o.castShadow = true;
    });
    wardrobe = new Wardrobe(model);
    wardrobe.wear(style);
    exposure.watch(model);
    model.scene.visible = false; // 동작까지 다 읽은 뒤 자리에 앉힌다
    seated = () => {
      const character = new Character(model, machines, clips, { seat: room.seat, chair: room.chair, camera: rig.camera });
      character.sit(scene, SEAT_HEIGHT);
      model.scene.visible = true;
      harin = character;
      if (working) character.activity.send('WORK');
    };
  }
  let seated = () => {};

  // 셰이더를 만들고 구도마다 한 번씩 그려 둔다. 이것을 미뤄 두면 처음 화면을 옮길 때 끊긴다
  async function prepare(report: Report) {
    seated();
    seated = () => {};
    ambience.update(scene, room.light(), rich, 1);
    renderer.setRenderTarget(rich ? film.stage : null);
    const compiled = renderer.compileAsync(scene, rig.camera);
    renderer.setRenderTarget(null);
    await Promise.race([compiled, new Promise((done) => setTimeout(done, 8000))]); // 드라이버가 답하지 않아도 앱은 열린다
    report(0.6);
    preparing = true;
    const camera = rig.camera.clone();
    try {
      for (const [i, name] of WARM.entries()) {
        const { from, to, fov } = SHOTS[name];
        Object.assign(camera, { fov });
        camera.position.set(...from);
        camera.lookAt(...to);
        camera.updateProjectionMatrix();
        draw(0, camera, name);
        report(0.6 + (0.4 * (i + 1)) / WARM.length);
        await painted();
      }
    } finally {
      preparing = false;
    }
  }
  let preparing = false;

  const timer = new THREE.Timer();
  let pending = 0;
  renderer.setAnimationLoop(() => {
    timer.update();
    pending += timer.getDelta();
    if (preparing) return;
    if (rich && harin && pace.update(timer.getDelta())) resize();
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
    ambience.update(scene, room.light(), rich, dt);
    room.mine.visible = !hiding();
    draw(timer.getElapsed());
    placeSpots();
  });

  // 둘러보다가 내 화면이 하린을 가리면 잠깐 치운다
  function hiding() {
    const { x, z } = rig.camera.position;
    if (rig.shot === 'monitor' || x < MONITOR.z - 0.12) return false;
    const cross = x > MONITOR.z ? (z * MONITOR.z) / x : z; // 하린에게 가는 시선이 화면의 면을 지나는 곳
    return Math.abs(cross + MONITOR.x) < MONITOR.width / 2 + 0.1;
  }

  function draw(time: number, camera = rig.camera, shot = rig.shot) {
    if (!rich) return renderer.render(scene, camera);
    camera.updateMatrixWorld();
    // 비친 모습은 흐려서, 몇 장면에 한 번만 다시 그려도 티가 나지 않는다
    if ((preparing || (pace.now.gloss && frame++ % pace.now.gloss === 0)) && shot !== 'monitor' && shot !== 'window') gloss.render(renderer, scene, camera);
    film.render(renderer, scene, camera, { focus: rig.focus, blur: BLUR[shot], night: room.light().night }, time);
  }

  function placeSpots() {
    if (!(ANGLES as readonly Shot[]).includes(rig.shot)) return onSpots(null);
    const places: SpotPlaces = {};
    for (const [name, at] of Object.entries(room.spots) as [SpotName, THREE.Vector3][]) {
      const p = onScreen(at);
      if (p) places[name] = p;
    }
    if (!room.mine.visible) delete places.mine;
    // 작은 점은 멀리서 겹치거나 하린에게 가려지면 뺀다
    for (const small of ['music', 'lamp', 'window'] as const) if (rig.shot === 'wide' || (places[small] && bodyAt(...places[small]))) delete places[small];
    // 말 걸기는 얼굴을 가리지 않게 머리 위에 둔다
    const [head, neck] = [boneAt('head', 0.1), boneAt('head', -0.05)];
    if (head && neck) places.talk = [head[0], head[1] - Math.hypot(head[0] - neck[0], head[1] - neck[1]) * 0.95];
    onSpots(places);
  }

  function onScreen(at: THREE.Vector3): [number, number] | null {
    const p = at.clone().project(rig.camera);
    return p.z > 1 ? null : [((p.x + 1) / 2) * innerWidth, ((1 - p.y) / 2) * innerHeight];
  }
  function boneAt(name: VRMHumanBoneName, up = 0) {
    const p = harin?.vrm.humanoid.getRawBoneNode(name)?.getWorldPosition(new THREE.Vector3());
    if (!p) return null;
    p.y += up;
    return onScreen(p);
  }

  // 하린의 화면이나 내 화면 위인가. 옆에서 보면 얇으니 조금 넉넉하게 본다
  function displayAt(x: number, y: number): 'tasks' | 'mine' | null {
    const over = (m: typeof MONITOR | typeof HER_MONITOR) => {
      const corners = [[-1, -1], [1, -1], [-1, 1], [1, 1]].map(([u, v]) => onScreen(room.seat.localToWorld(new THREE.Vector3(m.x + (u * m.width) / 2, m.y + (v * m.height) / 2, m.z))));
      if (corners.some((c) => !c)) return false;
      const [xs, ys] = [0, 1].map((i) => corners.map((c) => c![i]));
      return x > Math.min(...xs) - 12 && x < Math.max(...xs) + 12 && y > Math.min(...ys) - 12 && y < Math.max(...ys) + 12;
    };
    return room.mine.visible && over(MONITOR) ? 'mine' : over(HER_MONITOR) ? 'tasks' : null;
  }

  // 화면에서 누른 곳이 머리, 볼, 어깨인지, 아니면 말을 걸거나 화면을 누른 것인지 알려 준다
  function touchAt(x: number, y: number): Pressed | null {
    if (rig.shot === 'monitor' || rig.orbit.dragging) return null;
    return bodyAt(x, y) ?? displayAt(x, y);
  }

  function bodyAt(x: number, y: number): Touch | 'talk' | null {
    const spot = boneAt;
    const head = spot('head', 0.1);
    const neck = spot('head', -0.05);
    if (!head || !neck) return null;
    const size = Math.hypot(head[0] - neck[0], head[1] - neck[1]); // 화면 속 15cm
    const within = (p: [number, number] | null, r: number) => p !== null && Math.hypot(p[0] - x, p[1] - y) < size * r;
    if (within(spot('leftEye', -0.05), 0.32) || within(spot('rightEye', -0.05), 0.32)) return 'cheek';
    if (within(head, 1)) return 'headpat';
    if (within(spot('leftUpperArm'), 0.7) || within(spot('rightUpperArm'), 0.7)) return 'poke';
    if (within(spot('chest'), 0.9) || within(spot('spine'), 0.8)) return 'refuse';
    if (within(head, 1.5) || (['leftLowerArm', 'rightLowerArm', 'leftHand', 'rightHand'] as const).some((name) => within(spot(name), 0.6))) return 'talk';
    return null;
  }

  return {
    machines,
    // 한 장면을 그리는 데 드는 가장 짧은 시간(밀리초). 검토용
    cost(times = 30) {
      const gl = renderer.getContext();
      return Math.min(...Array.from({ length: times }, () => {
        const begun = performance.now();
        draw(0);
        gl.readPixels(0, 0, 1, 1, gl.RGBA, gl.UNSIGNED_BYTE, new Uint8Array(4));
        return performance.now() - begun;
      }));
    },
    pace,
    loadMotions,
    loadRoom,
    loadCharacter,
    prepare,
    touchAt,
    // 화면에서 머리 가운데가 있는 자리
    headAt: () => boneAt('head', 0.1),
    // 머리에 얹은 손. sway, dip: 손이 머리 가운데에서 옆과 아래로 벗어난 정도(-1~1), comfort: 편안해진 정도(0~1). 손을 떼면 null
    pet(hand: { sway: number; dip: number; comfort: number } | null) {
      if (harin) harin.petted = hand ? { press: 1, ...hand } : { ...harin.petted, press: 0 };
    },
    hold: (on: boolean): void => void (rig.orbit.held = on),
    setTheme: room.setTheme,
    setNote: room.setNote,
    lampOn: room.lampOn,
    toggleLamp: room.toggleLamp,
    onSpots: (listener: (at: SpotPlaces | null) => void): void => void (onSpots = listener),
    setRich(value: boolean) {
      rich = value;
      gloss.on = value;
      room.setRich(value);
      resize();
    },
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
    setWorking: (value: boolean): void => {
      working = value; // 하린보다 먼저 올 수 있다. 집중 중에 새로고침했을 때다
      harin?.activity.send(value ? 'WORK' : 'REST');
    },
    wear(next: Style) {
      style = next;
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

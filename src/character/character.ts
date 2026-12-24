import * as THREE from 'three';
import type { VRM, VRMHumanBoneName } from '@pixiv/three-vrm';
import type { Emotion, Gesture } from '../../shared/rules.ts';
import { groundAt } from '../config/desk.ts';
import { APART, BLINK, BREATH, DESK_REST, DRIFT, FADE, FOLLOW, PET, SPEED, TALK, TOUCH, meltOf } from '../config/motion.ts';
import { ARMS, BROWSING, GESTURES, GRIPS, HANDS, HAND_REST, LIFTED, REST, TALK_CLIP, TYPING, type Arm, type Look, type Pose } from '../config/poses.ts';
import { Machine } from '../core/machine.ts';
import type { MachineManager } from '../core/manager.ts';
import { Spring, Turn, springs } from '../core/spring.ts';
import { EMOTIONS, type FaceKey } from '../emotions.ts';
import { addBlush, setupFace } from '../face.ts';
import { ArmRig, type Reach } from './arm.ts';
import { createActivity } from './activity.ts';
import { Gaze } from './gaze.ts';
import { GesturePlayer } from './gestures.ts';
import { DIGITS, HandRig } from './hand.ts';
import { MotionLibrary, type Library } from './motion.ts';
import { Typist } from './typist.ts';

const PARTS = ['UpperArm', 'LowerArm', 'Hand'] as const;
const CORE = ['spine', 'chest', 'neck', 'head'] as const;
const FACE_KEYS: Exclude<FaceKey, 'blink'>[] = ['happy', 'angry', 'sad', 'relaxed', 'surprised', 'smirk', 'grin', 'pout', 'soft'];
const approach = (from: number, to: number, speed: number, dt: number) => from + (to - from) * (1 - Math.exp(-dt * speed));

// 하린의 몸. 무엇을 할지는 상태 머신들이 정하고, 여기서는 그 결과를 뼈와 얼굴에 옮긴다.
export class Character {
  emotion: Emotion = 'neutral';
  readonly activity;
  readonly gaze: Gaze;
  readonly gestures: GesturePlayer;
  readonly typist: Typist;
  private blink: Machine<'open' | 'shut', 'BLINK'>;
  private pose = springs('tilt', 'nod', 'lean', 'turn', 'body', 'chair', 'lift', 'curl');
  private led = { right: new Spring(1), left: new Spring(1) }; // 1이면 손이 갈 곳을 따르고, 0이면 사람 모션을 따른다
  private arms: Record<Arm, Turn[]>;
  private fingers: Record<Arm, Turn[]>;
  private core = CORE.map(() => new Turn(new THREE.Quaternion())); // 모션이 더하는 몸통과 고개의 움직임
  private rigs: Record<Arm, ArmRig>;
  private hands: Record<Arm, HandRig>;
  private landed = { right: new Spring(1), left: new Spring(1) }; // 손끝이 바닥에 닿아 있는 정도
  private goals: Record<Arm, Record<keyof Reach, Spring[]>>; // 손이 가는 길. 몸 기준으로 부드럽게 옮긴다
  private motions: MotionLibrary;
  private handed = -HAND_REST.gap; // 마지막으로 손짓한 때
  private face: Record<FaceKey, number> = { happy: 0, angry: 0, sad: 0, relaxed: 0, surprised: 0, blink: 0, smirk: 0, grin: 0, pout: 0, soft: 0 };
  private blush = 0;
  // 머리에 얹은 손. press는 0이나 1, sway와 dip은 손이 머리 가운데에서 옆과 아래로 벗어난 정도(-1~1), comfort는 편안해진 정도(0~1)
  petted = { press: 0, sway: 0, dip: 0, comfort: 0 };
  private calm = 0; // 지금 얼굴과 고개에 드러난 편안함. 손을 떼면 천천히 가라앉는다
  private mouth = 0;
  private clock = 0;
  private side: number; // VRM 0.x는 뼈의 축 방향이 반대다
  private front: number; // 모델이 정면을 볼 때의 각도
  private setFace: ReturnType<typeof setupFace>;
  private setBlush: ReturnType<typeof addBlush> = () => {};
  private eye = new THREE.Object3D();
  readonly vrm: VRM;
  private place: { seat: THREE.Object3D; chair: THREE.Object3D; camera: THREE.Camera };

  constructor(vrm: VRM, machines: MachineManager, clips: Library, place: { seat: THREE.Object3D; chair: THREE.Object3D; camera: THREE.Camera }) {
    this.vrm = vrm;
    this.place = place;
    this.side = vrm.meta.metaVersion === '0' ? -1 : 1;
    this.front = vrm.scene.rotation.y;
    this.motions = new MotionLibrary(clips, this.side);
    const track = () => ({ wrist: [0, 1, 2].map(() => new Spring()), point: [0, 1, 2].map(() => new Spring()), palm: [0, 1, 2].map(() => new Spring()), pole: [0, 1, 2].map(() => new Spring()) });
    this.goals = { right: track(), left: track() };
    this.setFace = setupFace(vrm);
    this.hands = { right: new HandRig(vrm, 'right', this.side), left: new HandRig(vrm, 'left', this.side) };
    this.fingers = { right: this.grip('right', REST).map((q) => new Turn(q)), left: this.grip('left', REST).map((q) => new Turn(q)) };
    this.arms = { right: PARTS.map(() => new Turn(new THREE.Quaternion())), left: PARTS.map(() => new Turn(new THREE.Quaternion())) };
    this.rigs = { right: new ArmRig(vrm, 'right', this.side), left: new ArmRig(vrm, 'left', this.side) };
    this.activity = createActivity(machines);
    this.gaze = new Gaze(machines);
    this.gestures = new GesturePlayer(machines);
    this.typist = new Typist(machines);
    this.blink = machines.add(new Machine<'open' | 'shut', 'BLINK'>('blink', '눈 깜빡임', 'open', {
      open: { label: '뜸', on: { BLINK: 'shut' }, after: { time: BLINK.open as [number, number], to: 'shut' } },
      shut: { label: '감음', after: { time: BLINK.shut, to: 'open' } },
    }));
    // 하는 일이 바뀌면 시선과 몸짓이 따라 바뀐다
    this.activity.onChange(({ to }) => {
      this.gaze.machine.send(to === 'working' ? 'WORK' : 'FACE');
      if (to === 'working') this.gestures.machine.send('STOP');
    });
  }

  // 의자에 앉힌다. 얼굴을 재는 동안은 정면을 보고 있어야 한다
  sit(scene: THREE.Scene, height: number) {
    const { vrm, place, eye } = this;
    scene.add(vrm.scene, eye);
    vrm.scene.updateMatrixWorld(true);
    const hips = vrm.humanoid.getNormalizedBoneNode('hips')!.getWorldPosition(new THREE.Vector3());
    vrm.scene.position.set(0, height - hips.y, -0.02);
    vrm.scene.updateMatrixWorld(true);
    this.setBlush = addBlush(vrm);
    place.seat.add(vrm.scene);
    if (vrm.lookAt) vrm.lookAt.target = eye;
    eye.position.copy(place.camera.position);
    for (let i = 0; i < 90; i++) this.update(1 / 30, false); // 처음 자세를 잡는 동안 머리카락이 튀지 않게 미리 움직여 둔다
    vrm.springBoneManager?.reset();
  }

  get talking() {
    return this.activity.is('talking', 'answering');
  }

  // force면 쉬는 시간과 상관없이 보여 준다. 디버그 패널이 쓴다
  play(gesture: Gesture, force = false) {
    if (this.activity.is('working')) return;
    if (HAND_REST.gestures.includes(gesture)) {
      if (!force && this.clock - this.handed < HAND_REST.gap) return;
      this.handed = this.clock;
    }
    this.gestures.play(gesture);
  }

  look(at: Look | null) {
    this.gaze.directed = at;
  }

  update(dt: number, still: boolean) {
    this.clock += dt;
    const { gaze, gestures, typist } = this;
    const mood = EMOTIONS[this.emotion];
    this.activity.update(dt);
    gestures.machine.update(dt);
    gaze.update(dt, { shy: (mood.away ?? 0) > 0.4, busy: this.talking || gestures.machine.is('play'), typing: typist.machine.is('burst', 'gap') }); // 칠 때는 키보드를, 읽을 때는 화면을 본다
    // 힐끔 볼 때도 손은 글쇠 위에 둔다
    const working = this.activity.is('working');
    typist.update(dt, working && gaze.atWork);
    const pose: Pose = working ? (typist.machine.is('read') ? BROWSING : TYPING) : GESTURES[gestures.current];
    this.moveBody(dt, pose, working, still);
    this.moveFace(dt, working);
    this.vrm.update(dt);
  }

  private bone(name: VRMHumanBoneName, x = 0, y = 0, z = 0) {
    this.vrm.humanoid.getNormalizedBoneNode(name)?.rotation.set(x * this.side, y, z * this.side);
  }

  // 손 모양. 엄지는 사람의 편한 손에서 시작하고, 나머지는 손가락마다 정한 각도를 쓴다
  private grip(arm: Arm, pose: Pose) {
    const now = this.gestures?.current ?? 'none';
    const borrowed = pose === GESTURES[now] && arm === 'right' ? GRIPS[now] : undefined;
    if (!borrowed) return this.hands[arm].shape(HANDS[pose.hand], (name) => this.motions.sample('idle', `${arm}${name}` as VRMHumanBoneName, 0));
    return DIGITS.map((name) => {
      const q = this.motions.sample(borrowed.name, `${borrowed.arm}${name}` as VRMHumanBoneName, borrowed.time) ?? new THREE.Quaternion();
      return borrowed.arm === arm ? q : q.set(q.x, -q.y, -q.z, q.w);
    });
  }

  // 자리, 몸, 머리 기준으로 적은 손의 목표를 월드 좌표로 바꾼다
  private locate({ space, wrist, point, palm, pole }: Pose[Arm]): Reach {
    const { seat } = this.place;
    const v = ([x, y, z]: [number, number, number]) => new THREE.Vector3(x, y, z);
    const turned = new THREE.Quaternion();
    const origin = new THREE.Vector3();
    if (space === 'head') {
      const head = this.vrm.humanoid.getNormalizedBoneNode('head')!;
      head.getWorldQuaternion(turned).multiply(this.spin(0, this.side < 0 ? Math.PI : 0)); // 뼈의 앞을 +z로 맞춘다
      head.getWorldPosition(origin);
    } else {
      turned.setFromAxisAngle(new THREE.Vector3(0, 1, 0), this.pose.chair.value * (space === 'desk' ? 0.5 : 1)).premultiply(seat.getWorldQuaternion(new THREE.Quaternion()));
      seat.getWorldPosition(origin);
    }
    const body = this.vrm.scene.getWorldQuaternion(new THREE.Quaternion()).multiply(this.spin(0, -this.front));
    return { wrist: v(wrist).applyQuaternion(turned).add(origin), point: v(point).applyQuaternion(turned), palm: v(palm).applyQuaternion(turned), pole: v(pole).applyQuaternion(body) };
  }

  // 목표가 바뀌어도 손이 순간이동하지 않게, 몸 기준 좌표에서 스프링으로 따라간다
  private follow(arm: Arm, goal: Reach, dt: number): Reach {
    const root = this.vrm.scene;
    const turned = root.getWorldQuaternion(new THREE.Quaternion());
    const origin = root.getWorldPosition(new THREE.Vector3());
    const undo = turned.clone().invert();
    const ease = (key: keyof Reach) => {
      const local = goal[key].clone();
      if (key === 'wrist') local.sub(origin);
      local.applyQuaternion(undo);
      const [x, y, z] = this.goals[arm][key].map((s, i) => s.to(local.getComponent(i), SPEED.arm, dt));
      const world = new THREE.Vector3(x, y, z).applyQuaternion(turned);
      return key === 'wrist' ? world.add(origin) : world;
    };
    return { wrist: ease('wrist'), point: ease('point'), palm: ease('palm'), pole: ease('pole') };
  }

  // 손이 책상에 파묻히면 책상 위로 올린다
  private keepAbove(rig: ArmRig) {
    const [w, t] = [rig.hand, rig.tip].map((o) => this.place.seat.worldToLocal(o.getWorldPosition(new THREE.Vector3())));
    const over = THREE.MathUtils.smoothstep(Math.max(w.z, t.z), ...DESK_REST.edge);
    const lift = Math.max(groundAt(w.x, w.z) + DESK_REST.wrist - w.y, groundAt(t.x, t.z) + DESK_REST.tip - t.y, 0) * over;
    if (lift > 0.001) rig.shift(new THREE.Vector3(0, lift, 0));
  }

  // 사람 모션은 어깨가 더 넓은 몸에서 나왔다. 두 손이 겹치지 않게 제 쪽으로 벌린다
  private keepApart(rig: ArmRig, arm: Arm, weight: number) {
    const chest = this.vrm.humanoid.getNormalizedBoneNode('chest')!;
    const out = (arm === 'right' ? -1 : 1) * this.side;
    const hand = rig.hand.getWorldPosition(new THREE.Vector3()).add(rig.tip.getWorldPosition(new THREE.Vector3())).multiplyScalar(0.5);
    const short = APART - chest.worldToLocal(hand).x * out;
    if (short * weight > 0.001) rig.shift(new THREE.Vector3(short * weight * out, 0, 0).applyQuaternion(chest.getWorldQuaternion(new THREE.Quaternion())));
  }

  private spin(x: number, y = 0, z = 0) {
    return new THREE.Quaternion().setFromEuler(new THREE.Euler(x * this.side, y, z * this.side));
  }

  private moveBody(dt: number, pose: Pose, working: boolean, still: boolean) {
    const { gaze, gestures, typist, clock } = this;
    const p = this.pose;
    const mood = EMOTIONS[working ? 'neutral' : this.emotion];
    const aim = gaze.body;
    if (gaze.held >= FOLLOW.head) p.turn.to(aim.turn, SPEED.turn, dt);
    if (gaze.held >= FOLLOW.body) p.body.to(aim.turn, SPEED.body, dt);
    if (gaze.held >= FOLLOW.chair) p.chair.to(working ? 0 : aim.chair, SPEED.chair, dt);
    const { press, sway, dip } = this.petted;
    p.tilt.to((mood.tilt ?? 0) + press * sway * PET.tilt, SPEED.tilt, dt);
    p.nod.to(aim.nod + (mood.nod ?? 0) + press * (PET.nod + dip * PET.dip) + meltOf(this.calm) * PET.sink, SPEED.nod, dt);
    p.lean.to(pose.lean + (mood.lean ?? 0), SPEED.lean, dt);
    p.lift.to(LIFTED.includes(gestures.current) ? pose.lean * 0.8 : 0, SPEED.lean, dt);
    p.curl.to(pose.curl ?? 0, SPEED.lean, dt);
    this.vrm.scene.rotation.y = this.front + p.chair.value;
    this.place.chair.rotation.y = p.chair.value;

    const breath = still ? 0 : Math.sin(clock * BREATH.speed);
    const drift = still ? 0 : Math.sin(clock * 0.43) * 0.6 + Math.sin(clock * 0.71 + 2) * 0.4;
    const beat = (name: Parameters<GesturePlayer['beat']>[0]) => (still ? 0 : gestures.beat(name));
    const [lean, turn, tilt, curl] = [p.lean.value, p.turn.value, p.tilt.value, p.curl.value];
    const nod = p.nod.value + curl; // 등을 말면 고개도 따라 떨어진다
    this.bone('spine', lean, p.body.value * 0.28);
    this.bone('chest', curl * 0.45 - breath * BREATH.chest, 0, tilt * 0.2);
    this.bone('rightShoulder', 0, 0, -breath * BREATH.shoulder);
    this.bone('leftShoulder', 0, 0, breath * BREATH.shoulder);
    this.bone('neck', nod * 0.4 - p.lift.value + breath * BREATH.chest + beat('nod'), turn * 0.35 + beat('shake'), tilt * 0.4);
    this.bone('head', nod * 0.6 + drift * DRIFT.nod, turn * 0.5 + drift * DRIFT.turn, tilt * 0.7);

    // 사람 모션: 몸짓에 정해진 것이 먼저이고, 없으면 말할 때의 고갯짓을 쓴다
    const clip = pose.clip ?? (this.talking && !working && gestures.current === 'none' ? TALK_CLIP : null);
    const at = clip ? clip.from + (pose.clip ? gestures.machine.time : this.activity.time) : 0;
    CORE.forEach((name, i) => {
      const move = clip && !still ? this.motions.change(clip.name, name, at, clip.from, Boolean(clip.loop)) : null;
      const q = this.core[i].to(new THREE.Quaternion().slerp(move ?? new THREE.Quaternion(), clip?.head ?? 0), SPEED.clip, dt);
      this.vrm.humanoid.getNormalizedBoneNode(name)?.quaternion.multiply(q);
    });

    this.vrm.scene.updateWorldMatrix(true, true);
    for (const arm of ARMS) {
      const own = clip?.arms.includes(arm) ? clip : null;
      const from = own?.mirror ? (arm === 'right' ? 'left' : 'right') : arm;
      const read = (name: string) => {
        const q = own && this.motions.sample(own.name, `${from}${name}` as VRMHumanBoneName, at, Boolean(own.loop));
        return q && own.mirror ? q.set(q.x, -q.y, -q.z, q.w) : q;
      };
      // 먼저 사람 모션을 얹고, 그 위에서 손이 갈 곳으로 팔을 푼다
      const speed = own ? SPEED.clip : SPEED.arm;
      PARTS.forEach((part, i) => {
        const q = this.arms[arm][i].to(read(part) ?? this.motions.sample('idle', `${arm}${part}`, 0) ?? this.arms[arm][i].value, speed, dt);
        this.vrm.humanoid.getNormalizedBoneNode(`${arm}${part}`)?.quaternion.copy(q);
      });
      const rig = this.rigs[arm];
      const led = this.led[arm].to(own ? 0 : 1, SPEED.arm, dt);
      const reach = this.follow(arm, this.locate(pose[arm]), dt);
      const seat = this.place.seat.getWorldQuaternion(new THREE.Quaternion());
      reach.wrist.add(new THREE.Vector3(typist.reach[arm].value, 0, 0).applyQuaternion(seat));
      if (pose.pulse) {
        const open = pose.pulse.size * (0.5 - 0.5 * Math.cos(gestures.machine.time * pose.pulse.speed));
        reach.wrist.addScaledVector(reach.palm.clone().normalize(), -open);
      }
      rig.reach(reach, THREE.MathUtils.clamp(led, 0, 1));
      if (clip && clip.arms.length === 2) this.keepApart(rig, arm, 1 - led);
      this.keepAbove(rig);

      const grip = this.grip(arm, pose);
      DIGITS.forEach((name, k) => {
        const q = this.fingers[arm][k].to((own?.fingers !== false && read(name)) || grip[k], speed, dt);
        this.vrm.humanoid.getNormalizedBoneNode(`${arm}${name}` as VRMHumanBoneName)?.quaternion.copy(q);
      });
      rig.hand.updateMatrixWorld(true);
      const landed = this.landed[arm].to(pose[arm].touch && !own ? 1 : 0, SPEED.arm, dt);
      this.hands[arm].touch((tip) => {
        const p = this.place.seat.worldToLocal(tip.clone());
        return tip.y - p.y + groundAt(p.x, p.z);
      }, (finger) => typist.press(arm, finger) * TOUCH.lift, THREE.MathUtils.clamp(landed, 0, 1), dt);
    }
    for (const leg of ARMS) {
      this.bone(`${leg}UpperLeg`, -1.5);
      this.bone(`${leg}LowerLeg`, 1.5);
    }
  }

  private moveFace(dt: number, working: boolean) {
    const { gaze, face, place } = this;
    const mood = EMOTIONS[this.emotion];
    this.eye.position.lerp(this.target() ?? place.camera.position, 1 - Math.exp(-dt * FOLLOW.eye));

    this.blink.update(dt);
    const speed = this.emotion === 'surprised' ? FADE.startle : FADE.face;
    const caught = gaze.machine.is('caught');
    const { press, comfort } = this.petted;
    this.calm = press ? approach(this.calm, comfort, FADE.face, dt) : Math.max(0, this.calm - PET.fade * dt);
    // 쓰다듬어 주면 눈을 감고 웃는다. 무언가 말하는 동안에는 그 표정이 먼저다
    const melt = working || caught || this.emotion !== 'neutral' ? 0 : meltOf(this.calm);
    for (const key of FACE_KEYS) face[key] = approach(face[key], caught ? (key === 'soft' ? 0.8 : 0) : working ? 0 : Math.max(mood.face[key] ?? 0, key === 'soft' ? melt * PET.smile : 0), speed, dt);
    face.blink = approach(face.blink, working ? 0 : Math.max(mood.face.blink ?? 0, melt * PET.eyes), FADE.sleepy, dt);
    const lids = this.blink.is('shut') ? Math.sin(Math.PI * Math.min(1, this.blink.time / BLINK.shut)) ** 0.5 : 0;
    // 웃는 눈과 깜빡임이 겹치면 눈이 깨져 보인다
    this.setFace({ ...face, blink: face.happy > 0.5 ? 0 : Math.max(face.blink, lids) });

    const open = this.talking ? TALK.open + TALK.swing * Math.abs(Math.sin(this.clock * 13) * Math.sin(this.clock * 5.3)) : 0;
    this.mouth = approach(this.mouth, open, FADE.mouth, dt);
    this.vrm.expressionManager?.setValue('aa', this.mouth);
    this.blush = approach(this.blush, working ? 0 : Math.max(mood.blush ?? 0, press * PET.blush + this.calm * PET.glow), FADE.blush, dt);
    this.setBlush(this.blush);
  }

  private target() {
    const { at } = this.gaze.look;
    if (!at) return null;
    const scan = this.gaze.current === 'work' ? this.typist.scan : 0;
    return this.place.seat.localToWorld(new THREE.Vector3(at[0] + scan, at[1], at[2]));
  }
}

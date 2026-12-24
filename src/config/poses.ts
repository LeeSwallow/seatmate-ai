// 하린의 자세, 몸짓, 시선. 움직임을 다듬을 때는 이 파일과 motion.ts만 고친다.
import type { Gesture } from '../../shared/rules.ts';

export type Arm = 'right' | 'left';
export const ARMS: Arm[] = ['right', 'left'];
export const FINGERS = ['Index', 'Middle', 'Ring', 'Little'] as const;
export type Finger = (typeof FINGERS)[number];

type Vec = [number, number, number];
// 손이 갈 곳. 팔의 나머지 관절은 src/character/arm.ts가 푼다
//   space: 'desk'는 자리 기준(의자가 돌면 절반쯤 따라 돈다), 'body'는 몸 기준, 'head'는 머리 기준. 앞은 +z, 하린의 왼쪽이 +x
//   wrist: 손목 위치(미터), point: 손가락이 뻗는 방향, palm: 손바닥이 보는 방향, pole: 팔꿈치가 향하는 방향
//   touch: 손끝을 책상이나 글쇠에 댄다
export type Hand = { space: 'desk' | 'body' | 'head'; wrist: Vec; point: Vec; palm: Vec; pole: Vec; touch?: boolean };
// 사람이 움직인 기록(public/motions.json)에서 쓸 부분. arms에 적은 팔은 손이 갈 곳 대신 기록을 따라 한다
//   head: 고개와 몸통의 움직임을 얼마나 섞을지, mirror: 반대쪽 팔의 기록을 쓴다, fingers: false면 손가락은 따라 하지 않는다
export type Clip = { name: string; arms: Arm[]; from: number; loop?: boolean; head: number; mirror?: boolean; fingers?: false };
// hand: 손 모양, lean: 몸 기울기, zoom: 카메라 접근(0~1), time: 이어지는 시간(초)
// pulse: 두 손을 벌렸다 모으는 움직임(미터, 빠르기)
// curl: 등을 말고 고개를 떨구는 만큼. 몸을 숙이기만 하면(lean) 허리만 꺾여 인형처럼 보인다
export type Pose = Record<Arm, Hand> & { hand: HandShape; pulse?: { size: number; speed: number }; lean: number; curl?: number; zoom: number; time?: number; clip?: Clip };

// 손가락마다 [첫 마디, 가운데 마디, 끝마디를 굽히는 각도, 엄지 쪽으로 벌리는 각도]. 엄지는 [검지 쪽으로 모으기, 굽히기, 손 옆에 눕히기]
// 눕히기가 0이면 서 있는 사람의 엄지(손바닥 앞으로 나온다), 1이면 손바닥과 나란히 편 엄지다. 바닥에 얹은 손은 1에 가까워야 쥔 손처럼 보이지 않는다
export type Grip = Record<Finger, [number, number, number, number]> & { thumb: [number, number, number?] };
export const HANDS = {
  rest: { Index: [0.04, 0.16, 0.1, -0.03], Middle: [0.06, 0.2, 0.12, 0], Ring: [0.09, 0.25, 0.14, 0.03], Little: [0.12, 0.28, 0.15, 0.05], thumb: [0.5, 0.08, 0.9] },
  keys: { Index: [0.24, 0.5, 0.26, 0], Middle: [0.26, 0.6, 0.3, 0], Ring: [0.26, 0.58, 0.3, 0.01], Little: [0.24, 0.42, 0.24, 0], thumb: [0.3, 0.12, 0.9] },
  open: { Index: [-0.02, 0.06, 0.04, 0.1], Middle: [0, 0.05, 0.04, 0.01], Ring: [0, 0.07, 0.04, -0.08], Little: [0.02, 0.1, 0.05, -0.2], thumb: [0.05, 0, 0.7] },
  soft: { Index: [0.1, 0.22, 0.12, 0.06], Middle: [0.2, 0.34, 0.2, 0.01], Ring: [0.28, 0.42, 0.24, -0.04], Little: [0.32, 0.46, 0.24, -0.1], thumb: [0.2, 0.1, 0.5] },
  flat: { Index: [0.04, 0.1, 0.06, 0.02], Middle: [0.04, 0.1, 0.06, 0], Ring: [0.05, 0.12, 0.06, -0.02], Little: [0.07, 0.14, 0.08, -0.06], thumb: [0.4, 0.05] },
  cover: { Index: [0.12, 0.3, 0.16, 0.02], Middle: [0.14, 0.32, 0.18, 0], Ring: [0.18, 0.36, 0.2, -0.02], Little: [0.22, 0.4, 0.2, -0.05], thumb: [0.35, 0.2] },
  cheek: { Index: [0.3, 0.6, 0.3, 0.02], Middle: [0.5, 0.8, 0.4, 0], Ring: [0.65, 0.95, 0.45, -0.02], Little: [0.75, 1, 0.45, -0.05], thumb: [0.2, 0.1] },
} satisfies Record<string, Grip>;
export type HandShape = keyof typeof HANDS;

const flip = ([x, y, z]: Vec): Vec => [-x, y, z];
const mirror = (h: Hand): Hand => ({ space: h.space, wrist: flip(h.wrist), point: flip(h.point), palm: flip(h.palm), pole: flip(h.pole), touch: h.touch });

// 왼손은 책상에 내려놓고 오른손을 그 위에 포갠다. 두 손을 나란히 짚으면 힘을 주고 있는 것처럼 보인다
// 몸짓은 주로 오른손이 하므로, 오른손이 떠나도 왼손은 그대로 책상에 남는다
const restRight: Hand = { space: 'desk', wrist: [-0.098, 0.795, 0.205], point: [0.94, -0.07, 0.34], palm: [-0.06, -1, 0.04], pole: [-0.7, -1, -0.2] };
const restLeft: Hand = { space: 'desk', wrist: [0.085, 0.762, 0.205], point: [-0.9, -0.02, 0.42], palm: [-0.04, -1, 0], pole: [0.7, -1, -0.2], touch: true };
const onKeys: Hand = { space: 'desk', wrist: [-0.085, 0.797, 0.325], point: [0.2, -0.04, 1], palm: [0.08, -1, -0.05], pole: [-0.5, -1, -0.15], touch: true };
const onMouse: Hand = { space: 'desk', wrist: [-0.262, 0.792, 0.325], point: [-0.02, -0.06, 1], palm: [0.1, -1, 0], pole: [-0.7, -1, -0.15], touch: true };
const onMouth: Hand = { space: 'head', wrist: [-0.066, -0.062, 0.12], point: [0.9, 0.45, -0.12], palm: [0.1, 0, -1], pole: [-0.35, -1, 0.1] };
const onCheek: Hand = { space: 'head', wrist: [-0.05, -0.085, 0.11], point: [-0.25, 1, -0.35], palm: [0.7, 0.3, -0.8], pole: [-0.25, -1, 0.9] };
const onEyes: Hand = { space: 'head', wrist: [-0.06, -0.05, 0.125], point: [0.26, 0.96, -0.1], palm: [0.12, 0, -1], pole: [-0.4, -1, 0.15] };
const together: Hand = { space: 'body', wrist: [-0.04, 0.88, 0.235], point: [-0.02, 0.72, 0.7], palm: [1, -0.05, 0], pole: [-1, -0.8, 0] };
const overHead: Hand = { space: 'body', wrist: [-0.23, 1.4, -0.06], point: [0.3, 1, 0], palm: [0.2, 0, 1], pole: [-1, 0, -0.5] };

export const REST: Pose = { right: restRight, left: restLeft, hand: 'rest', lean: 0, zoom: 0 };
export const TYPING: Pose = { right: onKeys, left: mirror(onKeys), hand: 'keys', lean: 0.05, zoom: 0 };
export const BROWSING: Pose = { ...TYPING, right: onMouse }; // 화면을 읽는 동안 오른손은 마우스를 잡는다
export const GESTURES: Record<Gesture, Pose & { label: string }> = {
  none: { ...REST, label: '없음' },
  wave: { ...REST, hand: 'open', time: 3.3, label: '손 흔들기', clip: { name: 'greeting', arms: ['right'], from: 0.9, head: 0.5, fingers: false } },
  chin_rest: { ...REST, right: onCheek, hand: 'cheek', lean: 0.4, zoom: 0.25, time: 9, label: '턱 괴기' },
  giggle: { ...REST, right: onMouth, hand: 'cover', lean: 0.1, time: 3, label: '입 가리고 웃기' },
  lean_in: { ...REST, lean: 0.24, zoom: 0.5, time: 6, label: '몸 기울이기' },
  stretch: { ...REST, hand: 'open', right: overHead, left: mirror(overHead), lean: -0.08, time: 3, label: '기지개' },
  slump: { ...REST, lean: 0.34, curl: 0.2, time: 4.5, label: '축 늘어지기' },
  hide_face: { ...REST, hand: 'cover', right: onEyes, left: mirror(onEyes), lean: 0.12, time: 3.5, label: '얼굴 가리기' },
  nod: { ...REST, time: 1.1, label: '끄덕이기' },
  shake: { ...REST, hand: 'open', time: 2.5, label: '손사래', clip: { name: 'reject', arms: ['right', 'left'], from: 0.4, head: 0, fingers: false } },
  scratch: { ...REST, time: 2.3, label: '머리 긁적이기', clip: { name: 'confused', arms: ['right'], from: 0, head: 0.5 } },
  clap: { ...REST, hand: 'flat', right: together, left: mirror(together), pulse: { size: 0.06, speed: 15 }, time: 2.4, label: '박수', clip: { name: 'clap', arms: [], from: 0, loop: true, head: 0.5 } },
  thumbs_up: { ...REST, time: 2, label: '엄지 척', right: { space: 'body', wrist: [-0.2, 0.9, 0.27], point: [0.3, 0.12, 1], palm: [1, 0, -0.3], pole: [-0.5, -1, 0] }, clip: { name: 'yes', arms: [], from: 0.2, head: 0.6 } },
};
// 손가락 모양을 빌려 올 기록. 여기에 없으면 편히 편 손(idle)을 쓴다
export const GRIPS: Partial<Record<Gesture, { name: string; arm: Arm; time: number }>> = { thumbs_up: { name: 'yes', arm: 'left', time: 0.9 } };
// 말할 때는 고개만 조금 움직인다. 손은 뜻이 있을 때만 쓴다
export const TALK_CLIP: Clip = { name: 'talk', arms: [], from: 0, loop: true, head: 0.5 };
// 손짓을 잇달아 하면 산만하다. 여기 적은 몸짓은 앞선 손짓에서 이만큼(초) 지나야 나온다
export const HAND_REST = { gestures: ['chin_rest', 'giggle', 'stretch', 'scratch', 'clap', 'thumbs_up'] as Gesture[], gap: 60 };
// 되풀이하는 움직임: 빠르기와 크기
export const BEATS = { nod: { speed: 11, size: 0.09 }, shake: { speed: 11, size: 0.13 } };
export const LIFTED: Gesture[] = ['chin_rest', 'lean_in']; // 몸을 숙여도 고개는 드는 몸짓

// 시선: 보는 곳(자리 기준. null은 나), 고개와 의자를 돌리는 정도
export type Look = 'user' | 'work' | 'keys' | 'tasks' | 'away' | 'window';
export const LOOKS: Record<Look, { label: string; at: [number, number, number] | null; turn: number; nod: number; chair: number }> = {
  user: { label: '나', at: null, turn: -0.68, nod: 0, chair: -0.55 },
  work: { label: '하린 모니터', at: [0, 0.99, 0.69], turn: 0, nod: 0.1, chair: 0 },
  keys: { label: '키보드', at: [0, 0.76, 0.43], turn: 0, nod: 0.36, chair: 0 },
  tasks: { label: '내 할 일', at: [-0.5, 1.1, 1.8], turn: -0.15, nod: 0, chair: -0.3 },
  away: { label: '피하기', at: [-0.2, 0.8, 1.3], turn: -0.2, nod: 0.1, chair: -0.45 },
  window: { label: '창밖', at: [2.2, 1.6, 0.7], turn: 0.75, nod: -0.06, chair: 0.15 },
};

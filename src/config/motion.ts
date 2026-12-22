// 빠르기와 시간. 단위는 초이고, SPEED는 스프링의 빠르기(클수록 빨리 따라간다)다.
export const FRAME = 1 / 31; // 하루 종일 켜 두는 화면이라 초당 30장만 그린다

export const SPEED = { turn: 6.5, body: 4.5, chair: 3.2, tilt: 7, nod: 7, lean: 6, arm: 8, clip: 13, reach: 14 };
// 눈이 먼저, 고개가 다음, 몸이 마지막에 따라간다
export const FOLLOW = { head: 0.12, body: 0.25, chair: 0.35, eye: 28 };
// 표정이 바뀌는 빠르기. 놀랄 때만 빠르다
export const FADE = { face: 8, startle: 18, sleepy: 6, blush: 2.5, mouth: 20 };

export const GAZE = {
  meet: [3.5, 7.5], // 눈을 맞추는 시간. 계속 쳐다보면 부담스럽다
  drift: [0.6, 1.5], // 잠깐 딴 데를 보는 시간
  untilGlance: [180, 300], // 집중 중 힐끔 보기까지
  glance: 1.3,
  caught: 2.2, // 눈이 마주쳐 웃는 시간
} satisfies Record<string, number | [number, number]>;

export const BLINK = { open: [1.5, 5], shut: 0.16 } satisfies Record<string, number | [number, number]>;

// 타자: 몇 글자를 이어 치고, 잠깐 멈추고, 가끔 화면을 읽으며 생각한다
export const TYPE = {
  burst: [0.6, 1.9], gap: [0.25, 0.85], read: [2, 4.5], readChance: 0.2,
  key: [0.085, 0.185], press: 0.16, reach: 0.03, scan: 0.16,
  fingers: [0.4, 0.3, 0.2, 0.1], // 검지부터 새끼손가락까지 쓰는 비율
} satisfies Record<string, number | number[]>;

// 숨은 가슴과 어깨로만 쉰다. 허리부터 움직이면 온몸이 앞뒤로 흔들린다
export const BREATH = { speed: 1.5, chest: 0.006, shoulder: 0.012 };
export const DRIFT = { nod: 0.008, turn: 0.006 }; // 가만히 있을 때 고개의 아주 작은 움직임
export const DESK_REST = { wrist: 0.016, tip: 0.008, edge: [0.03, 0.11] as [number, number] }; // 바닥에서 이만큼은 떠 있어야 손이 파묻히지 않는다
// 손끝 대기. range: 더 굽히거나 펴는 각도, follow: 가운데 마디가 따라 굽는 비율, tip: 끝마디의 길이, skin: 손끝의 두께
export const TOUCH = { range: [-0.6, 0.9] as [number, number], follow: 0.45, tip: 0.8, skin: 0.006, speed: 30, lift: 0.013 };
export const APART = 0.075; // 사람 모션을 따라 할 때 두 손이 몸 한가운데에서 떨어져 있는 거리. 체형이 달라 손이 겹치는 것을 막는다
// 쓰다듬기. nod, tilt: 손을 얹으면 숙이고 손 쪽으로 기울이는 고개, stroke: 한 번 쓰는 길이(화면 짧은 쪽의 비율),
// strokes: 이만큼 쓸어야 쓰다듬은 것이다, reach: 손이 머리 가운데에서 이만큼 가면 고개가 끝까지 기운다(화면 높이의 비율)
export const PET = { nod: 0.1, tilt: 0.16, blush: 0.4, stroke: 0.03, strokes: 3, reach: 0.07 };
export const TALK = { open: 0.2, swing: 0.35 };

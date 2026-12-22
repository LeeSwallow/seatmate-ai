// 카메라 효과와 책상 반사의 세기. 화면 느낌을 다듬을 때는 이 파일만 고친다.
export const FILM = {
  taps: 44, // 흐림을 만드는 점의 수
  radius: 0.017, // 가장 흐린 곳의 크기(화면 높이 기준)
  focus: { start: 1.35, range: 4.5 }, // 초점 거리의 몇 배부터, 몇 미터에 걸쳐 흐려지는가
  bloom: { levels: 5, floor: 0.95, day: 0.05, night: 0.15 },
  grade: { saturation: 1.08, contrast: 0.3, vignette: { day: 0.3, night: 0.5 }, grain: 0.012 },
};
// 느릴 때 줄이는 순서. pixels: 화면 배율의 한계, gloss: 책상 반사를 몇 장면마다 그리는가(0이면 그대로 둔다)
// slow, easy: 느리거나 여유롭다고 보는 간격(초), down, up: 그만큼 이어지면 바꾼다(초), away: 이보다 길면 세지 않는다
export const PACE = {
  levels: [{ pixels: 1.5, gloss: 2 }, { pixels: 1.2, gloss: 3 }, { pixels: 1, gloss: 6 }, { pixels: 0.8, gloss: 0 }],
  slow: 1 / 24, easy: 1 / 45, down: 4, up: 45, away: 1,
};
// 배경 흐림. 창밖을 보는 구도에서는 흐리지 않는다
export const BLUR = { seat: 1, front: 1, close: 1, eyes: 1, profile: 1, wide: 0.85, desk: 0.8, window: 0, low: 1, monitor: 0.4 };

// 물건에 비치는 방의 밝기. rest: 다시 그리기까지 쉬는 시간(초)
export const AMBIENCE = { strength: 0.42, walls: 0.5, window: 2.2, lamp: 5, rest: 0.4 };

export const GLOSS = { width: 900, strength: 0.85, flat: 0.05, graze: 0.75, blur: 2.2 };

// 창가에 건 작은 전구. 스탠드와 함께 켜진다
export const BULBS = { top: 1.74, sag: 0.12, perPane: 6, size: 0.0105, glow: 7, warm: '#ffb877', power: 0.55 };
export const CITY_GLOW = 5; // 밤에 건물 불빛이 동그랗게 번지는 밝기

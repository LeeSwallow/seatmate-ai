// 하린의 책상에서 손이 닿는 물건들. 그리는 크기와 손끝이 닿는 높이를 여기 한 곳에서 정한다.
// 좌표는 자리 기준(미터). 앞이 +z, 하린의 오른쪽이 -x다
export const DESK = 0.745; // 책상 윗면
export const KEYBOARD = { x: 0, z: 0.44, width: 0.36, depth: 0.125, height: 0.0195 }; // height는 글쇠 윗면
export const MOUSE = { x: -0.265, z: 0.42, width: 0.06, depth: 0.104, height: 0.032 };
export const HER_MONITOR = { x: 0, y: 1.02, z: 0.7, width: 0.5, height: 0.3125 };

// 손끝이 닿는 면. edge: 가장자리에서 높이가 바뀌는 폭, round: 마우스처럼 둥근 것
export const SURFACES = [
  { ...KEYBOARD, edge: 0.012, round: false },
  { ...MOUSE, edge: 0, round: true },
];
// 그 자리에서 손이 올라설 바닥의 높이
export function groundAt(x: number, z: number): number {
  let top = 0;
  for (const s of SURFACES) {
    const [u, v] = [Math.abs(x - s.x) / (s.width / 2), Math.abs(z - s.z) / (s.depth / 2)];
    if (s.round) top = Math.max(top, s.height * Math.sqrt(Math.max(0, 1 - u * u - v * v)));
    else {
      const out = Math.max((u - 1) * (s.width / 2), (v - 1) * (s.depth / 2), 0);
      top = Math.max(top, s.height * Math.max(0, 1 - out / s.edge));
    }
  }
  return DESK + top;
}

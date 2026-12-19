// 대학교 세미나실에만 있는 물건: 합판 의자, 강의 책상의 색, 백팩, 교탁, 방열기, 벽시계. 칠판은 props.ts에 있다.
import * as THREE from 'three';
import { at, box, draw, group, lathe, mesh, outline, paint, PALETTE, plain, tube, type DeskColors } from '../props.ts';

const PLY = '#dcb586';
const STEEL = '#aeb5c0';
const steel = { rough: 0.35, metal: 0.35 };
const varnish = { rough: 0.42 };

export const LECTURE_DESK: DeskColors = { top: '#d9bd8f', panel: '#d5d9df', leg: STEEL };
export const SASH = '#c8cdd5'; // 알루미늄 창틀

type Spot = [x: number, y: number, z: number];
const pipe = (points: Spot[], radius = 0.011) =>
  mesh(new THREE.TubeGeometry(new THREE.CatmullRomCurve3(points.map((p) => new THREE.Vector3(...p)), false, 'catmullrom', 0.12), 64, radius, 12), STEEL, steel);

// 몸에 맞게 휜 합판
function ply(width: number, height: number, bend: (x: number, y: number) => number) {
  const [w, h, r] = [width / 2, height / 2, Math.min(width, height) * 0.22];
  const face = new THREE.Shape();
  face.moveTo(-w + r, -h).lineTo(w - r, -h).quadraticCurveTo(w, -h, w, -h + r).lineTo(w, h - r).quadraticCurveTo(w, h, w - r, h).lineTo(-w + r, h).quadraticCurveTo(-w, h, -w, h - r).lineTo(-w, -h + r).quadraticCurveTo(-w, -h, -w + r, -h);
  // 잘게 나눈 판을 모양대로 오려 휘게 한다
  const [columns, rows, thick] = [28, 16, 0.011];
  const points: number[] = [];
  const index: number[] = [];
  const edge = (x: number, y: number) => {
    const over = Math.abs(y) - (h - r);
    const limit = over <= 0 ? w : w - r + Math.sqrt(Math.max(0, r * r - over * over));
    return THREE.MathUtils.clamp(x, -1, 1) * limit;
  };
  for (const side of [1, -1])
    for (let j = 0; j <= rows; j++)
      for (let i = 0; i <= columns; i++) {
        const y = (j / rows - 0.5) * height;
        const x = edge((i / columns - 0.5) * 2, y);
        points.push(x, y, bend(x, y) + (side * thick) / 2);
      }
  const layer = (columns + 1) * (rows + 1);
  for (let j = 0; j < rows; j++)
    for (let i = 0; i < columns; i++) {
      const a = j * (columns + 1) + i;
      const [b, c, d] = [a + 1, a + columns + 1, a + columns + 2];
      index.push(a, b, d, a, d, c, a + layer, d + layer, b + layer, a + layer, c + layer, d + layer);
    }
  const rim = (a: number, b: number) => index.push(a, a + layer, b + layer, a, b + layer, b);
  for (let i = 0; i < columns; i++) {
    rim(i + 1, i);
    rim(rows * (columns + 1) + i, rows * (columns + 1) + i + 1);
  }
  for (let j = 0; j < rows; j++) {
    rim(j * (columns + 1), (j + 1) * (columns + 1));
    rim((j + 1) * (columns + 1) + columns, j * (columns + 1) + columns);
  }
  const solid = new THREE.BufferGeometry().setAttribute('position', new THREE.Float32BufferAttribute(points, 3)).setIndex(index);
  solid.computeVertexNormals();
  return mesh(solid, PLY, { ...varnish, double: true });
}

// 강의실 의자. 철제 파이프에 휜 합판을 얹었다. 앞은 +z
export function classChair() {
  const back = at(ply(0.4, 0.25, (x) => x * x * 0.9), 0, 0.79, -0.235, -0.14);
  const seat = at(ply(0.41, 0.4, (x, y) => x * x * 0.22 - Math.max(0, -y - 0.12) ** 2 * 1.6), 0, 0.446, -0.02, -Math.PI / 2);
  const side = (s: number) => [
    pipe([[s * 0.17, 0.89, -0.262], [s * 0.18, 0.62, -0.235], [s * 0.185, 0.44, -0.2], [s * 0.2, 0.012, -0.27]]),
    pipe([[s * 0.185, 0.425, -0.2], [s * 0.185, 0.425, 0.12], [s * 0.19, 0.38, 0.165], [s * 0.205, 0.012, 0.2]]),
    at(tube(0.015, 0.016, 0.024, '#5a5f6b', { rough: 0.7 }), s * 0.2, 0.012, -0.27),
    at(tube(0.015, 0.016, 0.024, '#5a5f6b', { rough: 0.7 }), s * 0.205, 0.012, 0.2),
    ...[0.83, 0.74].map((y) => plain(at(tube(0.007, 0.007, 0.004, STEEL, steel), s * 0.165, y, -0.2 - (y - 0.79) * 0.14, Math.PI / 2 - 0.14))),
  ];
  return outline(group(back, seat, ...side(1), ...side(-1), pipe([[-0.2, 0.2, -0.238], [0, 0.2, -0.238], [0.2, 0.2, -0.238]], 0.008)), 0.0013);
}

// 책상에 올려 둔 백팩. 앞은 +z
export function backpack(color = '#3d5378') {
  const cloth = { rough: 0.9 };
  const dark = new THREE.Color(color).lerp(new THREE.Color('#1d2233'), 0.35).getStyle();
  const strap = (s: number) => mesh(new THREE.TubeGeometry(new THREE.CatmullRomCurve3([[s * 0.06, 0.37, -0.075], [s * 0.085, 0.3, -0.13], [s * 0.1, 0.14, -0.125], [s * 0.11, 0.04, -0.07]].map((p) => new THREE.Vector3(...(p as Spot)))), 32, 0.011, 10), dark, cloth);
  return outline(group(
    at(box(0.3, 0.4, 0.16, color, 0.07, cloth), 0, 0.2, 0),
    at(box(0.235, 0.2, 0.06, color, 0.03, cloth), 0, 0.125, 0.085),
    plain(at(box(0.2, 0.006, 0.004, PALETTE.cream, 0.002), 0, 0.19, 0.1145)),
    plain(at(box(0.05, 0.034, 0.004, '#b98a5c', 0.002), 0, 0.3, 0.08)),
    at(mesh(new THREE.TorusGeometry(0.035, 0.007, 10, 24, Math.PI), dark, cloth), 0, 0.392, -0.02),
    strap(1), strap(-1),
    at(mesh(new THREE.SphereGeometry(0.016, 20, 14), PALETTE.coral, { rough: 0.5 }), 0.085, 0.145, 0.125), // 지퍼에 단 방울
  ), 0.0012);
}

// 칠판 앞의 교탁. 앞은 +z(학생 쪽)
export function lectern() {
  const wood = { rough: 0.5 };
  return outline(group(
    at(box(0.72, 0.9, 0.42, PLY, 0.01, wood), 0, 0.49, 0),
    at(box(0.62, 0.66, 0.012, '#e7c79c', 0.006, wood), 0, 0.52, 0.212),
    at(box(0.8, 0.035, 0.52, '#c99d6c', 0.01, wood), 0, 0.965, 0, -0.1),
    at(box(0.74, 0.05, 0.44, '#8f7358', 0.006, wood), 0, 0.025, 0),
  ), 0.0016);
}

// 창 아래 방열기
export function radiator(width: number, height = 0.56) {
  const enamel = { rough: 0.4 };
  const fins = Math.round(width / 0.062);
  const body = new THREE.InstancedMesh(box(0.05, height, 0.1, '#f2f3f1', 0.022, enamel).geometry, paint('#f2f3f1', enamel), fins);
  for (let i = 0; i < fins; i++) body.setMatrixAt(i, new THREE.Matrix4().makeTranslation((i - (fins - 1) / 2) * 0.062, 0.12 + height / 2, 0));
  const rail = (y: number) => at(tube(0.018, 0.018, width + 0.08, '#e3e5e4', enamel), 0, y, 0, 0, 0, Math.PI / 2);
  return group(body, outline(group(rail(0.17), rail(0.07 + height), at(tube(0.012, 0.012, 0.16, STEEL, steel), width / 2 + 0.03, 0.08, 0), at(lathe([[0, 0], [0.022, 0], [0.026, 0.02], [0.02, 0.044], [0, 0.046]], PALETTE.coral, enamel), width / 2 + 0.03, 0.17, 0))));
}

// 벽시계. 화면의 시각과 맞춘다
export function clock(hour: number) {
  const face = draw(512, 512, (g) => {
    g.fillStyle = '#fffdf8';
    g.fillRect(0, 0, 512, 512);
    g.translate(256, 256);
    g.strokeStyle = g.fillStyle = '#3a4050';
    g.lineCap = 'round';
    for (let i = 0; i < 60; i++) {
      g.save();
      g.rotate((i / 60) * Math.PI * 2);
      g.fillRect(i % 5 ? -2 : -5, -228, i % 5 ? 4 : 10, i % 5 ? 14 : 34);
      g.restore();
    }
    for (const [turn, length, width] of [[hour / 12, 118, 18], [hour % 1, 178, 11]]) {
      g.lineWidth = width;
      g.beginPath();
      g.moveTo(0, 0);
      g.lineTo(Math.sin(turn * Math.PI * 2) * length, -Math.cos(turn * Math.PI * 2) * length);
      g.stroke();
    }
  });
  const rim = at(tube(0.17, 0.17, 0.035, '#f7f7f5', { rough: 0.4 }), 0, 0, 0, Math.PI / 2);
  return outline(group(rim, plain(at(new THREE.Mesh(new THREE.CircleGeometry(0.155, 48), paint('#ffffff', { map: face, rough: 0.4 })), 0, 0, 0.0185))), 0.0016);
}

import * as THREE from 'three';
import { RoundedBoxGeometry } from 'three/addons/geometries/RoundedBoxGeometry.js';
import { KEYBOARD, MOUSE } from './config/desk.ts';

// 책상 위 물건들. 모두 코드로 만들며, 캐릭터와 같은 얇은 외곽선과 같은 색상표를 쓴다.
// 원점은 물건이 놓이는 바닥이고, 앞은 +z다.
export const PALETTE = {
  wall: '#f1efec', trim: '#fbfaf8', floor: '#b79c84', desk: '#d2aa7e', deskEdge: '#a87c54', metal: '#b9bec9',
  ink: '#39405a', teal: '#3f7477', coral: '#e2836f', mustard: '#e0b252', cream: '#fbf3e4', leaf: '#5f8f62',
};

export type Look = { rough?: number; metal?: number; map?: THREE.Texture; double?: boolean };
export const paint = (color: string, { rough = 0.75, metal = 0, map, double }: Look = {}) =>
  new THREE.MeshStandardMaterial({ color, roughness: rough, metalness: metal, map: map ?? null, side: double ? THREE.DoubleSide : THREE.FrontSide });
export const mesh = (geometry: THREE.BufferGeometry, color: string, look?: Look) => new THREE.Mesh(geometry, paint(color, look));
export const box = (w: number, h: number, d: number, color: string, round = 0.004, look?: Look) =>
  mesh(new RoundedBoxGeometry(w, h, d, 3, Math.min(round, w / 2.01, h / 2.01, d / 2.01)), color, look);
export const tube = (top: number, bottom: number, h: number, color: string, look?: Look) => mesh(new THREE.CylinderGeometry(top, bottom, h, 36), color, look);
// 물레로 빚듯 옆모습을 돌려 만든다. [반지름, 높이]
export const lathe = (profile: [number, number][], color: string, look?: Look) =>
  mesh(new THREE.LatheGeometry(profile.map(([r, y]) => new THREE.Vector2(r, y)), 48), color, look);
export const at = <T extends THREE.Object3D>(o: T, x: number, y: number, z: number, rx = 0, ry = 0, rz = 0): T => {
  o.position.set(x, y, z);
  o.rotation.set(rx, ry, rz);
  return o;
};
export const group = (...parts: THREE.Object3D[]) => (parts.length ? new THREE.Group().add(...parts) : new THREE.Group());

export function draw(width: number, height: number, paintOn: (g: CanvasRenderingContext2D) => void) {
  const canvas = Object.assign(document.createElement('canvas'), { width, height });
  paintOn(canvas.getContext('2d')!);
  const texture = new THREE.CanvasTexture(canvas);
  texture.colorSpace = THREE.SRGBColorSpace;
  texture.anisotropy = 8;
  return texture;
}

// 면을 바깥으로 조금 부풀린 어두운 껍질. 캐릭터의 외곽선과 같은 방식이다
export function outline(root: THREE.Object3D, width = 0.0011, color = '#4a3433') {
  const shell = new THREE.MeshBasicMaterial({ color, side: THREE.BackSide });
  shell.onBeforeCompile = (s) => {
    s.vertexShader = s.vertexShader.replace('#include <begin_vertex>', `vec3 transformed = position + normalize(normal) * ${width.toFixed(5)};`);
  };
  const solids: THREE.Mesh[] = [];
  root.traverse((o) => {
    if (o instanceof THREE.Mesh && !(o instanceof THREE.InstancedMesh) && !o.userData.plain) solids.push(o);
  });
  for (const o of solids) o.add(Object.assign(new THREE.Mesh(o.userData.hull ?? o.geometry, shell), { userData: { shell: true } }));
  return root;
}
export const plain = <T extends THREE.Object3D>(o: T): T => {
  o.userData.plain = true;
  return o;
};

// ---------- 작은 물건 ----------
export function mug() {
  const cup = lathe([[0, 0.003], [0.029, 0], [0.034, 0.004], [0.039, 0.03], [0.0405, 0.084], [0.0395, 0.088], [0.0375, 0.086], [0.0365, 0.03], [0.031, 0.009], [0, 0.008]], PALETTE.coral, { rough: 0.35 });
  const stripe = plain(at(mesh(new THREE.CylinderGeometry(0.0408, 0.0406, 0.007, 48, 1, true), PALETTE.cream, { rough: 0.35 }), 0, 0.066, 0));
  const coffee = plain(at(tube(0.0372, 0.0372, 0.001, '#5a3527', { rough: 0.15 }), 0, 0.074, 0));
  const bend = new THREE.CatmullRomCurve3([[0.037, 0.071], [0.058, 0.071], [0.066, 0.053], [0.06, 0.032], [0.037, 0.023]].map(([x, y]) => new THREE.Vector3(x, y, 0)));
  const handle = mesh(new THREE.TubeGeometry(bend, 32, 0.0052, 12), PALETTE.coral, { rough: 0.35 });
  const coaster = tube(0.052, 0.052, 0.004, '#b98a5c');
  return outline(group(at(coaster, 0, 0.002, 0), at(group(cup, stripe, coffee, handle), 0, 0.004, 0)));
}

// 글자로 읽히지 않는 제목 줄과 단순한 무늬
const covers = new Map<string, THREE.Texture>();
function coverArt(color: string) {
  const made = covers.get(color);
  if (made) return made;
  const art = draw(300, 420, (g) => {
    const light = new THREE.Color(color).lerp(new THREE.Color('#ffffff'), 0.28).getStyle();
    const dark = new THREE.Color(color).lerp(new THREE.Color('#2b2a3a'), 0.3).getStyle();
    g.fillStyle = color;
    g.fillRect(0, 0, 300, 420);
    g.strokeStyle = light;
    g.lineWidth = 3;
    g.strokeRect(16, 16, 268, 388);
    g.fillStyle = light;
    g.beginPath();
    g.arc(150, 250, 74, 0, 7);
    g.fill();
    g.fillStyle = color;
    g.beginPath();
    g.arc(178, 232, 62, 0, 7);
    g.fill();
    g.fillStyle = dark;
    for (const [x, y, w] of [[56, 62, 188], [86, 92, 128]]) g.fillRect(x, y, w, 15);
    g.fillRect(110, 368, 80, 9);
  });
  covers.set(color, art);
  return art;
}

function book(w: number, h: number, d: number, cover: string, ribbon?: string) {
  const parts: THREE.Object3D[] = [
    at(box(w, 0.0026, d, cover, 0.0012), 0, h - 0.0013, 0),
    at(box(w, 0.0026, d, cover, 0.0012), 0, 0.0013, 0),
    at(box(0.004, h, d, cover, 0.0018), -w / 2 + 0.002, h / 2, 0),
    plain(at(box(w - 0.008, h - 0.0052, d - 0.008, '#f4ead8', 0.0005), 0.0015, h / 2, 0)),
    plain(at(box(0.0008, h * 0.5, d * 0.34, PALETTE.cream, 0.0002), -w / 2 - 0.0003, h / 2, d * 0.12)),
    plain(at(new THREE.Mesh(new THREE.PlaneGeometry(w - 0.012, d - 0.012), paint('#ffffff', { map: coverArt(cover), rough: 0.6 })), 0.002, h + 0.0002, 0, -Math.PI / 2)),
  ];
  if (ribbon) parts.push(plain(at(box(0.005, 0.0006, 0.03, ribbon, 0.0002), 0.02, h * 0.5, d / 2 + 0.008, 0.3)));
  return group(...parts);
}

export function books() {
  return outline(group(
    at(book(0.17, 0.026, 0.235, PALETTE.teal), 0, 0, 0, 0, 0.12),
    at(book(0.16, 0.021, 0.22, PALETTE.cream, PALETTE.coral), 0.003, 0.0262, 0, 0, -0.07),
    at(book(0.148, 0.017, 0.205, PALETTE.mustard), 0.006, 0.0474, 0, 0, 0.2),
  ));
}

export function pens() {
  const cup = lathe([[0, 0.003], [0.033, 0], [0.036, 0.003], [0.036, 0.092], [0.0345, 0.094], [0.033, 0.092], [0.033, 0.006], [0, 0.006]], PALETTE.cream, { rough: 0.5 });
  const pencil = (color: string) => group(
    mesh(new THREE.CylinderGeometry(0.0037, 0.0037, 0.13, 6), color),
    at(mesh(new THREE.CylinderGeometry(0.0009, 0.0037, 0.013, 6), '#ecc99a'), 0, 0.0715, 0),
    plain(at(mesh(new THREE.ConeGeometry(0.001, 0.004, 6), '#3a3030'), 0, 0.0795, 0)),
  );
  const pen = group(
    tube(0.0042, 0.0042, 0.135, PALETTE.ink, { rough: 0.35 }),
    at(box(0.0022, 0.036, 0.0016, PALETTE.mustard, 0.0007, { rough: 0.3 }), 0, 0.046, 0.0052), // 아끼는 펜의 노란 클립
    at(tube(0.003, 0.003, 0.008, PALETTE.mustard, { rough: 0.3 }), 0, 0.071, 0),
  );
  const ruler = box(0.02, 0.15, 0.0016, '#dbe7e2', 0.0006);
  const stick = (o: THREE.Object3D, angle: number, tilt: number) => at(o, Math.cos(angle) * 0.018, 0.084, Math.sin(angle) * 0.018, Math.sin(angle) * tilt, 0, -Math.cos(angle) * tilt);
  return outline(group(cup, stick(pencil(PALETTE.coral), 0.4, 0.13), stick(pencil(PALETTE.teal), 2.5, 0.16), stick(pen, 4.2, 0.12), stick(ruler, 5.5, 0.08)), 0.0009);
}

// 펼쳐 둔 공책과 펜. 우리 자리에 놓인다
export function notebook() {
  const lines = draw(512, 700, (g) => {
    g.fillStyle = '#fffaf0';
    g.fillRect(0, 0, 512, 700);
    g.strokeStyle = '#d9cfbf';
    g.lineWidth = 2;
    for (let y = 70; y < 690; y += 36) {
      g.beginPath();
      g.moveTo(34, y);
      g.lineTo(478, y);
      g.stroke();
    }
    g.strokeStyle = '#59607a';
    g.lineWidth = 4;
    g.lineCap = 'round';
    for (let r = 0; r < 8; r++) {
      g.beginPath();
      const end = 210 + ((r * 137) % 230);
      for (let x = 46; x < end; x += 7) g[x === 46 ? 'moveTo' : 'lineTo'](x, 60 + r * 36 + Math.sin(x * 0.55 + r) * 6 - (x % 35 < 7 ? 7 : 0));
      g.stroke();
    }
  });
  const leaf = (side: number) => {
    const sheet = new THREE.PlaneGeometry(0.138, 0.19, 14, 1);
    const p = sheet.attributes.position;
    for (let i = 0; i < p.count; i++) {
      const t = (p.getX(i) * side + 0.069) / 0.138; // 가운데에서 바깥으로
      p.setZ(i, Math.sin(Math.min(1, t * 1.15) * Math.PI) * 0.007 + 0.004);
    }
    sheet.computeVertexNormals();
    return plain(at(mesh(sheet, '#ffffff', { map: lines, double: true }), side * 0.069, 0.004, 0, -Math.PI / 2));
  };
  const cover = box(0.286, 0.005, 0.2, PALETTE.teal, 0.002);
  const pen = at(group(tube(0.0042, 0.0042, 0.125, PALETTE.coral, { rough: 0.4 }), at(mesh(new THREE.ConeGeometry(0.0042, 0.013, 24), '#d8d2c8'), 0, 0.069, 0)), 0.07, 0.0165, 0.02, Math.PI / 2, 0, 0.5);
  return group(outline(group(at(cover, 0, 0.0025, 0))), leaf(-1), leaf(1), outline(group(pen), 0.0009));
}

// 음악 화면이 켜진 휴대폰
export function phone() {
  const page = draw(330, 710, (g) => {
    const sky = g.createLinearGradient(0, 0, 330, 710);
    for (const [at, color] of [[0, '#35406e'], [0.55, '#8a6f9f'], [1, '#f0a58c']] as const) sky.addColorStop(at, color);
    g.fillStyle = sky;
    g.fillRect(0, 0, 330, 710);
    // 앨범 그림: 창가에 뜬 달
    g.fillStyle = '#f7e7cf';
    g.beginPath();
    g.roundRect(45, 120, 240, 240, 22);
    g.fill();
    g.fillStyle = '#3f7477';
    g.beginPath();
    g.roundRect(63, 138, 204, 204, 12);
    g.fill();
    g.fillStyle = '#f3d38a';
    g.beginPath();
    g.arc(200, 200, 34, 0, 7);
    g.fill();
    g.fillStyle = '#2f5a60';
    g.beginPath();
    g.moveTo(63, 342);
    g.bezierCurveTo(120, 250, 170, 330, 267, 270);
    g.lineTo(267, 342);
    g.fill();
    g.fillStyle = 'rgba(255,255,255,.95)';
    g.fillRect(45, 400, 170, 17);
    g.fillStyle = 'rgba(255,255,255,.6)';
    g.fillRect(45, 430, 110, 12);
    g.fillRect(45, 486, 240, 6);
    g.fillStyle = '#fff';
    g.fillRect(45, 486, 96, 6);
    for (const [x, r] of [[95, 13], [165, 30], [235, 13]]) {
      g.beginPath();
      g.arc(x, 570, r, 0, 7);
      g.fill();
    }
  });
  const glass = new THREE.Mesh(new THREE.PlaneGeometry(0.066, 0.142), new THREE.MeshStandardMaterial({ color: '#14161d', emissive: '#ffffff', emissiveMap: page, emissiveIntensity: 0.6, roughness: 0.3 }));
  const lens = (z: number) => plain(at(tube(0.0052, 0.0052, 0.0016, '#2b2f3a', { rough: 0.2 }), 0.022, 0.0008, z));
  return outline(group(
    at(box(0.072, 0.0078, 0.148, '#e8ebf0', 0.0038, { rough: 0.28, metal: 0.2 }), 0, 0.0048, 0),
    plain(at(box(0.0685, 0.0006, 0.1445, '#1b1e27', 0.0003, { rough: 0.2 }), 0, 0.0086, 0)),
    plain(at(glass, 0, 0.00905, 0, -Math.PI / 2)),
    lens(-0.056), lens(-0.04),
  ));
}

// 비닐에 싼 딸기맛 사탕
export function candy() {
  const ball = at(mesh(new THREE.SphereGeometry(0.0105, 24, 16), '#f08a93', { rough: 0.25 }), 0, 0.0105, 0);
  const wing = (side: number) => at(mesh(new THREE.ConeGeometry(0.0085, 0.014, 10, 1, true), '#f9cfd0', { rough: 0.25, double: true }), side * 0.0155, 0.0105, 0, 0, 0, side * Math.PI / 2);
  return outline(group(ball, wing(1), wing(-1)), 0.0007);
}

// ---------- 스탠드 ----------
export function lamp() {
  const dark = { rough: 0.45, metal: 0.2 };
  // 관절을 잇는 막대. 두 점 사이를 정확히 잇는다
  const rod = (a: [number, number], b: [number, number], r: number) => {
    const [dx, dy] = [b[0] - a[0], b[1] - a[1]];
    return at(tube(r, r, Math.hypot(dx, dy), PALETTE.ink, dark), (a[0] + b[0]) / 2, (a[1] + b[1]) / 2, 0, 0, 0, -Math.atan2(dx, dy));
  };
  const [foot, elbow, head]: [number, number][] = [[0, 0.02], [0.085, 0.25], [-0.07, 0.425]];
  const joint = ([x, y]: [number, number]) => at(tube(0.012, 0.012, 0.022, PALETTE.mustard, { rough: 0.35 }), x, y, 0, Math.PI / 2);
  const shade = lathe([[0.016, 0.05], [0.021, 0.052], [0.026, 0.046], [0.034, 0.026], [0.07, -0.036], [0.072, -0.04], [0.069, -0.04], [0.031, 0.022], [0.016, 0.042]], PALETTE.coral, { rough: 0.45, double: true });
  const bulb = plain(new THREE.Mesh(new THREE.SphereGeometry(0.024, 24, 16), new THREE.MeshBasicMaterial({ color: '#ffe2ad' })));
  const cap = at(group(shade, at(bulb, 0, -0.012, 0)), -0.095, 0.405, 0, 0, 0, -0.42);
  const base = lathe([[0, 0], [0.068, 0], [0.072, 0.005], [0.069, 0.013], [0.02, 0.019], [0.012, 0.028], [0, 0.028]], PALETTE.ink, dark);
  const beam = new THREE.ShaderMaterial({
    uniforms: { power: { value: 0 } }, transparent: true, depthWrite: false, side: THREE.DoubleSide, blending: THREE.AdditiveBlending,
    vertexShader: 'varying vec2 p; varying vec3 n, v; void main(){ p = uv; n = normalMatrix * normal; vec4 at = modelViewMatrix * vec4(position, 1.0); v = -at.xyz; gl_Position = projectionMatrix * at; }',
    fragmentShader: `varying vec2 p; varying vec3 n, v; uniform float power;
      void main(){ float soft = pow(abs(dot(normalize(n), normalize(v))), 2.2); float down = clamp(p.y, 0.0, 1.0);
        gl_FragColor = vec4(vec3(1.0, 0.72, 0.42) * soft * down * down * power, 1.0); }`,
  });
  cap.add(plain(at(Object.assign(new THREE.Mesh(new THREE.CylinderGeometry(0.066, 0.25, 0.36, 48, 1, true), beam), { renderOrder: 5 }), 0, -0.22, 0)));
  return { body: outline(group(base, rod(foot, elbow, 0.0062), rod(elbow, head, 0.0055), joint(elbow), joint(head), cap)), bulb, beam };
}

// ---------- 화분 ----------
export function plant() {
  const pot = lathe([[0, 0.004], [0.052, 0], [0.057, 0.006], [0.072, 0.1], [0.079, 0.102], [0.08, 0.122], [0.074, 0.123], [0.07, 0.108], [0, 0.106]], PALETTE.cream, { rough: 0.6 });
  const soil = plain(at(tube(0.069, 0.069, 0.004, '#5d4436'), 0, 0.107, 0));
  const tag = at(box(0.03, 0.02, 0.0015, '#fffaf0', 0.0007), 0.045, 0.145, 0.045, 0, 0.6, 0.05);
  const pin = at(tube(0.0012, 0.0012, 0.04, '#b98a5c'), 0.045, 0.125, 0.0445);
  const all = group(pot, soil, tag, pin);
  for (let i = 0; i < 15; i++) {
    // 잎: 가운데가 접히고 끝으로 갈수록 휜다
    const blade = new THREE.PlaneGeometry(1, 1, 6, 12);
    const p = blade.attributes.position;
    const length = 0.15 + ((i * 7) % 5) * 0.018;
    const bend = 0.35 + ((i * 3) % 4) * 0.16;
    for (let k = 0; k < p.count; k++) {
      const t = p.getY(k) + 0.5;
      const x = p.getX(k) * 2;
      const width = 0.028 * Math.sin(Math.PI * Math.min(1, t * 0.92 + 0.06)) ** 0.8;
      p.setXYZ(k, x * width, Math.sin(t * bend * 1.4) / (bend * 1.4) * length, (1 - Math.cos(t * bend * 1.4)) / (bend * 1.4) * length * 1.5 + Math.abs(x) * width * 0.3);
    }
    blade.computeVertexNormals();
    const angle = i * 2.4;
    const out = i < 5 ? 0.1 : i < 10 ? 0.42 : 0.75;
    const leaf = mesh(blade, i % 3 ? PALETTE.leaf : '#7aa873', { double: true, rough: 0.6 });
    const holder = at(group(at(leaf, 0, 0, 0.006, out)), 0, 0.104, 0, 0, angle);
    all.add(plain(holder));
    leaf.userData.plain = true;
  }
  return outline(all);
}

// ---------- 가구 ----------
function wood(seed: number) {
  return draw(1024, 512, (g) => {
    g.fillStyle = '#ffffff';
    g.fillRect(0, 0, 1024, 512);
    let s = seed;
    const random = () => (s = (s * 16807) % 2147483647) / 2147483647;
    for (let i = 0; i < 4; i++) {
      g.fillStyle = `rgba(150,95,50,${0.04 + random() * 0.07})`;
      g.fillRect(0, i * 128, 1024, 128);
    }
    for (let i = 0; i < 120; i++) {
      const y = random() * 512;
      const [amp, shift] = [1 + random() * 5, random() * 9];
      g.strokeStyle = `rgba(120,72,38,${0.05 + random() * 0.13})`;
      g.lineWidth = 0.8 + random() * 2;
      g.beginPath();
      for (let x = 0; x <= 1024; x += 32) g[x ? 'lineTo' : 'moveTo'](x, y + Math.sin(x * 0.006 + shift) * amp);
      g.stroke();
    }
  });
}

export type DeskColors = { top: string; panel: string; leg: string };
export function desk(width: number, seed: number, { top: wooden, panel, leg: legs }: DeskColors = { top: PALETTE.desk, panel: PALETTE.deskEdge, leg: PALETTE.cream }) {
  const [depth, top] = [0.8, 0.745];
  const board = box(width, 0.034, depth, wooden, 0.01, { map: wood(seed), rough: 0.6 });
  const uv = board.geometry.attributes.uv; // 나뭇결이 면마다 같은 크기로 이어지게 한다
  const p = board.geometry.attributes.position;
  for (let i = 0; i < uv.count; i++) uv.setXY(i, p.getX(i) / 1.1 + seed, p.getZ(i) / 0.55 + p.getY(i));
  const leg = (x: number) => [
    at(box(0.045, 0.67, 0.045, legs, 0.008), x, 0.36, depth / 2 - 0.07),
    at(box(0.045, 0.67, 0.045, legs, 0.008), x, 0.36, -depth / 2 + 0.1),
    at(box(0.045, 0.03, depth, legs, 0.008), x, 0.02, 0),
  ];
  return outline(group(
    at(Object.assign(board, { userData: { gloss: true } }), 0, top - 0.017, 0),
    at(box(width - 0.1, 0.36, 0.018, panel, 0.004), 0, 0.5, depth / 2 - 0.04),
    ...leg(-width / 2 + 0.06),
    ...leg(width / 2 - 0.06),
  ), 0.0014);
}

export function shelfBooks() {
  const row = group();
  let x = 0;
  for (const [i, color] of [PALETTE.teal, PALETTE.coral, PALETTE.cream, PALETTE.mustard, PALETTE.ink, PALETTE.leaf].entries()) {
    const thick = 0.026 + (i % 3) * 0.008;
    const tall = 0.19 + ((i * 2) % 3) * 0.018;
    const one = book(0.135, thick, tall, color);
    x += thick / 2;
    // 세워서 책등이 방을 보게 한다
    one.quaternion.setFromRotationMatrix(new THREE.Matrix4().makeBasis(new THREE.Vector3(0, 0, -1), new THREE.Vector3(-1, 0, 0), new THREE.Vector3(0, 1, 0)));
    one.position.set(x + thick / 2, tall / 2, 0);
    row.add(one);
    x += thick / 2 + 0.0015;
  }
  return outline(row);
}

// 창가에 건 작은 전구. 기둥에서 기둥으로 늘어진다
export function bulbs(posts: number[], { top, sag, perPane, size }: { top: number; sag: number; perPane: number; size: number }) {
  const spots: THREE.Vector3[] = [];
  const wires = group();
  for (let i = 1; i < posts.length; i++) {
    const hang = (t: number) => new THREE.Vector3(posts[i - 1] + (posts[i] - posts[i - 1]) * t, top - sag * 4 * t * (1 - t), 0);
    wires.add(mesh(new THREE.TubeGeometry(new THREE.CatmullRomCurve3([0, 0.25, 0.5, 0.75, 1].map(hang)), 24, 0.0016, 5), PALETTE.ink));
    for (let k = 0; k < perPane; k++) spots.push(hang((k + 0.5) / perPane));
  }
  const glass = new THREE.MeshBasicMaterial();
  const beads = new THREE.InstancedMesh(new THREE.SphereGeometry(size, 14, 10), glass, spots.length);
  spots.forEach((p, i) => beads.setMatrixAt(i, new THREE.Matrix4().makeTranslation(p.x, p.y - size * 1.6, p.z)));
  const caps = new THREE.InstancedMesh(new THREE.CylinderGeometry(size * 0.45, size * 0.6, size * 1.1, 12), paint('#3b3a45', { rough: 0.5 }), spots.length);
  spots.forEach((p, i) => caps.setMatrixAt(i, new THREE.Matrix4().makeTranslation(p.x, p.y - size * 0.4, p.z)));
  return { body: group(wires, beads, caps), glass };
}

// 벽 달력
export function calendar() {
  const page = draw(512, 640, (g) => {
    g.fillStyle = '#fffaf1';
    g.fillRect(0, 0, 512, 640);
    g.fillStyle = '#8fb3b4';
    g.fillRect(0, 0, 512, 270);
    g.fillStyle = '#f3d9a4';
    g.beginPath();
    g.arc(370, 110, 46, 0, 7);
    g.fill();
    for (const [c, h] of [['#6f9a8d', 120], ['#517c78', 70]] as const) {
      g.fillStyle = c;
      g.beginPath();
      g.moveTo(0, 270);
      for (let x = 0; x <= 512; x += 16) g.lineTo(x, 270 - h + Math.sin(x * 0.014 + h) * 28);
      g.lineTo(512, 270);
      g.fill();
    }
    for (let i = 0; i < 35; i++) {
      g.fillStyle = i % 7 === 0 ? '#e2836f' : '#8b8378';
      g.fillRect(48 + (i % 7) * 62, 330 + Math.floor(i / 7) * 56, 20, 12);
    }
    g.strokeStyle = '#e2836f';
    g.lineWidth = 6;
    g.beginPath();
    g.arc(306, 448, 25, 0, 7);
    g.stroke();
  });
  return outline(group(box(0.4, 0.5, 0.012, PALETTE.cream, 0.004), plain(at(new THREE.Mesh(new THREE.PlaneGeometry(0.385, 0.485), paint('#ffffff', { map: page })), 0, 0, 0.0065)), at(box(0.4, 0.016, 0.02, PALETTE.ink, 0.005), 0, 0.252, 0.002)), 0.0014);
}

// 하린의 포스트잇. 할 말을 미리 적어 두던 것이다
export function postits() {
  const pad = group(...['#f3d778', '#f1b9a6', '#a9cdb4'].map((color, i) => at(box(0.05, 0.005, 0.05, color, 0.0008), i * 0.003, 0.0025 + i * 0.005, 0, 0, i * 0.06, 0)));
  return outline(pad, 0.0008);
}

// ---------- 책상 위 컴퓨터 ----------
// 화면은 -z(앉은 사람 쪽)를 본다. 나와 하린이 같은 흰색 알루미늄 물건을 쓴다
const ALLOY = { body: '#f4f6f9', edge: '#dfe4ec', line: '#8b93a3' };
const alloy: Look = { rough: 0.32, metal: 0.12 };

function monitor(width: number, height: number, lift: number, screen: THREE.Material) {
  const frame = 0.009;
  // 얇은 유리판 뒤에 얇은 알루미늄 몸통, 한 장으로 접은 받침
  const body = group(
    at(box(width + frame * 2, height + frame * 2, 0.011, ALLOY.body, 0.005, alloy), 0, lift, 0.007),
    at(box(0.13, lift - 0.02, 0.007, ALLOY.edge, 0.003, alloy), 0, (lift - 0.02) / 2 + 0.004, 0.05, -0.1),
    at(box(0.17, 0.006, 0.15, ALLOY.edge, 0.003, alloy), 0, 0.003, 0.01),
  );
  const face = plain(at(new THREE.Mesh(new THREE.PlaneGeometry(width, height), screen), 0, lift, 0, 0, Math.PI, 0));
  // 흰 몸통이 그늘에서 탁해 보이지 않게 화면 빛을 조금 머금는다
  for (const part of body.children as THREE.Mesh<THREE.BufferGeometry, THREE.MeshStandardMaterial>[]) part.material.emissive.set('#7d8490');
  return group(outline(body, 0.0011, ALLOY.line), face);
}

// 접는 덮개에 기대어 세운 태블릿. 펜은 위쪽 모서리에 붙어 있다
export function tablet(width: number, height: number, lift: number, screen: THREE.Material) {
  const rim = 0.011;
  const body = group(
    at(box(width + rim * 2, height + rim * 2, 0.0075, '#e6e9ef', 0.0035, alloy), 0, lift, 0.0052),
    at(box(width * 0.86, 0.15, 0.004, PALETTE.teal, 0.0015), 0, 0.07, 0.052, 0.5),
    at(box(width + rim * 2, 0.005, 0.13, PALETTE.teal, 0.002), 0, 0.0025, 0.035),
    at(tube(0.0042, 0.0042, 0.15, '#fbfcfe', { rough: 0.3 }), width * 0.12, lift + height / 2 + rim + 0.0042, 0.005, 0, 0, Math.PI / 2),
  );
  const bezel = plain(at(box(width + rim * 1.5, height + rim * 1.5, 0.001, '#23262f', 0.0005, { rough: 0.15 }), 0, lift, 0.0011));
  const face = plain(at(new THREE.Mesh(new THREE.PlaneGeometry(width, height), screen), 0, lift, 0, 0, Math.PI, 0));
  return group(outline(body, 0.001, ALLOY.line), bezel, face);
}

// 태블릿 펜
export function stylus() {
  return outline(group(
    at(tube(0.0043, 0.0043, 0.14, '#fbfcfe', { rough: 0.3 }), 0, 0.0043, 0, 0, 0, Math.PI / 2),
    at(mesh(new THREE.ConeGeometry(0.0042, 0.014, 20), '#d4d9e2', { rough: 0.3 }), 0.077, 0.0043, 0, 0, 0, -Math.PI / 2),
  ), 0.0007, ALLOY.line);
}

// 자판기에서 뽑은 캔 음료
export function can(color = PALETTE.coral) {
  const body = lathe([[0, 0.001], [0.024, 0], [0.0265, 0.005], [0.0265, 0.094], [0.0235, 0.102], [0.0225, 0.104], [0.0215, 0.101], [0, 0.101]], color, { rough: 0.28, metal: 0.15 });
  const label = draw(1024, 512, (g) => {
    g.fillStyle = color;
    g.fillRect(0, 0, 1024, 512);
    g.fillStyle = PALETTE.cream;
    g.fillRect(0, 24, 1024, 8);
    g.fillRect(0, 480, 1024, 8);
    for (const x of [256, 768]) {
      // 귤 한 조각과 거품
      g.fillStyle = PALETTE.cream;
      g.beginPath();
      g.arc(x, 232, 132, 0, 7);
      g.fill();
      g.fillStyle = '#f2a64a';
      g.beginPath();
      g.arc(x, 232, 112, 0, 7);
      g.fill();
      g.strokeStyle = PALETTE.cream;
      g.lineWidth = 9;
      for (let i = 0; i < 8; i++) {
        const a = (i / 8) * Math.PI * 2;
        g.beginPath();
        g.moveTo(x, 232);
        g.lineTo(x + Math.cos(a) * 112, 232 + Math.sin(a) * 112);
        g.stroke();
      }
      g.fillStyle = PALETTE.cream;
      g.fillRect(x - 96, 392, 192, 22);
      g.fillRect(x - 56, 428, 112, 12);
      for (const [dx, dy, r] of [[170, 120, 14], [196, 190, 9], [-176, 170, 12], [-190, 300, 8], [178, 320, 11]]) {
        g.beginPath();
        g.arc(x + dx, dy, r, 0, 7);
        g.fill();
      }
    }
  });
  const band = plain(at(new THREE.Mesh(new THREE.CylinderGeometry(0.0267, 0.0267, 0.084, 48, 1, true), paint('#ffffff', { map: label, rough: 0.3, metal: 0.1 })), 0, 0.0505, 0));
  const lid = plain(at(tube(0.0212, 0.0212, 0.001, '#cfd5de', { rough: 0.25, metal: 0.3 }), 0, 0.1018, 0));
  const tab = plain(at(box(0.009, 0.0012, 0.018, '#aab2bf', 0.0005), 0, 0.103, 0.003));
  return outline(group(body, band, lid, tab), 0.0009);
}

// 세미나실 앞의 칠판. 지운 자국과 분필 글씨가 남아 있다
export function blackboard(width = 2.5) {
  const pixels = Math.round(width * 560);
  const board = draw(pixels, 560, (g) => {
    g.fillStyle = '#3f6b5c';
    g.fillRect(0, 0, pixels, 560);
    for (let i = 0; i < 26; i++) {
      g.fillStyle = `rgba(225,240,232,${0.015 + (i % 5) * 0.008})`;
      g.beginPath();
      g.ellipse((i * 397) % pixels, (i * 211) % 560, 190, 34, (i % 7) * 0.2 - 0.6, 0, 7);
      g.fill();
    }
    g.strokeStyle = 'rgba(250,250,240,.82)';
    g.lineWidth = 5;
    g.lineCap = 'round';
    g.lineJoin = 'round';
    // 그래프 하나와 줄글 몇 줄. 글자로 읽히지 않는 손글씨 모양이다
    g.beginPath();
    g.moveTo(130, 90);
    g.lineTo(130, 420);
    g.lineTo(540, 420);
    g.stroke();
    g.strokeStyle = '#f3d68a';
    g.beginPath();
    for (let x = 0; x <= 380; x += 10) g[x ? 'lineTo' : 'moveTo'](140 + x, 400 - 250 / (1 + Math.exp((190 - x) / 45)));
    g.stroke();
    g.strokeStyle = 'rgba(250,250,240,.75)';
    for (let r = 0; r < 5; r++) {
      g.beginPath();
      const end = 980 + ((r * 173) % 260);
      for (let x = 680; x < end; x += 9) g[x === 680 ? 'moveTo' : 'lineTo'](x, 120 + r * 68 + Math.sin(x * 0.4 + r) * 9 - (x % 63 < 9 ? 12 : 0));
      g.stroke();
    }
    g.strokeStyle = '#f0a9a0';
    g.beginPath();
    g.ellipse(800, 256, 130, 34, -0.04, 0, 7);
    g.stroke();
    // 긴 칠판이면 오른쪽에 도형으로 이은 발표 순서를 더 그린다
    for (let i = 0; i < 4 && 1480 + i * 220 < pixels - 180; i++) {
      const [x, y] = [1480 + i * 220, 150 + (i % 2) * 170];
      g.strokeStyle = i === 1 ? '#f3d68a' : 'rgba(250,250,240,.78)';
      g.strokeRect(x, y, 150, 84);
      g.beginPath();
      g.moveTo(x + 28, y + 42);
      g.lineTo(x + 120, y + 42);
      g.stroke();
      if (!i) continue;
      g.strokeStyle = 'rgba(250,250,240,.6)';
      g.beginPath();
      g.moveTo(x - 62, 150 + ((i - 1) % 2) * 170 + 42);
      g.lineTo(x - 8, y + 42);
      g.stroke();
    }
  });
  return outline(group(
    box(width, 1.05, 0.03, '#b98a5c', 0.006),
    plain(at(new THREE.Mesh(new THREE.PlaneGeometry(width - 0.08, 0.97), paint('#ffffff', { map: board, rough: 0.95 })), 0, 0, 0.0165)),
    at(box(width, 0.02, 0.07, '#a87c54', 0.005), 0, -0.53, 0.04),
    plain(at(box(0.07, 0.014, 0.012, '#fffaf1', 0.005), -0.5, -0.513, 0.05)),
    plain(at(box(0.05, 0.014, 0.012, '#f3d68a', 0.005), -0.38, -0.513, 0.052)),
    plain(at(box(0.13, 0.035, 0.05, '#5a6b86', 0.008), 0.4, -0.502, 0.045)),
  ), 0.0014);
}

// 배경화면 위에 흰 유리 창이 떠 있는 화면. 멀리서 비칠 때만 보인다
function desktop(g: CanvasRenderingContext2D, w: number, h: number) {
  const sky = g.createLinearGradient(0, 0, w, h);
  for (const [at, color] of [[0, '#f4f9ff'], [0.45, '#cfe2ff'], [0.75, '#ddd6fb'], [1, '#c9eeee']] as const) sky.addColorStop(at, color);
  g.fillStyle = sky;
  g.fillRect(0, 0, w, h);
  g.fillStyle = 'rgba(255,255,255,.7)';
  g.fillRect(0, 0, w, h * 0.045);
}
function pane(g: CanvasRenderingContext2D, x: number, y: number, w: number, h: number, color = 'rgba(255,255,255,.82)', round = 14) {
  g.fillStyle = color;
  g.beginPath();
  g.roundRect(x, y, w, h, round);
  g.fill();
}
const TILES = ['#75819c', '#3a80ee', '#ee5f57', '#f5a638', '#3db872', '#ee5f93'];
function appBar(g: CanvasRenderingContext2D, w: number, h: number) {
  pane(g, w / 2 - 150, h - 58, 300, 48, 'rgba(255,255,255,.66)', 15);
  for (const [i, color] of TILES.entries()) pane(g, w / 2 - 138 + i * 47, h - 51, 34, 34, color, 9);
}

// 내 모니터. 켜진 화면의 내용은 그 위에 겹치는 HTML이 그린다
export function myMonitor(width: number, height: number, lift: number, frame = monitor) {
  // 다른 구도에서 비칠 때 보이는 화면. 실제 대시보드와 같은 배치다
  const screen = new THREE.MeshBasicMaterial({ color: '#f1f3f7', map: draw(960, 600, (g) => {
    desktop(g, 960, 600);
    pane(g, 14, 40, 190, 150);
    pane(g, 30, 138, 158, 36, '#2a6fd6', 10);
    pane(g, 14, 202, 190, 66);
    pane(g, 218, 40, 260, 482);
    for (let i = 0; i < 7; i++) {
      pane(g, 236, 84 + i * 46, 18, 18, i < 2 ? '#2a6fd6' : '#d5dce8', 6);
      pane(g, 266, 88 + i * 46, 100 + ((i * 67) % 90), 10, i < 2 ? '#b9c2d2' : '#727c92', 5);
    }
    pane(g, 492, 40, 220, 262);
    for (let i = 0; i < 35; i++) pane(g, 510 + (i % 7) * 28, 92 + Math.floor(i / 7) * 38, 16, 16, i === 16 ? '#2a6fd6' : '#d5dce8', 8);
    pane(g, 726, 40, 220, 262);
    for (let i = 0; i < 7; i++) pane(g, 746 + i * 27, 270 - (40 + ((i * 53) % 110)), 17, 40 + ((i * 53) % 110), i === 6 ? '#2a6fd6' : '#b3c4e0', 5);
    pane(g, 492, 314, 220, 208);
    pane(g, 726, 314, 220, 208);
    appBar(g, 960, 600);
  }) });
  return frame(width, height, lift, screen);
}

// 하린의 모니터. 문서를 띄워 두었다. 밤에는 화면이 더 밝아진다
export function harinMonitor(width: number, height: number, lift: number, frame = monitor) {
  const page = draw(1024, 640, (g) => {
    desktop(g, 1024, 640);
    pane(g, 70, 56, 884, 508, 'rgba(255,255,255,.95)', 16);
    for (const [i, c] of ['#f0655c', '#f0b83f', '#4fbb58'].entries()) pane(g, 90 + i * 24, 74, 14, 14, c, 7);
    pane(g, 70, 106, 190, 458, 'rgba(214,223,238,.5)', 12);
    let seed = 11;
    const random = () => (seed = (seed * 16807) % 2147483647) / 2147483647;
    for (let i = 0; i < 8; i++) pane(g, 90, 134 + i * 42, 80 + random() * 70, 12, i === 2 ? '#e8839b' : '#aab4c6', 6);
    pane(g, 296, 136, 300, 26, '#3a4358', 8);
    for (let i = 0; i < 10; i++) pane(g, 296, 192 + i * 32, 400 + random() * 220 - (i % 5 === 4 ? 260 : 0), 11, i === 5 ? '#f2b3c2' : '#b4bccb', 5);
    pane(g, 720, 396, 206, 146, '#eef3fb', 12);
    for (let i = 0; i < 5; i++) {
      const h = 34 + random() * 84;
      pane(g, 742 + i * 35, 526 - h, 22, h, i === 4 ? '#e8839b' : '#8fb0e6', 5);
    }
    appBar(g, 1024, 640);
  });
  const glow = new THREE.MeshStandardMaterial({ color: '#111', emissive: '#ffffff', emissiveMap: page, emissiveIntensity: 0.6, roughness: 0.7 });
  const body = frame(width, height, lift, glow);
  // 화면 아래 모서리에 붙여 둔 포스트잇
  for (const [x, color, turn] of [[-width / 2 + 0.03, '#f3d778', 0.1], [-width / 2 + 0.068, '#f1b9a6', -0.07]] as const)
    body.add(plain(at(box(0.034, 0.034, 0.0006, color, 0.0003), x, lift - height / 2 - 0.012, -0.0016, 0, 0, turn)));
  return { body, glow };
}

// 얇은 알루미늄 판 위의 흰 글쇠
export function keyboard({ base = ALLOY.edge, cap = '#ffffff', accent = '#ffffff' } = {}) {
  const board = at(box(KEYBOARD.width, 0.013, KEYBOARD.depth, base, 0.005, alloy), 0, 0.0065, 0);
  const caps = new THREE.InstancedMesh(new RoundedBoxGeometry(0.0208, 0.005, 0.0198, 2, 0.002), paint('#ffffff', { rough: 0.5 }), 15 * 5);
  for (let i = 0; i < 75; i++) {
    const [column, row] = [i % 15, Math.floor(i / 15)];
    caps.setMatrixAt(i, new THREE.Matrix4().makeTranslation(-0.1638 + column * 0.0234, KEYBOARD.height - 0.0025, 0.0455 - row * 0.0228));
    caps.setColorAt(i, new THREE.Color(column === 14 || (row === 4 && column === 0) ? accent : cap));
  }
  return group(outline(group(board), 0.0009, ALLOY.line), caps);
}

// 이음매 없이 매끈한 마우스
export function mouse(color = '#fbfcfe') {
  const shell = new THREE.SphereGeometry(1, 28, 18, 0, Math.PI * 2, 0, Math.PI / 2);
  shell.scale(MOUSE.width / 2, MOUSE.height, MOUSE.depth / 2);
  return outline(group(mesh(shell, color, { rough: 0.22 })), 0.0008, ALLOY.line);
}

export function corkboard() {
  const notes = ['#f3d778', '#f1b9a6', '#a9cdb4', '#fffaf1', '#f3d778', '#b9cfe0'].map((color, i) =>
    at(box(0.12, 0.12, 0.003, color, 0.001), -0.24 + (i % 3) * 0.23, 0.12 - Math.floor(i / 3) * 0.24, 0.012, 0, 0, Math.sin(i * 2.3) * 0.09));
  return outline(group(box(0.8, 0.56, 0.02, '#c79a6c', 0.005), ...notes), 0.0014);
}

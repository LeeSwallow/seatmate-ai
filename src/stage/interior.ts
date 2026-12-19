// 방을 채우는 큰 물건: 마루, 벽 아랫단, 창 아래 수납장, 커튼, 키 큰 화분, 의자.
// 작은 조각이 많은 것은 bake()로 한 덩어리로 합쳐, 그릴 때 드는 일을 줄인다.
import * as THREE from 'three';
import { mergeGeometries, mergeVertices } from 'three/addons/utils/BufferGeometryUtils.js';
import { at, box, draw, group, lathe, mesh, outline, paint, PALETTE, plain, tube, type Look } from '../props.ts';

// 색만 다른 조각들을 꼭짓점 색을 가진 물체 하나로 합친다
function bake(root: THREE.Object3D, look: Look = {}) {
  root.updateMatrixWorld(true);
  const parts: THREE.BufferGeometry[] = [];
  root.traverse((o) => {
    if (!(o instanceof THREE.Mesh)) return;
    const part = (o.geometry.index ? o.geometry.toNonIndexed() : o.geometry.clone()) as THREE.BufferGeometry;
    for (const name of Object.keys(part.attributes)) if (name !== 'position' && name !== 'normal') part.deleteAttribute(name);
    part.applyMatrix4(o.matrixWorld);
    const { color } = o.material as THREE.MeshStandardMaterial;
    part.setAttribute('color', new THREE.Float32BufferAttribute(Array.from({ length: part.attributes.position.count }, () => [color.r, color.g, color.b]).flat(), 3));
    parts.push(part);
  });
  const material = paint('#ffffff', look);
  material.vertexColors = true;
  return new THREE.Mesh(mergeGeometries(parts), material);
}

const sequence = (seed: number) => () => (seed = (seed * 16807) % 2147483647) / 2147483647;

// ---------- 바닥과 벽 ----------
export function floorboards(width: number, depth: number) {
  const map = draw(1024, 1024, (g) => {
    const random = sequence(17);
    for (let row = 0; row < 8; row++) {
      let x = -random() * 500;
      while (x < 1024) {
        const long = 420 + random() * 260;
        const tone = random();
        g.fillStyle = `hsl(${29 + tone * 5} ${26 + tone * 10}% ${66 + tone * 9}%)`;
        g.fillRect(x, row * 128, long, 128);
        for (let i = 0; i < 16; i++) {
          g.strokeStyle = `rgba(112,78,50,${0.03 + random() * 0.08})`;
          g.lineWidth = 0.8 + random() * 2.2;
          const y = row * 128 + random() * 128;
          const bend = random() * 7;
          g.beginPath();
          g.moveTo(x, y);
          g.bezierCurveTo(x + long * 0.3, y + bend, x + long * 0.6, y - bend, x + long, y);
          g.stroke();
        }
        g.fillStyle = 'rgba(74,50,34,.5)';
        g.fillRect(x, row * 128, 2.5, 128);
        g.fillStyle = 'rgba(255,246,230,.22)';
        g.fillRect(x + 2.5, row * 128, 2, 128);
        x += long;
      }
      g.fillStyle = 'rgba(74,50,34,.5)';
      g.fillRect(0, row * 128, 1024, 2.5);
      g.fillStyle = 'rgba(255,246,230,.22)';
      g.fillRect(0, row * 128 + 2.5, 1024, 2);
    }
  });
  map.wrapS = map.wrapT = THREE.RepeatWrapping;
  map.repeat.set(width / 1.2, depth / 1.2);
  const floor = new THREE.Mesh(new THREE.PlaneGeometry(width, depth), paint('#ffffff', { map, rough: 0.5 }));
  floor.rotation.x = -Math.PI / 2;
  return floor;
}

// 세로 홈이 있는 벽 아랫단과 걸레받이
export function wainscot(width: number, height: number) {
  const parts = group(at(box(width, 0.09, 0.022, PALETTE.trim, 0.004), 0, 0.045, 0.008), at(box(width, 0.03, 0.026, PALETTE.trim, 0.006), 0, height - 0.015, 0.008));
  for (let x = -width / 2 + 0.07; x < width / 2; x += 0.14) parts.add(at(box(0.132, height - 0.11, 0.014, PALETTE.wall, 0.005), x, height / 2 + 0.03, 0));
  return bake(parts, { rough: 0.85 });
}

// ---------- 창 아래 수납장 ----------
export function cabinet(width: number, height: number, depth: number, seed = 5) {
  const random = sequence(seed);
  const wood = '#dcc3a3';
  const cells = Math.round(width / 0.42);
  const cell = (width - 0.025) / cells;
  const rows = 2;
  const tall = (height - 0.12) / rows;
  const frame = group(
    at(box(width + 0.03, 0.026, depth + 0.02, wood, 0.006), 0, height - 0.013, 0.005),
    at(box(width, 0.06, depth - 0.04, PALETTE.trim, 0.004), 0, 0.03, -0.01),
    at(box(width, height - 0.06, 0.012, '#e9e4dc', 0.002), 0, height / 2, -depth / 2 + 0.006),
    at(box(width, 0.02, depth, PALETTE.trim, 0.004), 0, 0.07, 0),
    at(box(width, 0.018, depth, PALETTE.trim, 0.004), 0, 0.08 + tall, 0),
  );
  for (let i = 0; i <= cells; i++) frame.add(at(box(0.02, height - 0.08, depth, PALETTE.trim, 0.004), -width / 2 + 0.0125 + i * cell, height / 2 + 0.01, 0));
  const stuff = group();
  const covers = [PALETTE.teal, '#8fa9c4', PALETTE.cream, PALETTE.coral, '#b9cbb5', PALETTE.mustard, PALETTE.ink, '#e7d3c7', '#c9d5e3'];
  for (let i = 0; i < cells * rows; i++) {
    const left = -width / 2 + 0.03 + (i % cells) * cell;
    const base = 0.081 + Math.floor(i / cells) * (tall + 0.008);
    const kind = (i * 5 + seed) % 7;
    if (kind === 2 || kind === 6) {
      // 손잡이 구멍이 있는 천 상자
      const color = kind === 2 ? '#aebccd' : '#d9c6b4';
      stuff.add(at(box(cell - 0.05, tall * 0.74, depth - 0.05, color, 0.012), left + cell / 2 - 0.005, base + tall * 0.37, 0.005));
      stuff.add(at(box(0.07, 0.034, 0.004, PALETTE.cream, 0.003), left + cell / 2 - 0.005, base + tall * 0.48, depth / 2 - 0.018));
      continue;
    }
    // 키와 두께가 제각각인 책. 끝의 한두 권은 기대어 있다
    const full = left + cell * (0.62 + random() * 0.3);
    for (let x = left + 0.004; x < full; ) {
      const thick = 0.016 + random() * 0.024;
      const high = tall * (0.6 + random() * 0.26);
      const deep = 0.17 + random() * 0.05;
      const color = covers[Math.floor(random() * covers.length)];
      const last = x + thick + 0.03 > full;
      const spine = group(box(thick, high, deep, color, 0.003), at(box(thick * 0.62, high * 0.16, 0.002, PALETTE.cream, 0.0005), 0, high * 0.22, deep / 2));
      stuff.add(at(spine, x + thick / 2 + (last ? 0.016 : 0), base + high / 2, depth / 2 - 0.05 - deep / 2, 0, 0, last ? 0.14 : 0));
      x += thick + 0.0015;
    }
  }
  return group(outline(group(bake(frame, { rough: 0.6 })), 0.0016), outline(group(bake(stuff, { rough: 0.8 })), 0.001));
}

// ---------- 커튼 ----------
// 한쪽으로 걷어 둔 얇은 천. 위는 촘촘하게 주름지고 아래로 갈수록 풀린다
export function curtain(width: number, height: number, sway: { value: number }) {
  const cloth = new THREE.PlaneGeometry(width, height, 96, 28);
  const p = cloth.attributes.position;
  for (let i = 0; i < p.count; i++) {
    const [u, v] = [p.getX(i) / width + 0.5, 0.5 - p.getY(i) / height];
    const wave = u * Math.PI * 2 * 7;
    const open = 0.55 + v * 0.45;
    p.setX(i, (u - 0.5) * width * (0.86 + v * 0.14) + Math.sin(wave * 2 + 1) * 0.006);
    p.setZ(i, (Math.sin(wave) * 0.034 + Math.sin(wave * 0.43 + v * 1.6) * 0.016) * open);
  }
  cloth.computeVertexNormals();
  const material = new THREE.MeshLambertMaterial({ color: '#fdfcfa', side: THREE.DoubleSide, transparent: true, opacity: 0.95, emissive: '#ffffff', emissiveIntensity: 0 });
  material.onBeforeCompile = (s) => {
    s.uniforms.sway = sway;
    s.vertexShader = `uniform float sway;\n${s.vertexShader}`.replace('#include <begin_vertex>', `#include <begin_vertex>
      transformed.z += sin(sway * 0.7 + position.x * 5.0) * 0.012 * (1.0 - uv.y);
      transformed.x += sin(sway * 0.5 + 1.0) * 0.008 * (1.0 - uv.y);`);
  };
  return { body: new THREE.Mesh(cloth, material), material };
}

export function curtainRail(width: number) {
  const rail = at(tube(0.011, 0.011, width, '#cfc7bb', { rough: 0.4 }), 0, 0, 0, 0, 0, Math.PI / 2);
  const knob = (side: number) => at(mesh(new THREE.SphereGeometry(0.022, 20, 14), '#cfc7bb', { rough: 0.4 }), (side * width) / 2, 0, 0);
  return outline(group(rail, knob(-1), knob(1)), 0.0014);
}

// ---------- 키 큰 화분 ----------
export function tree() {
  const basket = lathe([[0, 0.004], [0.13, 0], [0.145, 0.02], [0.17, 0.26], [0.172, 0.3], [0.162, 0.302], [0.158, 0.27], [0, 0.262]], '#f4f1ec', { rough: 0.85 });
  const soil = at(tube(0.158, 0.158, 0.01, '#6a5040'), 0, 0.262, 0);
  const parts = group();
  const random = sequence(29);
  // 넓은 잎 하나. 잎맥을 따라 살짝 접히고 끝이 처진다
  const blade = (length: number) => {
    const leaf = new THREE.PlaneGeometry(1, 1, 8, 14);
    const p = leaf.attributes.position;
    for (let i = 0; i < p.count; i++) {
      const t = p.getY(i) + 0.5;
      const x = p.getX(i) * 2;
      const wide = length * 0.34 * Math.sin(Math.PI * Math.min(1, t ** 0.82)) ** 0.7;
      p.setXYZ(i, x * wide, t * length, Math.abs(x) * wide * 0.34 - t * t * length * 0.42 + Math.sin(t * 16) * 0.003 * Math.abs(x));
    }
    leaf.computeVertexNormals();
    return leaf;
  };
  for (const [lean, turn, tall] of [[0.1, 0.4, 1.06], [0.17, 2.6, 0.84], [0.14, 4.5, 0.66]]) {
    const way = new THREE.Vector3(Math.cos(turn) * lean, 1, Math.sin(turn) * lean);
    const stem = new THREE.CatmullRomCurve3([0, 0.35, 0.7, 1].map((t) => new THREE.Vector3(way.x * t * t * tall, 0.26 + t * tall, way.z * t * t * tall)));
    parts.add(mesh(new THREE.TubeGeometry(stem, 20, 0.009, 8), '#8a6d55'));
    const count = Math.round(tall * 13);
    for (let i = 0; i < count; i++) {
      const t = 0.36 + (i / count) * 0.64;
      const leaf = mesh(blade(0.17 + random() * 0.07), ['#5f8f62', '#6f9f6c', '#4f7f58'][i % 3]);
      const holder = at(group(at(leaf, 0, 0, 0, 0.5 + (1 - t) * 0.8 + random() * 0.3)), 0, 0, 0, 0, i * 2.4 + turn);
      holder.position.copy(stem.getPoint(t));
      parts.add(holder);
    }
  }
  const leaves = bake(parts, { rough: 0.55, double: true });
  return group(outline(group(basket, plain(soil)), 0.0016), leaves);
}

// ---------- 의자 ----------
// 모서리가 둥근 방석. bend로 몸을 감싸듯 휜다
function pad(width: number, height: number, depth: number, color: string, look: Look, bend: (x: number, y: number) => number = () => 0) {
  const ball = new THREE.SphereGeometry(1, 72, 40).rotateX(Math.PI / 2);
  ball.deleteAttribute('uv');
  ball.deleteAttribute('normal');
  const shape = mergeVertices(ball, 1e-4);
  const p = shape.attributes.position;
  for (let i = 0; i < p.count; i++) {
    const [x, y, z] = [p.getX(i), p.getY(i), p.getZ(i)];
    const round = Math.hypot(x, y);
    const square = round > 1e-5 ? 1 / ((Math.abs(x) / round) ** 4.4 + (Math.abs(y) / round) ** 4.4) ** (1 / 4.4) : 1;
    const grow = (round ** 4 + z ** 4) ** -0.25;
    const [nx, ny] = [((x * square * grow) * width) / 2, ((y * square * grow) * height) / 2];
    p.setXYZ(i, nx, ny, (z * grow * depth) / 2 + bend(nx, ny));
  }
  shape.computeVertexNormals();
  return mesh(shape, color, look);
}

export function chair() {
  const shell = { rough: 0.4 };
  const fabric = { rough: 0.95 };
  const steel = { rough: 0.35, metal: 0.35 };
  const [white, cloth, gray] = ['#f3f4f6', '#8496b4', '#c3c8d1'];
  const hug = (x: number, y: number) => x * x * 1.25 - Math.sin((y / 0.54 + 0.5) * Math.PI) * 0.016;
  const back = group(
    pad(0.45, 0.54, 0.034, white, shell, hug),
    at(pad(0.41, 0.31, 0.05, cloth, fabric, (x, y) => hug(x, y + 0.09)), 0, 0.09, 0.026), // 등받이와 허리 받침을 나눈다
    at(pad(0.39, 0.16, 0.056, cloth, fabric, (x, y) => hug(x, y - 0.16)), 0, -0.16, 0.028),
  );
  const legs = Array.from({ length: 5 }, (_, i) => {
    const a = (i / 5) * Math.PI * 2;
    const wheel = (side: number) => at(tube(0.027, 0.027, 0.013, '#4b5060', { rough: 0.5 }), Math.cos(a) * 0.265 - Math.sin(a) * side * 0.012, 0.028, -Math.sin(a) * 0.265 - Math.cos(a) * side * 0.012, Math.PI / 2, 0, a);
    return group(at(box(0.25, 0.022, 0.034, white, 0.009, shell), Math.cos(a) * 0.14, 0.078, -Math.sin(a) * 0.14, 0, a, -0.07), wheel(1), wheel(-1));
  });
  return outline(group(
    at(back, 0, 0.85, -0.25, -0.1),
    at(box(0.06, 0.34, 0.016, white, 0.007, shell), 0, 0.6, -0.29, -0.08),
    at(box(0.06, 0.018, 0.2, white, 0.007, shell), 0, 0.435, -0.2),
    at(pad(0.48, 0.46, 0.075, cloth, fabric, (x) => x * x * 0.22), 0, 0.452, -0.02, -Math.PI / 2),
    at(pad(0.46, 0.44, 0.03, white, shell), 0, 0.412, -0.02, -Math.PI / 2),
    at(tube(0.022, 0.022, 0.2, gray, steel), 0, 0.31, -0.02),
    at(tube(0.034, 0.038, 0.16, white, shell), 0, 0.16, -0.02),
    ...legs,
  ), 0.0013);
}

// ---------- 책상 매트 ----------
export function mat(width: number, depth: number, color: string) {
  const corner = new THREE.Shape();
  const [w, d, r] = [width / 2, depth / 2, 0.018];
  corner.moveTo(-w + r, -d).lineTo(w - r, -d).quadraticCurveTo(w, -d, w, -d + r).lineTo(w, d - r).quadraticCurveTo(w, d, w - r, d).lineTo(-w + r, d).quadraticCurveTo(-w, d, -w, d - r).lineTo(-w, -d + r).quadraticCurveTo(-w, -d, -w + r, -d);
  const sheet = new THREE.ExtrudeGeometry(corner, { depth: 0.0016, bevelEnabled: false, curveSegments: 8 }).rotateX(-Math.PI / 2);
  // 가장자리를 따라 박은 실
  const points = corner.getSpacedPoints(120).map((v) => new THREE.Vector3(v.x * (1 - 0.014 / width), 0.0019, v.y * (1 - 0.014 / depth)));
  const thread = new THREE.LineSegments(new THREE.BufferGeometry().setFromPoints(points), new THREE.LineBasicMaterial({ color: new THREE.Color(color).lerp(new THREE.Color('#ffffff'), 0.4) }));
  return group(mesh(sheet, color, { rough: 0.92 }), thread);
}

// ---------- 바닥에 닿은 그늘 ----------
// 물건 밑이 떠 보이지 않게 깔아 두는 부드러운 그늘. 물건마다 크기만 넘긴다
let shade: THREE.MeshBasicMaterial | null = null;
export function contact(width: number, depth: number, strength = 1) {
  shade ??= new THREE.MeshBasicMaterial({
    transparent: true, depthWrite: false, opacity: 0.55, polygonOffset: true, polygonOffsetFactor: -2,
    map: draw(128, 128, (g) => {
      const image = g.createImageData(128, 128);
      for (let i = 0; i < 128 * 128; i++) {
        const [x, y] = [Math.abs((i % 128) / 63.5 - 1), Math.abs(Math.floor(i / 128) / 63.5 - 1)];
        const far = Math.min(1, (x ** 4 + y ** 4) ** 0.25);
        const soft = Math.max(0, 1 - Math.max(0, far - 0.5) / 0.5);
        image.data.set([58, 36, 30, 255 * soft * soft * (3 - 2 * soft)], i * 4);
      }
      g.putImageData(image, 0, 0);
    }),
  });
  const spot = new THREE.Mesh(new THREE.PlaneGeometry(width * 1.5, depth * 1.5), shade);
  if (strength !== 1) {
    spot.material = shade.clone();
    spot.material.opacity *= strength;
  }
  spot.rotation.x = -Math.PI / 2;
  spot.renderOrder = 1;
  return spot;
}

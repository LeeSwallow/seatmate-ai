import * as THREE from 'three';
import { RoundedBoxGeometry } from 'three/addons/geometries/RoundedBoxGeometry.js';
import type { Place } from '../shared/place.ts';
import type { ThemeId } from '../shared/rules.ts';
import { lightAt, mixLight, type Light } from './light.ts';
import { MONITOR } from './config/camera.ts';
import { BULBS, CITY_GLOW } from './config/film.ts';
import { DESK, HER_MONITOR, KEYBOARD, MOUSE } from './config/desk.ts';
import * as props from './props.ts';
import { PALETTE } from './props.ts';
import { campusView } from './stage/campus-view.ts';
import * as classroom from './stage/classroom.ts';
import * as interior from './stage/interior.ts';
import { FURNITURE } from './config/furniture.ts';
import { arrange, type Models } from './stage/furniture.ts';

// 사무실이나 세미나실, 그리고 빛. 모든 물건은 같은 색상표와 같은 재질을 써서 한 작품처럼 보이게 한다.
const WINDOW = { z: -1.6, bottom: 0.92, top: 2.45, left: -4.2, right: 3.8, pane: 1.0 };

export function createRoom(scene: THREE.Scene, canvas: HTMLCanvasElement, place: Place = 'office') {
  const campus = place === 'campus';
  const solid = (color: string, extra: THREE.MeshLambertMaterialParameters = {}) => new THREE.MeshLambertMaterial({ color, ...extra });
  const put = <T extends THREE.Object3D>(o: T, x: number, y: number, z: number, parent: THREE.Object3D = scene): T => {
    o.position.set(x, y, z);
    o.traverse((m) => {
      m.castShadow = m.receiveShadow = !m.userData.shell; // 외곽선 껍질은 그림자를 만들지 않는다
    });
    parent.add(o);
    return o;
  };
  const box = (w: number, h: number, d: number, color: string, round = 0.008) =>
    new THREE.Mesh(new RoundedBoxGeometry(w, h, d, 2, Math.min(round, w / 2.01, h / 2.01, d / 2.01)), solid(color));

  // ---------- 방 ----------
  const sash = campus ? classroom.SASH : PALETTE.trim;
  put(box(11, 0.06, 6, PALETTE.floor), -0.4, -0.031, 0.6);
  put(interior.floorboards(11, 6), -0.4, 0, 0.6);
  put(interior.wainscot(11, WINDOW.bottom - 0.02), -0.4, 0, WINDOW.z + 0.065);
  put(box(11, WINDOW.bottom, 0.12, PALETTE.wall), -0.4, WINDOW.bottom / 2, WINDOW.z);
  put(box(11, 0.9, 0.12, PALETTE.wall), -0.4, WINDOW.top + 0.45, WINDOW.z);
  put(box(11, 0.06, 6, PALETTE.trim), -0.4, 3.3, 1.4);
  put(box(8.4, 0.05, 0.26, PALETTE.trim), -0.2, WINDOW.bottom + 0.02, WINDOW.z + 0.1);
  for (let x = WINDOW.left; x <= WINDOW.right + 0.01; x += WINDOW.pane) put(box(0.05, WINDOW.top - WINDOW.bottom, 0.08, sash), x, (WINDOW.top + WINDOW.bottom) / 2, WINDOW.z);
  put(box(8.1, 0.035, 0.07, sash), -0.2, 2.02, WINDOW.z);
  put(box(0.12, 3.4, 6, PALETTE.wall), 3.9, 1.65, 1.4);
  put(box(0.12, 3.4, 6, PALETTE.wall), -4.3, 1.65, 1.4); // 정면에서 볼 때 하린 뒤로 보이는 벽

  // 창 아래에는 낮은 수납장(세미나실은 방열기), 창가에는 걷어 둔 커튼
  if (campus) for (const x of [-0.5, -2.6]) put(classroom.radiator(1.5), x, 0, WINDOW.z + 0.17);
  else put(interior.cabinet(1.68, 0.8, 0.3), -0.28, 0, WINDOW.z + 0.24);
  put(interior.cabinet(1.26, 0.8, 0.3, 11), 2.3, 0, WINDOW.z + 0.24);
  if (!campus) put(interior.tree(), -1.5, 0, WINDOW.z + 0.36).rotation.y = 0.7;
  const breeze = { value: 0 };
  put(interior.curtainRail(8.3), -0.2, 2.56, WINDOW.z + 0.15);
  const curtains = [[-2.42, 0.62], [3.5, 0.56]].map(([x, width]) => {
    const { body, material } = interior.curtain(width, 1.57, breeze);
    put(body, x, 1.765, WINDOW.z + 0.15);
    body.renderOrder = 4;
    return material;
  });

  // ---------- 나란히 앉은 두 자리 ----------
  // 둘 다 화면 오른쪽(+x)을 보고 앉는다. 하린은 창가 쪽이라, 고개를 돌리면 하린 너머로 창이 보인다.
  // 자리 안에서는 앞이 +z, 우리 쪽이 -x다
  const seat = new THREE.Group();
  seat.rotation.y = Math.PI / 2;
  scene.add(seat);
  const table = (width: number, seed: number) => props.desk(width, seed, campus ? classroom.LECTURE_DESK : undefined);
  put(table(1.9, 3), 0.36, 0, 0.5, seat);
  put(table(1.8, 5), -1.5, 0, 0.5, seat);
  if (campus) {
    // 뒷줄. 먼저 온 사람이 가방을 두고 갔다
    put(table(1.9, 8), 0.36, 0, -1.3, seat);
    put(classroom.backpack(), 0.98, DESK, -1.22, seat).rotation.y = 0.5;
    put(props.books(), 0.5, DESK, -1.28, seat).rotation.y = 0.3;
    for (const x of [0.85, 0.05]) put(classroom.classChair(), x, 0, -1.86, seat).rotation.y = x > 0.5 ? 0.12 : -0.2;
    put(classroom.classChair(), -1.42, 0, -0.1, seat);
  }
  // 의자는 하린이 몸을 돌릴 때 같이 돈다
  const chair = put(campus ? classroom.classChair() : interior.chair(), 0, 0, 0, seat);
  const hers = props.harinMonitor(HER_MONITOR.width, HER_MONITOR.height, HER_MONITOR.y - DESK, campus ? props.tablet : undefined);
  put(hers.body, HER_MONITOR.x, DESK, HER_MONITOR.z, seat);
  put(props.keyboard({ accent: '#f6ccd6' }), KEYBOARD.x, DESK, KEYBOARD.z, seat);
  put(props.mouse(), MOUSE.x, DESK, MOUSE.z, seat);
  put(campus ? props.can() : props.mug(), 0.3, DESK, 0.38, seat).rotation.y = -0.7;
  put(props.books(), -0.34, DESK, 0.74, seat);
  put(props.pens(), 0.44, DESK, 0.66, seat);
  put(props.phone(), 0.27, DESK, 0.2, seat).rotation.y = 0.2;
  put(props.candy(), -0.37, DESK, 0.47, seat).rotation.y = 0.5;
  put(props.candy(), -0.39, DESK, 0.515, seat).rotation.y = -0.6;
  const lampStand = props.lamp();
  const { bulb, beam } = lampStand;
  put(lampStand.body, 0.74, DESK, 0.7, seat).rotation.y = Math.PI / 2;
  // 우리 자리
  const mine = put(props.myMonitor(MONITOR.width, MONITOR.height, MONITOR.y - DESK, campus ? props.tablet : undefined), MONITOR.x, DESK, MONITOR.z, seat);
  if (campus) {
    put(props.stylus(), MONITOR.x + 0.06, DESK, 0.27, seat).rotation.y = 0.5;
    put(props.can(PALETTE.teal), MONITOR.x - 0.3, DESK, 0.5, seat).rotation.y = 0.6;
  } else {
    put(props.keyboard(), MONITOR.x, DESK, 0.4, seat);
    put(props.mouse(), MONITOR.x - 0.27, DESK, 0.4, seat);
  }
  put(props.notebook(), -0.92, DESK, 0.4, seat).rotation.y = 0.12;
  put(props.postits(), -0.62, DESK, 0.42, seat).rotation.y = -0.2;
  put(interior.mat(0.64, 0.25, campus ? '#5d7f86' : '#8b95ab'), -0.07, DESK, 0.435, seat);
  // 물건이 책상에 붙어 보이게 밑에 그늘을 깐다. [x, z, 너비, 깊이, 돌린 각도]
  const shades = [
    [KEYBOARD.x, KEYBOARD.z, KEYBOARD.width, KEYBOARD.depth, 0], [MOUSE.x, MOUSE.z, MOUSE.width, MOUSE.depth, 0], [0.3, 0.38, 0.06, 0.06, 0],
    [-0.34, 0.74, 0.18, 0.24, 0.12], [0.44, 0.66, 0.075, 0.075, 0], [0.27, 0.2, 0.075, 0.15, 0.2], [0.74, 0.7, 0.15, 0.15, 0],
    [-0.92, 0.4, 0.29, 0.21, 0.12], [-0.62, 0.42, 0.055, 0.055, -0.2], [HER_MONITOR.x, HER_MONITOR.z + (campus ? 0.035 : 0.01), campus ? HER_MONITOR.width : 0.18, 0.15, 0],
  ];
  for (const [x, z, width, depth, turn] of shades) {
    const spot = interior.contact(width, depth);
    spot.position.set(x, DESK + 0.0022, z);
    spot.rotation.z = turn;
    seat.add(spot);
  }
  const office = [[0, 0, 0.62, 0.62], [-0.28, WINDOW.z + 0.24, 1.7, 0.34], [2.3, WINDOW.z + 0.24, 1.28, 0.34], [-1.5, WINDOW.z + 0.36, 0.36, 0.36]];
  for (const [x, z, width, depth] of campus ? [[0, 0, 0.44, 0.5], office[2], [3.05, -0.95, 0.46, 0.76]] : office) {
    const spot = interior.contact(width, depth, 0.9);
    spot.position.set(x, 0.014, z); // 러그보다 위
    scene.add(spot);
  }
  // 화분과 책은 창턱에서 빛을 받는다
  put(props.plant(), 1.15, WINDOW.bottom + 0.045, WINDOW.z + 0.12);
  put(props.shelfBooks(), 1.9, WINDOW.bottom + 0.045, WINDOW.z + 0.12);
  if (campus) {
    put(props.blackboard(4.2), 3.82, 1.5, 0.8).rotation.y = -Math.PI / 2;
    const now = new Date();
    put(classroom.clock(now.getHours() + now.getMinutes() / 60), 3.82, 2.3, -0.85).rotation.y = -Math.PI / 2;
    put(classroom.lectern(), 3.05, 0, -0.95).rotation.y = -Math.PI / 2;
  } else {
    put(props.corkboard(), 3.83, 1.42, 3.05).rotation.y = -Math.PI / 2;
    put(props.calendar(), 3.83, 1.5, -0.22).rotation.y = -Math.PI / 2;
  }

  // 창가의 작은 전구
  const posts = Array.from({ length: Math.round(WINDOW.right - WINDOW.left) + 1 }, (_, i) => WINDOW.left + i * WINDOW.pane);
  const string = props.bulbs(posts, BULBS);
  put(string.body, 0, 0, WINDOW.z + 0.07);
  string.body.traverse((o) => (o.castShadow = o.receiveShadow = false));
  string.body.visible = !campus; // 세미나실에는 장식 전구가 없다
  // 전구가 창가와 하린의 머리칼에 얹는 따뜻한 빛
  const strung = [-1.3, 1.1].map((x) => {
    const light = new THREE.PointLight(BULBS.warm, 0, 3, 1.5);
    light.position.set(x, 1.62, WINDOW.z + 0.45);
    scene.add(light);
    return light;
  });
  let rich = false; // 밝은 빛이 번지는 화면인가
  let lampWish: boolean | null = null; // 스탠드를 직접 켜거나 끈 경우

  // ---------- 빛 ----------
  const sun = new THREE.DirectionalLight();
  sun.castShadow = true;
  sun.shadow.mapSize.set(2048, 2048);
  Object.assign(sun.shadow.camera, { left: -2.6, right: 2.6, top: 2.4, bottom: -2.4, near: 0.5, far: 12 });
  sun.shadow.bias = -0.0006;
  sun.shadow.normalBias = 0.02;
  sun.shadow.radius = 2.2;
  const room = new THREE.HemisphereLight();
  const fill = new THREE.DirectionalLight('#fff4ea');
  fill.position.set(-1.6, 1.9, 2.4);
  // 하린이 접어 둔 쪽지
  const note = new THREE.Group();
  for (const side of [-1, 1]) {
    const leaf = box(0.085, 0.002, 0.05, '#f6e7a8');
    leaf.position.set(0, 0.018, side * 0.021);
    leaf.rotation.x = side * 0.75;
    note.add(leaf);
  }
  note.rotation.y = 0.5;
  note.visible = false;
  put(note, -0.34, DESK + 0.066, 0.74, seat);

  const lamp = new THREE.PointLight('#ffbf7a', 0, 3.2, 1.6);
  lamp.position.set(0.74, DESK + 0.37, 0.8);
  const screen = new THREE.PointLight('#a9c8ff', 0, 1.3, 1.8);
  screen.position.set(HER_MONITOR.x, HER_MONITOR.y, HER_MONITOR.z - 0.1);
  // 내 모니터 뒤 벽을 밝히는 간접 조명. 흰 화면 둘레가 탁해 보이지 않게 한다
  const backlight = new THREE.PointLight('#eef3ff', 2.2, 3.4, 1.4);
  backlight.position.set(MONITOR.x, MONITOR.y + 0.1, MONITOR.z + 1.9);
  seat.add(lamp, screen, backlight);
  seat.updateMatrixWorld(true);
  scene.add(sun, sun.target, room, fill);
  sun.target.position.set(0.1, 0.8, 0.1);

  // ---------- 창밖 ----------
  const skyUniforms = { top: { value: new THREE.Color() }, bottom: { value: new THREE.Color() }, glow: { value: new THREE.Color() }, sunAt: { value: new THREE.Vector2() }, night: { value: 0 } };
  const sky = new THREE.Mesh(
    new THREE.PlaneGeometry(52, 14),
    new THREE.ShaderMaterial({
      uniforms: skyUniforms,
      depthWrite: false,
      vertexShader: 'varying vec2 p; void main(){ p = uv; gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.0); }',
      fragmentShader: `
        varying vec2 p; uniform vec3 top, bottom, glow; uniform vec2 sunAt; uniform float night;
        float hash(vec2 v){ return fract(sin(dot(v, vec2(127.1, 311.7))) * 43758.5453); }
        float noise(vec2 v){ vec2 i = floor(v), f = fract(v); f = f*f*(3.0-2.0*f);
          return mix(mix(hash(i), hash(i+vec2(1,0)), f.x), mix(hash(i+vec2(0,1)), hash(i+vec2(1,1)), f.x), f.y); }
        void main(){
          vec3 c = mix(bottom, top, smoothstep(0.36, 0.78, p.y));
          float cloud = noise(p * vec2(15.0, 26.0)) * 0.6 + noise(p * vec2(38.0, 60.0)) * 0.4;
          c = mix(c, mix(bottom, vec3(1.0), 0.45), smoothstep(0.56, 0.8, cloud) * 0.5 * (1.0 - night));
          float d = distance(p * vec2(52.0, 14.0), sunAt * vec2(52.0, 14.0));
          c += glow * (0.55 * exp(-d * 0.45) + 0.5 * smoothstep(0.55, 0.42, d));
          vec2 cell = floor(p * vec2(520.0, 140.0));
          c += night * step(0.9965, hash(cell)) * smoothstep(0.5, 0.75, p.y) * 0.7;
          gl_FragColor = vec4(c, 1.0);
          #include <colorspace_fragment>
        }`,
    }),
  );
  sky.position.set(0, 2.5, -11);
  scene.add(sky);

  // 건물은 두 겹이라 시점이 움직이면 깊이가 느껴진다. 불빛은 밤에만 켠다.
  const layers = [0, 1].map((layer) => {
    const [body, lights] = [0, 1].map(() => Object.assign(document.createElement('canvas'), { width: 2048, height: 512 }));
    const [b, l] = [body.getContext('2d')!, lights.getContext('2d')!];
    b.fillStyle = '#fff';
    if (campus) campusView(layer, b, l);
    let seed = 7 + layer * 31;
    const random = () => (seed = (seed * 16807) % 2147483647) / 2147483647;
    for (let x = 0; x < 2048 && !campus; ) {
      const w = 60 + random() * 90;
      const h = (layer ? 110 : 190) + random() * (layer ? 130 : 260);
      b.fillRect(x, 512 - h, w, h);
      if (random() > 0.7) b.fillRect(x + w * 0.45, 512 - h - 26, 4, 26);
      for (let wx = x + 9; wx < x + w - 10; wx += 11)
        for (let wy = 524 - h; wy < 506; wy += 14) {
          if (random() > 0.42) continue;
          l.fillStyle = random() > 0.25 ? '#ffd68a' : '#cfe2ff';
          l.globalAlpha = 0.35 + random() * 0.65;
          l.fillRect(wx, wy, 5, 7);
        }
      x += w + (layer ? random() * 34 : 4);
    }
    const make = (c: HTMLCanvasElement) => {
      const texture = new THREE.CanvasTexture(c);
      texture.colorSpace = THREE.SRGBColorSpace;
      texture.wrapS = THREE.RepeatWrapping;
      texture.repeat.x = 2;
      const mesh = new THREE.Mesh(new THREE.PlaneGeometry(44, 5.5), new THREE.MeshBasicMaterial({ map: texture, transparent: true, depthWrite: false }));
      mesh.position.set(layer * 1.5, layer ? 0.55 : 0.85, layer ? -7 : -9);
      mesh.renderOrder = layer ? 2 : 1;
      scene.add(mesh);
      return mesh.material;
    };
    return { body: make(body), lights: make(lights) };
  });
  sky.renderOrder = 0;

  // ---------- 빛줄기와 먼지 ----------
  const rays = { dir: { value: new THREE.Vector3(0, -0.4, 1) }, color: { value: new THREE.Color() }, power: { value: 0 }, time: { value: 0 } };
  const shaftGeometry = new THREE.BufferGeometry();
  const at: number[] = [];
  const uv: number[] = [];
  const index: number[] = [];
  for (let x = WINDOW.left; x < WINDOW.right - 0.1; x += WINDOW.pane)
    for (let layer = 0; layer < 5; layer++) {
      const y = WINDOW.bottom + 0.18 + layer * 0.3;
      const n = at.length / 3;
      for (const [u, t] of [[0, 0], [1, 0], [0, 1], [1, 1]]) {
        at.push(x + 0.04 + u * (WINDOW.pane - 0.08), y, WINDOW.z);
        uv.push(u, t);
      }
      index.push(n, n + 1, n + 2, n + 1, n + 3, n + 2);
    }
  shaftGeometry.setAttribute('position', new THREE.Float32BufferAttribute(at, 3));
  shaftGeometry.setAttribute('uv', new THREE.Float32BufferAttribute(uv, 2));
  shaftGeometry.setIndex(index);
  const shafts = new THREE.Mesh(
    shaftGeometry,
    new THREE.ShaderMaterial({
      uniforms: rays,
      transparent: true,
      depthWrite: false,
      side: THREE.DoubleSide,
      blending: THREE.AdditiveBlending,
      vertexShader: 'varying vec2 p; uniform vec3 dir; void main(){ p = uv; gl_Position = projectionMatrix * modelViewMatrix * vec4(position + dir * uv.y * 3.0, 1.0); }',
      fragmentShader: `varying vec2 p; uniform vec3 color; uniform float power, time;
        void main(){ float edge = smoothstep(0.0, 0.35, p.x) * smoothstep(1.0, 0.65, p.x);
          float a = edge * pow(max(0.0, 1.0 - p.y), 1.4) * smoothstep(0.0, 0.08, p.y) * (0.9 + 0.1 * sin(time * 0.35 + p.x * 4.0));
          gl_FragColor = vec4(color * a * power * 0.5, 1.0); }`,
    }),
  );
  shafts.frustumCulled = false;
  shafts.renderOrder = 5;
  scene.add(shafts);

  // 먼지는 실제로 빛이 지나는 자리에서만 보인다: 해 쪽으로 되짚어 창을 통과하는지 따진다
  const DUST = 260;
  const dustUniforms = { ...rays, amount: { value: 0 }, lampPower: { value: 0 }, lampAt: { value: lamp.getWorldPosition(new THREE.Vector3()) }, scale: { value: 1 } };
  const dustGeometry = new THREE.BufferGeometry();
  dustGeometry.setAttribute('position', new THREE.Float32BufferAttribute(Array.from({ length: DUST }, () => [Math.random() * 3.2 - 1.3, Math.random() * 1.5 + 0.6, Math.random() * 2.4 - 1.4]).flat(), 3));
  dustGeometry.setAttribute('seed', new THREE.Float32BufferAttribute(Array.from({ length: DUST }, Math.random), 1));
  const dust = new THREE.Points(
    dustGeometry,
    new THREE.ShaderMaterial({
      uniforms: dustUniforms,
      transparent: true,
      depthWrite: false,
      blending: THREE.AdditiveBlending,
      vertexShader: `attribute float seed; uniform vec3 dir, lampAt; uniform float time, amount, lampPower, scale; varying float glow, warm;
        void main(){
          vec3 p = position;
          float t = time * (0.5 + seed);
          p += vec3(sin(t * 0.21 + seed * 40.0) * 0.16, sin(t * 0.16 + seed * 70.0) * 0.12, cos(t * 0.18 + seed * 20.0) * 0.16);
          p.y = 0.6 + mod(p.y - 0.6 - time * 0.006 * (0.4 + seed), 1.5);
          float back = (${WINDOW.z.toFixed(2)} - p.z) / dir.z;
          vec3 w = p + dir * back;
          float lane = abs(fract((w.x - ${WINDOW.left.toFixed(2)}) / ${WINDOW.pane.toFixed(2)}) - 0.5);
          float inside = smoothstep(${WINDOW.bottom.toFixed(2)}, ${(WINDOW.bottom + 0.12).toFixed(2)}, w.y) * smoothstep(${WINDOW.top.toFixed(2)}, ${(WINDOW.top - 0.12).toFixed(2)}, w.y) * smoothstep(0.49, 0.4, lane);
          warm = lampPower * smoothstep(0.5, 0.1, distance(p, lampAt)) * 0.3;
          glow = amount * (inside + 0.05) * (0.65 + 0.35 * sin(time * (0.6 + seed) + seed * 30.0)) + warm;
          vec4 v = modelViewMatrix * vec4(p, 1.0);
          gl_PointSize = (3.5 + seed * 6.0) * scale / -v.z;
          gl_Position = projectionMatrix * v;
        }`,
      fragmentShader: `uniform vec3 color; varying float glow, warm;
        void main(){ float d = length(gl_PointCoord - 0.5); float a = smoothstep(0.5, 0.05, d) * glow;
          gl_FragColor = vec4(mix(color, vec3(1.0, 0.75, 0.45), clamp(warm * 4.0, 0.0, 1.0)) * a, 1.0); }`,
    }),
  );
  dust.frustumCulled = false;
  dust.renderOrder = 6;
  scene.add(dust);

  // 스탠드 둘레의 번짐. 후처리 없이 그림 한 장으로 낸다.
  const haloCanvas = Object.assign(document.createElement('canvas'), { width: 128, height: 128 });
  const h = haloCanvas.getContext('2d')!;
  const gradient = h.createRadialGradient(64, 64, 0, 64, 64, 64);
  for (let i = 0; i <= 16; i++) gradient.addColorStop(i / 16, `rgba(255,${Math.round(200 - i * 2)},${Math.round(130 - i * 2)},${(0.7 * (1 - i / 16) ** 3.2).toFixed(4)})`); // 끝이 원으로 끊겨 보이지 않게 천천히 사라진다
  h.fillStyle = gradient;
  h.fillRect(0, 0, 128, 128);
  const halo = new THREE.Sprite(new THREE.SpriteMaterial({ map: new THREE.CanvasTexture(haloCanvas), blending: THREE.AdditiveBlending, depthWrite: false, transparent: true }));
  halo.position.set(0.74, DESK + 0.39, 0.795);
  halo.scale.setScalar(0.75);
  seat.add(halo);

  // ---------- 비와 눈 ----------
  const DROPS = 500;
  const dropAt = Array.from({ length: DROPS }, () => [Math.random() * 10 - 3, Math.random() * 4, -1.9 - Math.random() * 2.4]);
  const dropPosition = new THREE.BufferAttribute(new Float32Array(DROPS * 6), 3);
  const dropGeometry = new THREE.BufferGeometry().setAttribute('position', dropPosition);
  const drops = new THREE.LineSegments(dropGeometry, new THREE.LineBasicMaterial({ color: '#dbe8ff', transparent: true, opacity: 0.45 }));
  const flakes = new THREE.Points(dropGeometry, new THREE.PointsMaterial({ color: '#ffffff', size: 0.04, transparent: true, opacity: 0.9 }));
  drops.frustumCulled = flakes.frustumCulled = false;
  drops.visible = flakes.visible = false;
  drops.renderOrder = flakes.renderOrder = 4;
  scene.add(drops, flakes);

  let now: Light = lightAt(12);
  let shown = now; // 스탠드를 직접 켜고 끈 것까지 더한 빛
  let from = now;
  let to = now;
  let progress = 1;
  let elapsed = 0;

  function apply(next: Light) {
    now = next;
    const light = (shown = lampWish === null ? next : { ...next, lamp: lampWish ? Math.max(next.lamp, 2.8) : 0 });
    skyUniforms.top.value.copy(light.top);
    skyUniforms.bottom.value.copy(light.bottom);
    skyUniforms.night.value = light.night;
    skyUniforms.glow.value.copy(light.sun).multiplyScalar(Math.min(0.5, 0.12 + light.shaft * 0.5));
    skyUniforms.sunAt.value.set(0.5 + light.sunSide * 0.06, 0.42 + light.sunHigh * 0.0105);
    layers[0].body.color.copy(light.city).lerp(light.bottom, 0.45);
    layers[1].body.color.copy(light.city);
    if (campus) layers.forEach((layer, i) => layer.body.color.lerp(new THREE.Color('#ffffff'), (i ? 0.55 : 0.2) * (1 - light.night))); // 나무의 제 색이 보이게
    for (const layer of layers) {
      layer.lights.opacity = light.night;
      layer.lights.color.setScalar(rich ? CITY_GLOW : 1);
    }

    const high = THREE.MathUtils.degToRad(light.sunHigh);
    const side = light.sunSide * 0.75;
    rays.dir.value.set(-Math.sin(side) * Math.cos(high), -Math.sin(high), Math.cos(side) * Math.cos(high)).normalize();
    sun.position.copy(sun.target.position).addScaledVector(rays.dir.value, -6);
    sun.color.copy(light.sun);
    sun.intensity = light.sunPower;
    rays.color.value.copy(light.sun);
    rays.power.value = light.shaft;
    dustUniforms.amount.value = light.dust;
    dustUniforms.lampPower.value = light.lamp / 3;
    room.color.copy(light.room);
    room.groundColor.copy(light.room).multiply(new THREE.Color('#b98f6e'));
    room.intensity = light.roomPower;
    fill.intensity = light.fill;
    lamp.intensity = light.lamp * 0.55;
    screen.intensity = light.screen * 0.07;
    hers.glow.emissiveIntensity = 0.42 + light.screen * 0.3;
    halo.material.opacity = Math.min(1, light.lamp / 3);
    beam.uniforms.power.value = Math.min(1, light.lamp / 3) * (rich ? 0.3 : 0.16);
    // 얇은 천은 뒤에서 오는 빛을 머금는다
    for (const cloth of curtains) {
      cloth.emissive.copy(light.bottom).lerp(light.sun, 0.3);
      cloth.emissiveIntensity = Math.min(0.34, 0.05 + light.sunPower * 0.05);
    }
    const lit = Math.min(1, light.lamp / 1.5);
    bulb.material.color.set('#8d8478').lerp(new THREE.Color('#ffe9c2').multiplyScalar(rich ? 3 : 1), lit);
    for (const one of strung) one.intensity = lit * BULBS.power;
    string.glass.color.set('#d9cdb8').lerp(new THREE.Color('#ffc887').multiplyScalar(rich ? BULBS.glow : 1), lit);
  }
  apply(now);

  return {
    seat,
    chair,
    mine,
    light: () => shown,
    // 받아 온 가구를 놓는다. 받지 못하면 부르지 않으며, 방은 그대로 쓸 수 있다
    furnish(models: Models) {
      for (const { body, shade, x, y, z } of arrange(models, FURNITURE[place])) {
        put(body, x, y, z);
        if (!shade) continue;
        shade.position.set(x, 0.014, z);
        scene.add(shade);
      }
    },
    setRich(value: boolean) {
      rich = value;
      apply(now);
    },
    lampOn: () => shown.lamp > 0.3,
    toggleLamp() {
      lampWish = shown.lamp <= 0.3;
      apply(now);
    },
    // 화면에서 누를 수 있는 물건의 자리
    spots: {
      tasks: seat.localToWorld(new THREE.Vector3(HER_MONITOR.x, HER_MONITOR.y + HER_MONITOR.height / 2 + 0.03, HER_MONITOR.z)),
      mine: seat.localToWorld(new THREE.Vector3(MONITOR.x, MONITOR.y + MONITOR.height / 2 + 0.03, MONITOR.z)),
      music: seat.localToWorld(new THREE.Vector3(0.27, DESK + 0.02, 0.2)),
      lamp: seat.localToWorld(campus ? new THREE.Vector3(0.74, DESK + 0.4, 0.78) : new THREE.Vector3(0.74, DESK + 0.25, 0.615)), // 회사는 모니터가 갓을 가려 관절에 둔다
      window: new THREE.Vector3(0.28, 1.46, WINDOW.z),
    },
    setNote(there: boolean) {
      note.visible = there;
    },
    // 분위기가 바뀌면 3초에 걸쳐 넘어간다
    setTheme(theme: ThemeId, hour: number, instant = false) {
      drops.visible = theme === 'rain';
      flakes.visible = theme === 'snow';
      from = now;
      to = lightAt(hour, theme);
      progress = instant ? 1 : 0;
      if (instant) apply(to);
    },
    update(dt: number, still: boolean) {
      elapsed += dt;
      if (progress < 1) {
        progress = Math.min(1, progress + dt / 3);
        apply(mixLight(from, to, progress * progress * (3 - 2 * progress)));
      }
      dustUniforms.scale.value = canvas.height / 900 * 2;
      if (still) return;
      rays.time.value = breeze.value = elapsed;
      if (!drops.visible && !flakes.visible) return;
      dropAt.forEach((d, i) => {
        d[1] -= (drops.visible ? 6 : 0.45) * dt;
        if (d[1] < 0) d[1] += 4;
        const sway = flakes.visible ? Math.sin(elapsed + i) * 0.08 : 0;
        dropPosition.setXYZ(i * 2, d[0] + sway, d[1], d[2]);
        dropPosition.setXYZ(i * 2 + 1, d[0] + sway, d[1] + (drops.visible ? 0.14 : 0), d[2]);
      });
      dropPosition.needsUpdate = true;
    },
  };
}

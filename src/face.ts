import * as THREE from 'three';
import { VRMExpression, VRMExpressionMorphTargetBind, type VRM } from '@pixiv/three-vrm';
import type { FaceKey } from './emotions.ts';

// VRoid 계열 모델의 세부 모양을 조합해 표준 표정에 없는 얼굴을 만든다.
// 모델 파일은 고치지 않는다. 세부 모양이 없는 모델이면 표준 표정으로 대신한다.
type Recipe = { parts: Record<string, number>; instead: [FaceKey, number][] };
const RECIPES: Partial<Record<FaceKey, Recipe>> = {
  // 한쪽 입꼬리만 올리고 눈을 가늘게 뜬 짓궂은 웃음
  smirk: { parts: { MTH_Fun_Left: 1, EYE_Fun: 0.45, BRW_Fun: 0.5, EYE_Joy_L: 0.12 }, instead: [['relaxed', 0.55]] },
  grin: { parts: { MTH_Fun: 0.9, EYE_Fun: 0.6, BRW_Joy: 0.5 }, instead: [['relaxed', 0.7]] },
  pout: { parts: { MTH_Down: 0.35, MTH_Angry: 0.5, BRW_Angry: 0.4, EYE_Angry: 0.2 }, instead: [['angry', 0.45], ['sad', 0.2]] },
  // 눈을 뜬 채 부드럽게 웃는 얼굴. 눈이 감기지 않아 눈 맞춤이 유지된다
  soft: { parts: { MTH_Fun: 0.8, BRW_Joy: 0.5, EYE_Joy: 0.22 }, instead: [['happy', 0.45]] },
};

export function setupFace(vrm: VRM) {
  const { expressionManager } = vrm;
  const shapes = new Map<string, { mesh: THREE.Mesh; index: number }[]>();
  vrm.scene.traverse((o) => {
    if (!(o instanceof THREE.Mesh) || !o.morphTargetDictionary) return;
    addHalfSmile(o);
    for (const [name, index] of Object.entries(o.morphTargetDictionary as Record<string, number>)) {
      const key = name.replace(/^.*Fcl_/i, '').toLowerCase();
      shapes.set(key, [...(shapes.get(key) ?? []), { mesh: o, index }]);
    }
  });

  const missing = new Map<FaceKey, [FaceKey, number][]>();
  for (const [name, { parts, instead }] of Object.entries(RECIPES) as [FaceKey, Recipe][]) {
    if (!expressionManager || !Object.keys(parts).every((p) => shapes.has(p.toLowerCase()))) {
      missing.set(name, instead);
      continue;
    }
    const expression = new VRMExpression(name);
    for (const [part, weight] of Object.entries(parts))
      for (const { mesh, index } of shapes.get(part.toLowerCase())!) expression.addBind(new VRMExpressionMorphTargetBind({ primitives: [mesh], index, weight }));
    vrm.scene.add(expression);
    expressionManager.registerExpression(expression);
  }
  // 웃는 표정이 입 모양을 덮으면 웃으며 말할 때 입이 멈춘다
  for (const x of expressionManager?.expressions ?? []) x.overrideMouth = 'none';
  const surprised = expressionManager?.getExpression('surprised') ? 'surprised' : 'Surprised'; // VRM 0.x는 이름이 다르다

  return (face: Record<FaceKey, number>) => {
    const value = { ...face };
    for (const [name, instead] of missing) for (const [key, weight] of instead) value[key] = Math.max(value[key], face[name] * weight);
    for (const [key, weight] of Object.entries(value)) expressionManager?.setValue(key === 'surprised' ? surprised : key, weight);
  };
}

// 양쪽이 함께 올라가는 웃는 입에서 한쪽만 남긴 모양을 새로 만든다
function addHalfSmile(mesh: THREE.Mesh) {
  const names = mesh.morphTargetDictionary!;
  const source = Object.keys(names).find((n) => /Fcl_MTH_Fun$/i.test(n));
  const { position } = mesh.geometry.attributes;
  const morphs = mesh.geometry.morphAttributes;
  if (!source || !morphs.position) return;
  const index = names[source];
  for (const attribute of Object.values(morphs)) {
    const half = attribute[index].clone();
    for (let i = 0; i < half.count; i++) {
      const keep = THREE.MathUtils.smoothstep(position.getX(i), -0.008, 0.008);
      const rest = 0.12; // 반대쪽도 아주 조금 움직여야 자연스럽다
      const k = rest + keep * (1 - rest);
      half.setXYZ(i, half.getX(i) * k, half.getY(i) * k, half.getZ(i) * k);
    }
    attribute.push(half);
  }
  const next = morphs.position.length - 1;
  names[source.replace(/MTH_Fun$/i, 'MTH_Fun_Left')] = next;
  mesh.morphTargetInfluences!.push(0);
}

// 볼의 홍조. 얼굴 표면을 앞에서 찾아 그 위에 부드러운 빛을 붙인다.
export function addBlush(vrm: VRM): (amount: number) => void {
  const head = vrm.humanoid.getRawBoneNode('head');
  if (!head) return () => {};
  const canvas = Object.assign(document.createElement('canvas'), { width: 128, height: 64 });
  const g = canvas.getContext('2d')!;
  g.scale(1, 0.5);
  const gradient = g.createRadialGradient(64, 64, 0, 64, 64, 64);
  gradient.addColorStop(0, 'rgba(255,96,104,0.6)');
  gradient.addColorStop(0.5, 'rgba(255,110,116,0.35)');
  gradient.addColorStop(1, 'rgba(255,120,120,0)');
  g.fillStyle = gradient;
  g.fillRect(0, 0, 128, 128);
  const texture = new THREE.CanvasTexture(canvas);
  texture.colorSpace = THREE.SRGBColorSpace;
  const material = new THREE.MeshBasicMaterial({ map: texture, transparent: true, opacity: 0, depthWrite: false, polygonOffset: true, polygonOffsetFactor: -4 });

  const faces: THREE.Object3D[] = [];
  vrm.scene.traverse((o) => {
    if (o instanceof THREE.Mesh && o.morphTargetDictionary) faces.push(o);
  });
  const eyes = (['leftEye', 'rightEye'] as const).map((n) => vrm.humanoid.getRawBoneNode(n)?.getWorldPosition(new THREE.Vector3()));
  for (const eye of eyes) {
    if (!eye) continue;
    const center = head.getWorldPosition(new THREE.Vector3()).x;
    const x = center + (eye.x - center) * 1.5;
    const ray = new THREE.Raycaster(new THREE.Vector3(x, eye.y - 0.036, eye.z + 0.5), new THREE.Vector3(0, 0, -1));
    const hit = ray.intersectObjects(faces, false)[0];
    if (!hit) continue;
    const patch = new THREE.Mesh(new THREE.PlaneGeometry(0.058, 0.034), material);
    patch.position.copy(hit.point).z += 0.004;
    patch.rotation.y = Math.sign(x - center) * 0.5;
    patch.updateMatrixWorld();
    patch.renderOrder = 10;
    head.attach(patch);
  }
  return (amount) => {
    material.opacity = amount * 0.72;
  };
}

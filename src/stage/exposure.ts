import * as THREE from 'three';
import { MToonMaterial, type VRM } from '@pixiv/three-vrm';
import type { Light } from '../light.ts';

type Tone = { material: MToonMaterial; color: THREE.Color; shade: THREE.Color; skin: boolean };

// 만화풍 재질은 밝은 빛에서 하얗게 날아가므로, 빛이 셀수록 사진기처럼 노출을 줄인다.
export class Exposure {
  private tones: Tone[] = [];

  // 그림자 색이 비어 있는 모델도 빛의 방향이 보이게 한다. 파일은 그대로 두고 화면에서만 바꾼다
  watch(model: VRM) {
    const found = new Set<MToonMaterial>();
    model.scene.traverse((o) => {
      if (!(o instanceof THREE.Mesh)) return;
      for (const m of Array.isArray(o.material) ? o.material : [o.material]) if (m instanceof MToonMaterial && !m.isOutline) found.add(m);
    });
    for (const material of found) {
      const [hair, skin, eye, face] = [/hair/i, /skin|face/i, /eye/i, /face/i].map((x) => x.test(material.name));
      if (!eye) {
        material.shadeColorFactor.set(hair ? '#8a6f86' : skin ? '#f3c4b4' : '#c8b3b8');
        material.shadingToonyFactor = hair ? 0.7 : 0.85;
        material.shadingShiftFactor = face ? 0.5 : skin ? 0.15 : -0.05; // 얼굴은 코 그늘이 얼룩처럼 보이지 않게 고르게 밝힌다
        material.parametricRimColorFactor.set(hair ? '#5a4438' : '#2c2420');
        material.parametricRimFresnelPowerFactor = hair ? 3.2 : 5;
        material.parametricRimLiftFactor = 0.02;
        material.rimLightingMixFactor = 1;
      }
      this.tones.push({ material, color: material.color.clone(), shade: material.shadeColorFactor.clone(), skin });
    }
  }

  update({ sunPower, roomPower, fill, lamp, sun }: Light) {
    const exposure = Math.min(0.95, 1.85 / (sunPower * 0.42 + roomPower + fill + lamp * 0.15));
    const bright = Math.max(sun.r, sun.g, sun.b);
    for (const { material, color, shade, skin } of this.tones) {
      // 강한 색의 햇빛이 피부를 누렇게 만들지 않도록 반대색을 조금 섞는다
      const balance = (v: number) => (v / bright) ** (skin ? -0.36 : -0.12);
      const level = exposure * (skin ? 1.15 : 1);
      const k = level / balance(sun.g);
      const [r, g, b] = [balance(sun.r) * k, level, balance(sun.b) * k];
      // 그늘 색도 같이 줄여야 그늘이 밝은 면보다 밝아지지 않는다
      material.color.setRGB(color.r * r, color.g * g, color.b * b);
      material.shadeColorFactor.setRGB(shade.r * r, shade.g * g, shade.b * b);
    }
  }
}

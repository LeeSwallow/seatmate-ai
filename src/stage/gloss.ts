// 윤이 나는 책상. 책상 면을 거울로 삼아 장면을 한 번 더 작게 그리고, 나뭇결 위에 흐리게 비춘다.
import * as THREE from 'three';
import { GLOSS } from '../config/film.ts';

export class Gloss {
  private image = new THREE.WebGLRenderTarget(1, 1, { type: THREE.HalfFloatType, generateMipmaps: true, minFilter: THREE.LinearMipmapLinearFilter });
  private camera = new THREE.PerspectiveCamera();
  private uniforms = { glossMap: { value: this.image.texture }, glossAt: { value: new THREE.Matrix4() }, gloss: { value: 0 } };
  private boards: THREE.Object3D[] = [];
  private height: number;

  constructor(height: number) {
    this.height = height;
  }

  watch(root: THREE.Object3D) {
    root.traverse((o) => {
      if (!(o instanceof THREE.Mesh) || !o.userData.gloss) return;
      this.boards.push(o);
      const material = o.material as THREE.MeshStandardMaterial;
      material.onBeforeCompile = (s) => {
        Object.assign(s.uniforms, this.uniforms);
        s.vertexShader = `varying vec3 glossSpot, glossUp;\n${s.vertexShader}`.replace('#include <project_vertex>', `#include <project_vertex>
          glossSpot = (modelMatrix * vec4(transformed, 1.0)).xyz; glossUp = mat3(modelMatrix) * objectNormal;`);
        s.fragmentShader = `varying vec3 glossSpot, glossUp; uniform sampler2D glossMap; uniform mat4 glossAt; uniform float gloss;\n${s.fragmentShader}`.replace('#include <opaque_fragment>', `
          vec4 mirrored = glossAt * vec4(glossSpot, 1.0);
          vec2 spot = mirrored.xy / mirrored.w;
          float grain = dot(diffuseColor.rgb, vec3(0.333)) / 0.4;
          vec3 shine = vec3(0.0);
          for (int i = -2; i <= 2; i++) shine += min(texture2D(glossMap, spot + vec2(0.0, float(i) * 0.006), ${GLOSS.blur.toFixed(1)}).rgb, vec3(4.0)) * 0.2;
          float slope = 1.0 - abs(normalize(cameraPosition - glossSpot).y);
          outgoingLight += shine * gloss * step(0.9, normalize(glossUp).y) * grain * (${GLOSS.flat.toFixed(2)} + ${GLOSS.graze.toFixed(2)} * slope * slope * slope);
          #include <opaque_fragment>`);
      };
      material.needsUpdate = true;
    });
  }

  set on(value: boolean) {
    this.uniforms.gloss.value = value ? GLOSS.strength : 0;
  }

  render(renderer: THREE.WebGLRenderer, scene: THREE.Scene, eye: THREE.PerspectiveCamera) {
    const { camera, image, height } = this;
    const tall = Math.round(GLOSS.width / eye.aspect);
    if (image.width !== GLOSS.width || image.height !== tall) image.setSize(GLOSS.width, tall);
    const flip = (v: THREE.Vector3) => v.setY(-v.y);
    camera.position.copy(eye.position).setY(2 * height - eye.position.y);
    camera.up.copy(flip(new THREE.Vector3(0, 1, 0).applyQuaternion(eye.quaternion)));
    camera.lookAt(flip(eye.getWorldDirection(new THREE.Vector3())).add(camera.position));
    camera.updateMatrixWorld();
    const p = camera.projectionMatrix.copy(eye.projectionMatrix);
    p.elements[8] *= -1; // 거울 속에서는 좌우가 바뀐다
    this.uniforms.glossAt.value.set(0.5, 0, 0, 0.5, 0, 0.5, 0, 0.5, 0, 0, 0.5, 0.5, 0, 0, 0, 1).multiply(p).multiply(camera.matrixWorldInverse);

    // 책상 아래에 있는 것은 비치지 않게 책상 면에서 자른다
    const plane = new THREE.Plane(new THREE.Vector3(0, 1, 0), -height).applyMatrix4(camera.matrixWorldInverse);
    const clip = new THREE.Vector4(plane.normal.x, plane.normal.y, plane.normal.z, plane.constant);
    const q = new THREE.Vector4((Math.sign(clip.x) + p.elements[8]) / p.elements[0], (Math.sign(clip.y) + p.elements[9]) / p.elements[5], -1, (1 + p.elements[10]) / p.elements[14]);
    clip.multiplyScalar(2 / clip.dot(q));
    p.elements[2] = clip.x;
    p.elements[6] = clip.y;
    p.elements[10] = clip.z + 1;
    p.elements[14] = clip.w;
    camera.projectionMatrixInverse.copy(p).invert();

    const shadows = renderer.shadowMap.autoUpdate;
    renderer.shadowMap.autoUpdate = false;
    for (const b of this.boards) b.visible = false;
    renderer.setRenderTarget(image);
    renderer.clear();
    renderer.render(scene, camera);
    renderer.setRenderTarget(null);
    for (const b of this.boards) b.visible = true;
    renderer.shadowMap.autoUpdate = shadows;
  }
}

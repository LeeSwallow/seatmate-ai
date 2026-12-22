// 렌즈와 필름. 초점 밖의 창밖을 흐리고, 밝은 곳을 번지게 하고, 마지막에 색을 다듬는다.
import * as THREE from 'three';
import { FullScreenQuad } from 'three/addons/postprocessing/Pass.js';
import { FILM } from '../config/film.ts';

export type Lens = { focus: number; blur: number; night: number }; // 초점 거리(미터), 배경 흐림(0~1), 밤(0~1)

const VERTEX = 'varying vec2 at; void main(){ at = uv; gl_Position = vec4(position.xy, 1.0, 1.0); }';
const pass = (uniforms: Record<string, unknown>, fragmentShader: string, extra: THREE.ShaderMaterialParameters = {}) =>
  new THREE.ShaderMaterial({
    uniforms: Object.fromEntries(Object.entries(uniforms).map(([name, value]) => [name, { value }])),
    vertexShader: VERTEX, fragmentShader, depthTest: false, depthWrite: false, ...extra,
  });
const target = () => new THREE.WebGLRenderTarget(1, 1, { type: THREE.HalfFloatType, depthBuffer: false });

// 화면의 깊이로 얼마나 흐릴지 정한다. 0은 또렷함
const COC = `
  uniform sampler2D depth; uniform float near, far, focus, amount;
  float coc(vec2 p){
    float d = texture2D(depth, p).x;
    float z = near * far / (far - d * (far - near));
    return amount * smoothstep(focus * ${FILM.focus.start.toFixed(2)}, focus * ${FILM.focus.start.toFixed(2)} + ${FILM.focus.range.toFixed(2)}, z);
  }`;

export class Film {
  private shot = new THREE.WebGLRenderTarget(1, 1, { type: THREE.HalfFloatType, samples: 4, depthTexture: new THREE.DepthTexture(1, 1) });
  private soft = target();
  private disc = target();
  private glow = Array.from({ length: FILM.bloom.levels }, target);
  private quad = new FullScreenQuad();

  // 흐린 곳만 모은다. 또렷한 사람의 색이 배경으로 새지 않는다
  private gather = pass({ image: null, depth: null, near: 0, far: 0, focus: 0, amount: 0, step: new THREE.Vector2() }, `varying vec2 at; uniform sampler2D image; uniform vec2 step; ${COC}
    void main(){ vec3 sum = vec3(0.0); float total = 0.0, most = 0.0;
      for (int i = 0; i < 4; i++) { vec2 p = at + step * (vec2(mod(float(i), 2.0), floor(float(i) / 2.0)) - 0.5);
        float c = coc(p); sum += min(texture2D(image, p).rgb, vec3(12.0)) * (c + 0.0001); total += c + 0.0001; most = max(most, c); }
      gl_FragColor = vec4(sum / total, most); }`);
  // 조리개 모양의 원으로 펼친다. 작은 불빛이 동그랗게 번진다
  private lens = pass({ image: null, radius: new THREE.Vector2() }, `varying vec2 at; uniform sampler2D image; uniform vec2 radius;
    void main(){ vec4 here = texture2D(image, at); vec3 sum = here.rgb * 0.02; float total = 0.02;
      for (int i = 0; i < ${FILM.taps}; i++) { float n = float(i) + 0.5; float r = sqrt(n / ${FILM.taps.toFixed(1)}); float a = n * 2.39996;
        vec4 s = texture2D(image, at + vec2(cos(a), sin(a)) * r * radius * max(here.a, 0.02));
        float w = s.a * (1.0 + 0.6 * max(s.r, max(s.g, s.b))); sum += s.rgb * w; total += w; }
      gl_FragColor = vec4(sum / total, here.a); }`);
  // 점으로 펼친 자국을 한 번 더 메워, 불빛이 꽃잎이 아니라 동그랗게 보이게 한다
  private fill = pass({ image: null, radius: new THREE.Vector2() }, `varying vec2 at; uniform sampler2D image; uniform vec2 radius;
    void main(){ vec4 here = texture2D(image, at); vec3 sum = here.rgb; float total = 1.0;
      for (int i = 0; i < 12; i++) { float a = float(i) * 2.0944 + (i > 5 ? 0.5236 : 0.0); float r = i > 5 ? 0.34 : 0.18; if (i > 2 && i < 6) a += 1.0472; if (i > 8) a += 1.0472;
        vec4 s = texture2D(image, at + vec2(cos(a), sin(a)) * r * radius * here.a); sum += s.rgb * s.a; total += s.a; }
      gl_FragColor = vec4(sum / total, here.a); }`);
  private bright = pass({ image: null, floor: 0 }, `varying vec2 at; uniform sampler2D image; uniform float floor;
    void main(){ vec3 c = min(texture2D(image, at).rgb, vec3(12.0)); float top = max(c.r, max(c.g, c.b));
      gl_FragColor = vec4(c * smoothstep(floor, floor + 0.5, top), 1.0); }`);
  private spread = pass({ image: null, step: new THREE.Vector2() }, `varying vec2 at; uniform sampler2D image; uniform vec2 step;
    void main(){ vec3 c = texture2D(image, at).rgb * 4.0;
      for (int i = 0; i < 4; i++) c += texture2D(image, at + step * (vec2(mod(float(i), 2.0), floor(float(i) / 2.0)) * 2.0 - 1.0)).rgb * 2.0;
      c += texture2D(image, at + step * vec2(2.0, 0.0)).rgb + texture2D(image, at - step * vec2(2.0, 0.0)).rgb + texture2D(image, at + step * vec2(0.0, 2.0)).rgb + texture2D(image, at - step * vec2(0.0, 2.0)).rgb;
      gl_FragColor = vec4(c / 16.0, 1.0); }`);
  private gather2 = this.spread.clone(); // 작은 그림에서 큰 그림으로 되돌리며 더한다
  private print = pass({ image: null, soft: null, glow: null, depth: null, near: 0, far: 0, focus: 0, amount: 0, shine: 0, night: 0, time: 0, aspect: 1 }, `varying vec2 at; uniform sampler2D image, soft, glow; uniform float shine, night, time, aspect; ${COC}
    float hash(vec2 p){ return fract(sin(dot(p, vec2(12.9898, 78.233)) + time) * 43758.5453); }
    void main(){
      vec3 c = mix(texture2D(image, at).rgb, texture2D(soft, at).rgb, smoothstep(0.02, 0.3, coc(at)));
      c += texture2D(glow, at).rgb * shine;
      float l = dot(c, vec3(0.2126, 0.7152, 0.0722));
      c = mix(vec3(l), c, ${FILM.grade.saturation.toFixed(2)});
      vec3 low = clamp(c, 0.0, 1.0);
      c += (low * low * (3.0 - 2.0 * low) - low) * mix(${FILM.grade.contrast.toFixed(2)}, 0.12, night); // 낮의 뿌연 기운을 걷는다
      c *= mix(mix(vec3(1.0), vec3(0.93, 0.97, 1.1), night), vec3(1.03, 1.0, 0.965), smoothstep(0.02, 0.55, l)); // 그늘은 차게, 밝은 곳은 따뜻하게
      vec2 v = (at - vec2(0.5, 0.52)) * vec2(mix(1.0, aspect, 0.35), 1.0);
      c *= 1.0 - mix(${FILM.grade.vignette.day.toFixed(2)}, ${FILM.grade.vignette.night.toFixed(2)}, night) * smoothstep(0.32, 0.95, length(v));
      c = mix(c, 0.78 + 0.22 * (1.0 - exp(-(c - 0.78) / 0.22)), step(0.78, c)); // 하얗게 날아가지 않게 눌러 준다
      gl_FragColor = vec4(c, 1.0);
      #include <colorspace_fragment>
      gl_FragColor.rgb += (hash(at * 731.0) - 0.5) * ${FILM.grade.grain.toFixed(4)};
    }`);

  // 장면이 그려지는 곳. 셰이더를 미리 준비할 때 같은 조건으로 만들려고 쓴다
  get stage() {
    return this.shot;
  }

  resize(width: number, height: number) {
    this.shot.setSize(width, height);
    for (const t of [this.soft, this.disc]) t.setSize(Math.ceil(width / 2), Math.ceil(height / 2));
    this.glow.forEach((t, i) => t.setSize(Math.max(2, width >> (i + 2)), Math.max(2, height >> (i + 2))));
  }

  render(renderer: THREE.WebGLRenderer, scene: THREE.Scene, camera: THREE.PerspectiveCamera, lens: Lens, time: number) {
    const { shot, soft, disc, glow } = this;
    const draw = (material: THREE.ShaderMaterial, to: THREE.WebGLRenderTarget | null) => {
      this.quad.material = material;
      renderer.setRenderTarget(to);
      this.quad.render(renderer);
    };
    const set = (material: THREE.ShaderMaterial, values: Record<string, unknown>) => {
      for (const [name, value] of Object.entries(values)) material.uniforms[name].value = value;
    };
    const view = { depth: shot.depthTexture, near: camera.near, far: camera.far, focus: lens.focus, amount: lens.blur };
    renderer.setRenderTarget(shot);
    renderer.clear();
    renderer.render(scene, camera);

    const { width, height } = shot;
    const auto = renderer.autoClear;
    renderer.autoClear = false;
    set(this.gather, { image: shot.texture, ...view });
    this.gather.uniforms.step.value.set(1 / width, 1 / height);
    draw(this.gather, soft);
    set(this.lens, { image: soft.texture });
    this.lens.uniforms.radius.value.set((FILM.radius * height) / width, FILM.radius);
    draw(this.lens, disc);
    set(this.fill, { image: disc.texture });
    this.fill.uniforms.radius.value.copy(this.lens.uniforms.radius.value);
    draw(this.fill, soft);

    set(this.bright, { image: shot.texture, floor: FILM.bloom.floor });
    draw(this.bright, glow[0]);
    const move = (material: THREE.ShaderMaterial, from: THREE.WebGLRenderTarget, to: THREE.WebGLRenderTarget) => {
      material.uniforms.image.value = from.texture;
      material.uniforms.step.value.set(1 / from.width, 1 / from.height);
      draw(material, to);
    };
    for (let i = 1; i < glow.length; i++) move(this.spread, glow[i - 1], glow[i]);
    this.gather2.blending = THREE.AdditiveBlending;
    for (let i = glow.length - 1; i > 0; i--) move(this.gather2, glow[i], glow[i - 1]);

    const shine = THREE.MathUtils.lerp(FILM.bloom.day, FILM.bloom.night, lens.night);
    set(this.print, { image: shot.texture, soft: soft.texture, glow: glow[0].texture, ...view, shine, night: lens.night, time: time % 10, aspect: width / height });
    draw(this.print, null);
    renderer.autoClear = auto;
  }
}

import assert from 'node:assert/strict';
import test from 'node:test';
import * as THREE from 'three';
import { FIT, HEAD, SHOTS, type Shot } from '../src/config/camera.ts';
import { fit, follow } from '../src/stage/framing.ts';

const head = new THREE.Vector3(...HEAD);
const shots = (Object.keys(SHOTS) as Shot[]).filter((name) => name !== 'monitor'); // 내 모니터는 화면을 채우는 거리를 따로 계산한다

// 꼭 보여야 하는 것이 화면 좌우 안에 들어오고 남는 너비(미터). 음수면 잘린 것이다
function room(name: Shot, aspect: number) {
  const { keep } = SHOTS[name];
  const { from, to, fov } = fit(SHOTS[name], aspect, head);
  const view = to.clone().sub(from).normalize();
  const right = view.clone().cross(new THREE.Vector3(0, 1, 0)).normalize();
  const center = (keep.on === 'head' ? head.clone() : new THREE.Vector3(...keep.on)).sub(from);
  const half = center.dot(view) * Math.tan(THREE.MathUtils.degToRad(fov / 2)) * aspect;
  return half - Math.abs(center.dot(right)) - keep.width / 2;
}

test('가로 화면에서는 적어 둔 구도를 그대로 쓴다', () => {
  for (const aspect of [16 / 9, 1470 / 813, 21 / 9])
    for (const name of shots) {
      const { from, to, fov } = fit(SHOTS[name], aspect, head);
      assert.deepEqual([...from, ...to, fov].map((v) => +v.toFixed(4)), [...SHOTS[name].from, ...SHOTS[name].to, SHOTS[name].fov], `${name} ${aspect.toFixed(2)}`);
    }
});

test('세로 화면에서도 꼭 보여야 하는 것이 잘리지 않는다', () => {
  for (const aspect of [390 / 844, 9 / 16, 3 / 4, 1])
    for (const name of shots) assert.ok(room(name, aspect) > -0.001, `${name} ${aspect.toFixed(2)}: ${room(name, aspect).toFixed(3)}m`);
});

test('얼굴을 보는 구도는 화각을 넓히지 않고 물러선다', () => {
  for (const name of shots) {
    const { fov } = fit(SHOTS[name], 390 / 844, head);
    if (SHOTS[name].keep.on === 'head') assert.equal(fov, SHOTS[name].fov, name);
    else assert.ok(fov <= FIT.widest + 0.001, name);
  }
});

test('숨 쉬거나 끄덕이는 만큼은 카메라가 따라가지 않는다', () => {
  const anchor = head.clone();
  for (let i = 0; i < 60; i++) follow(anchor, head.clone().add(new THREE.Vector3(Math.sin(i) * 0.01, Math.cos(i) * 0.012, 0)), FIT.slack);
  assert.deepEqual(anchor.toArray(), head.toArray());
});

test('고개가 크게 움직이면 여유만큼 뒤에서 따라간다', () => {
  const anchor = head.clone();
  const moved = head.clone().add(new THREE.Vector3(0.1, -0.2, 0.05));
  follow(anchor, moved, FIT.slack);
  assert.ok(Math.abs(anchor.distanceTo(moved) - FIT.slack) < 1e-9);
  follow(anchor, moved, FIT.slack);
  assert.ok(Math.abs(anchor.distanceTo(moved) - FIT.slack) < 1e-9, '멈춘 뒤에는 더 움직이지 않는다');
});

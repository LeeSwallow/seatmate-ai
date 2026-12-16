// 장소마다 다른 책상 위 화면. 회사는 모니터, 대학교는 받침에 세운 태블릿이다.
// 카메라와 하린의 시선이 같은 값을 보므로, 화면을 만들기 전에 한 번만 바꿔 둔다. 장소를 옮기면 앱을 새로 연다
import type { Place } from '../../shared/place.ts';
import { MONITOR, SHOTS } from './camera.ts';
import { DESK, HER_MONITOR } from './desk.ts';
import { LOOKS } from './poses.ts';

const TABLET = { width: 0.32, height: 0.2, lift: 0.125 }; // lift: 책상에서 화면 가운데까지

export function furnish(place: Place) {
  if (place !== 'campus') return;
  const { width, height, lift } = TABLET;
  const y = DESK + lift;
  Object.assign(MONITOR, { width, height, y, z: 0.5 });
  Object.assign(HER_MONITOR, { width, height, y, z: 0.62 });
  Object.assign(SHOTS.monitor, { label: '내 태블릿', from: [0, y, -MONITOR.x], to: [0.5, y, -MONITOR.x] });
  Object.assign(LOOKS.work, { label: '하린 태블릿', at: [0, y, 0.61] });
}

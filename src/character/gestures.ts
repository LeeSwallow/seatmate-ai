import type { Gesture } from '../../shared/rules.ts';
import { BEATS, GESTURES } from '../config/poses.ts';
import { Machine } from '../core/machine.ts';
import type { MachineManager } from '../core/manager.ts';

// 몸짓은 정해진 시간 동안만 이어지고 저절로 쉬는 자세로 돌아온다.
export class GesturePlayer {
  readonly machine: Machine<'rest' | 'play', 'PLAY' | 'STOP'>;
  current: Gesture = 'none';

  constructor(machines: MachineManager) {
    this.machine = machines.add(new Machine<'rest' | 'play', 'PLAY' | 'STOP'>('gesture', '몸짓', 'rest', {
      rest: { label: '쉬는 자세', on: { PLAY: 'play' } },
      play: { label: '몸짓 중', on: { PLAY: 'play', STOP: 'rest' }, after: { time: () => GESTURES[this.current].time ?? 0, to: 'rest' } },
    }));
    this.machine.onChange(({ to }) => {
      if (to === 'rest') this.current = 'none';
    });
  }

  play(name: Gesture) {
    if (name === 'none') return void this.machine.send('STOP');
    this.current = name;
    this.machine.send('PLAY');
  }

  // 손 흔들기, 끄덕이기처럼 되풀이하는 움직임의 지금 값. 처음과 끝은 0에서 부드럽게 이어진다
  beat(name: keyof typeof BEATS) {
    if (this.current !== name) return 0;
    const { speed, size } = BEATS[name];
    const left = (GESTURES[name].time ?? 0) - this.machine.time;
    return Math.sin(this.machine.time * speed) * size * Math.min(1, this.machine.time * 5, Math.max(0, left) * 5);
  }
}

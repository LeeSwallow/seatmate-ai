import { LOOKS, type Look } from '../config/poses.ts';
import { GAZE } from '../config/motion.ts';
import { Machine } from '../core/machine.ts';
import type { MachineManager } from '../core/manager.ts';

type State = 'meet' | 'drift' | 'screen' | 'glance' | 'caught';
type Event = 'WORK' | 'FACE' | 'NOTICE';

// 어디를 보는가. 씬이 시선을 정하면(directed) 쉬는 눈짓보다 먼저다.
export class Gaze {
  readonly machine: Machine<State, Event>;
  directed: Look | null = null;
  current: Look = 'user';
  held = 0; // 같은 곳을 본 시간
  private restAt: Look = 'away';

  constructor(machines: MachineManager) {
    this.machine = machines.add(new Machine<State, Event>('gaze', '시선', 'meet', {
      meet: { label: '눈 맞춤', on: { WORK: 'screen' }, after: { time: GAZE.meet, to: 'drift' } },
      drift: { label: '딴 데 보기', on: { WORK: 'screen', FACE: 'meet' }, after: { time: GAZE.drift, to: 'meet' } },
      screen: { label: '일 보기', on: { FACE: 'meet' }, after: { time: GAZE.untilGlance, to: 'glance' } },
      glance: { label: '힐끔', on: { FACE: 'meet', NOTICE: 'caught' }, after: { time: GAZE.glance, to: 'screen' } },
      caught: { label: '눈 마주침', on: { FACE: 'meet' }, after: { time: GAZE.caught, to: 'screen' } },
    }));
    this.machine.onChange(({ to }) => {
      if (to === 'drift') this.restAt = Math.random() < 0.6 ? 'away' : 'tasks';
    });
  }

  get atWork() {
    return this.machine.is('screen');
  }

  get look() {
    return LOOKS[this.current];
  }

  // 쉬는 눈짓은 눈만 움직인다. 고개와 몸까지 따라가면 계속 흔들려 보인다
  get body() {
    return LOOKS[this.machine.is('drift') && this.current === this.restAt && !this.directed ? 'user' : this.current];
  }

  update(dt: number, { shy, busy, typing = false }: { shy: boolean; busy: boolean; typing?: boolean }) {
    if (busy && this.machine.is('drift')) this.machine.send('FACE'); // 말하거나 몸짓하는 동안은 딴 데를 보지 않는다
    if (!(busy && this.machine.is('meet'))) this.machine.update(dt);
    const wanted = this.machine.is('screen') ? (typing ? 'keys' : 'work') : (this.directed ?? (shy ? 'away' : this.machine.is('drift') ? this.restAt : 'user'));
    this.held = wanted === this.current ? this.held + dt : 0;
    this.current = wanted;
  }
}

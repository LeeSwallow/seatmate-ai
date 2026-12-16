import { ARMS, FINGERS, type Arm, type Finger } from '../config/poses.ts';
import { SPEED, TYPE } from '../config/motion.ts';
import { Machine } from '../core/machine.ts';
import type { MachineManager } from '../core/manager.ts';
import { springs } from '../core/spring.ts';

const between = ([min, max]: number[]) => min + Math.random() * (max - min);

// 손가락으로 하나씩 친다. 몇 글자를 이어 치고, 멈추고, 가끔 화면을 읽는다.
export class Typist {
  readonly machine: Machine<'off' | 'burst' | 'gap' | 'read', 'START' | 'STOP' | 'READ'>;
  scan = 0; // 화면을 읽는 눈의 좌우 위치
  readonly reach = springs('right', 'left'); // 손이 좌우로 옮겨 다니는 정도
  private aim: Record<Arm, number> = { right: 0, left: 0 };
  private pressed: Partial<Record<`${Arm}${Finger}`, number>> = {};
  private clock = 0;
  private next = 0;

  constructor(machines: MachineManager) {
    const { burst, gap, read } = TYPE;
    this.machine = machines.add(new Machine<'off' | 'burst' | 'gap' | 'read', 'START' | 'STOP' | 'READ'>('typing', '타자', 'off', {
      off: { label: '손 뗌', on: { START: 'gap' } },
      burst: { label: '치는 중', on: { STOP: 'off', READ: 'read' }, after: { time: burst as [number, number], to: 'gap' } },
      gap: { label: '잠깐 멈춤', on: { STOP: 'off', READ: 'read' }, after: { time: gap as [number, number], to: 'burst' } },
      read: { label: '화면 읽기', on: { STOP: 'off' }, after: { time: read as [number, number], to: 'burst' } },
    }));
    this.machine.onChange(({ from, to }) => {
      if (to === 'gap' || to === 'read') this.scan = (Math.random() - 0.5) * TYPE.scan;
      if (from === 'burst' && to === 'gap' && Math.random() < TYPE.readChance) this.machine.send('READ');
    });
  }

  update(dt: number, on: boolean) {
    this.clock += dt;
    this.machine.send(on ? 'START' : 'STOP');
    this.machine.update(dt);
    if (this.machine.is('burst') && this.clock >= this.next) this.strike();
    for (const arm of ARMS) this.reach[arm].to(on ? this.aim[arm] : 0, SPEED.reach, dt);
  }

  // 글쇠를 치려고 손가락을 든 정도. 0에서 1까지 올라갔다가 내려치며 돌아온다
  press(arm: Arm, finger: Finger) {
    const t = (this.clock - (this.pressed[`${arm}${finger}`] ?? -1)) / TYPE.press;
    return t < 1 ? Math.sin(Math.PI * t) : 0;
  }

  private strike() {
    const arm = ARMS[Math.random() < 0.5 ? 0 : 1];
    let roll = Math.random();
    const finger = FINGERS.find((_, i) => (roll -= TYPE.fingers[i]) < 0) ?? 'Index';
    this.pressed[`${arm}${finger}`] = this.clock;
    this.aim[arm] = (Math.random() - 0.5) * TYPE.reach;
    this.next = this.clock + between(TYPE.key);
  }
}

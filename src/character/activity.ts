import { Machine } from '../core/machine.ts';
import type { MachineManager } from '../core/manager.ts';

export type ActivityState = 'idle' | 'talking' | 'working' | 'answering';
type Event = 'WORK' | 'REST' | 'SPEAK' | 'HUSH';

// 하린이 지금 무엇을 하는가. 일하다가 말하면 대답이 끝난 뒤 다시 일로 돌아간다.
export const createActivity = (machines: MachineManager) =>
  machines.add(new Machine<ActivityState, Event>('activity', '하는 일', 'idle', {
    idle: { label: '쉬는 중', on: { WORK: 'working', SPEAK: 'talking' } },
    talking: { label: '말하는 중', on: { HUSH: 'idle', WORK: 'answering' } },
    working: { label: '일하는 중', on: { REST: 'idle', SPEAK: 'answering' } },
    answering: { label: '일하다 대답', on: { HUSH: 'working', REST: 'talking' } },
  }));

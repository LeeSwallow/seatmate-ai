import type { Change, Machine } from './machine.ts';

export type Log = Change & { at: number };
const KEEP = 200;

// 화면의 모든 상태 머신이 모이는 곳. 디버그 패널은 여기만 보고 조작한다.
export class MachineManager {
  readonly log: Log[] = [];
  private machines = new Map<string, Machine>();
  private listeners = new Set<(entry: Log) => void>();

  add<S extends string, E extends string>(machine: Machine<S, E>): Machine<S, E> {
    if (this.machines.has(machine.name)) throw new Error(`이름이 겹치는 상태 머신: ${machine.name}`);
    this.machines.set(machine.name, machine as unknown as Machine);
    machine.onChange((change) => {
      const entry = { ...change, at: Date.now() };
      this.log.push(entry);
      if (this.log.length > KEEP) this.log.shift();
      for (const listener of this.listeners) listener(entry);
    });
    return machine;
  }

  get all() {
    return [...this.machines.values()];
  }

  get(name: string) {
    return this.machines.get(name);
  }

  onChange(listener: (entry: Log) => void) {
    this.listeners.add(listener);
    return () => this.listeners.delete(listener);
  }
}

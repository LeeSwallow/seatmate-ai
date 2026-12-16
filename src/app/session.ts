import type { Session as Span } from '../../shared/data.ts';
import { affectionFor } from '../../shared/rules.ts';
import type { Bus } from '../core/bus.ts';
import type { MachineManager } from '../core/manager.ts';
import { judge } from '../notes.ts';
import { recordFocus } from '../store.ts';
import type { AppEvents } from './events.ts';
import { sessionMachine, type SessionState } from './machines.ts';
import type { Records } from './records.ts';
import type { TaskList } from './task-list.ts';

export type Mode = 'idle' | 'focus' | 'break';
const MODE: Record<SessionState, Mode> = { idle: 'idle', focus: 'focus', quitting: 'focus', wrapup: 'break', rest: 'break' };

// 뽀모도로. 시간은 records.state.session에 저장되어 새로고침해도 이어진다.
export class Session {
  readonly machine;
  private minute: number; // 1분의 길이(ms)
  private minutes: number | null = null;
  private records: Records;
  private tasks: TaskList;
  private bus: Bus<AppEvents>;

  constructor(records: Records, tasks: TaskList, bus: Bus<AppEvents>, machines: MachineManager, minute: number) {
    this.records = records;
    this.tasks = tasks;
    this.bus = bus;
    this.minute = minute;
    const going = records.state.session?.mode;
    this.machine = machines.add(sessionMachine(going === 'focus' ? 'focus' : going === 'break' ? 'rest' : 'idle'));
    this.machine.onChange(({ from, to }) => this.enter(from, to));
  }

  get mode(): Mode {
    return MODE[this.machine.state];
  }
  get span(): Span | null {
    return this.records.state.session;
  }
  // 남은 시간(초)과 지나온 비율
  get left() {
    const span = this.span;
    const ms = span ? Math.max(0, span.end - Date.now()) : 0;
    return { seconds: Math.ceil(ms / (this.minute / 60)), ratio: span ? 1 - ms / (span.minutes * this.minute) : 0 };
  }

  start(minutes = this.records.state.minutes) {
    if (!this.machine.can('START')) return;
    this.minutes = minutes;
    this.bus.emit('cutIn');
    this.machine.send('START');
  }

  // 한 번 누르면 되묻고, 또 누르면 그만둔다
  quit() {
    if (this.machine.is('focus')) return void this.machine.send('ARM');
    if (!this.machine.is('quitting')) return;
    this.bus.emit('cutIn');
    this.machine.send('QUIT');
  }

  // 이야기가 다 끝났다. 그사이 새로 시작했으면 아무 일도 없다
  settle(own: Span | null) {
    if (own && own === this.span) this.machine.send('SETTLED');
  }

  tick() {
    if (this.span && this.span.end <= Date.now()) this.machine.send(this.mode === 'focus' ? 'DONE' : 'END');
  }

  private enter(from: SessionState, to: SessionState) {
    const [was, now] = [MODE[from], MODE[to]];
    if (was === now) return this.bus.emit('change');
    if (now === 'focus') this.beginFocus();
    else if (now === 'break') this.beginBreak(was === 'focus');
    else this.end(was);
  }

  private beginFocus() {
    const { state } = this.records;
    const minutes = this.minutes ?? state.minutes;
    this.minutes = null;
    // 적어 둔 일이면 이어서 하고, 처음 보는 일이면 할 일에 올린다
    const text = this.tasks.goal;
    const task = text ? (this.tasks.open.find((t) => t.text === text) ?? this.tasks.add(text, 'user')) : null;
    state.session = this.make('focus', minutes, task?.id ?? null);
    this.records.commit();
    this.bus.emit('focusStart');
  }

  private beginBreak(finished: boolean) {
    const { state } = this.records;
    const { minutes = state.minutes, taskId = null } = state.session ?? {};
    state.session = this.make('break', state.breakMinutes, taskId);
    if (!finished) return this.records.commit();
    recordFocus(state, minutes, taskId);
    judge(state, { focused: minutes });
    this.records.addAffection(affectionFor(minutes));
    this.bus.emit('cutIn');
    this.bus.emit('focusDone', { minutes, taskId });
  }

  private end(was: Mode) {
    // 그만둬도 지는 게 아니다. 쪽지는 접힌 채로 남는다
    this.records.state.session = null;
    this.records.commit();
    this.bus.emit(was === 'focus' ? 'focusQuit' : 'breakEnd');
  }

  private make(mode: Span['mode'], minutes: number, taskId: string | null): Span {
    return { mode, start: Date.now(), end: Date.now() + minutes * this.minute, minutes, taskId };
  }
}

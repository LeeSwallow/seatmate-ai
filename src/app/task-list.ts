import { TASK_LENGTH, cleanText } from '../../shared/commands.ts';
import { dayKey, type Task } from '../../shared/data.ts';
import type { TaskActions } from '../board.ts';
import type { Bus } from '../core/bus.ts';
import { $, toast } from '../dom.ts';
import { judge, openTasks } from '../notes.ts';
import { clockName, dayName } from '../panels.ts';
import { addDays, boardOf, dayOf, isLater, moveBefore, newTask, setPlan, type Column, type Plan } from '../tasks.ts';
import type { AppEvents } from './events.ts';
import type { Records } from './records.ts';

export const whenName = ({ due, at }: Plan) => [due ? dayName(due) : at ? '오늘' : '', at ? clockName(at) : ''].filter(Boolean).join(' ');

// 하린과 함께 쓰는 할 일 목록. 사용자도 하린도 같은 함수로 고친다.
export class TaskList {
  private records: Records;
  private bus: Bus<AppEvents>;

  constructor(records: Records, bus: Bus<AppEvents>) {
    this.records = records;
    this.bus = bus;
  }

  private get state() {
    return this.records.state;
  }

  get open() {
    return openTasks(this.state);
  }

  find(id: string | null | undefined) {
    return this.state.tasks.find((t) => t.id === id);
  }

  // 이번 집중에 할 일. 시작 바의 입력칸이다
  get goal() {
    return cleanText($('goal').value, TASK_LENGTH);
  }
  set goal(text: string) {
    $('goal').value = text;
  }

  // 하린이 읽어 주는 남은 일. 날짜를 물었으면 그날 것만
  listed(due?: string): Task[] {
    const { today, later } = boardOf(this.state);
    return [...today, ...later].filter((t) => !due || dayOf(t) === due);
  }

  add(raw: string, by: Task['by'], plan: Plan = {}): Task | null {
    const text = cleanText(raw, TASK_LENGTH);
    const task = newTask(text, by, plan);
    if (!text || this.open.some((t) => t.text === text && (t.due ?? '') === (task.due ?? ''))) return null;
    this.state.tasks.push(task);
    this.records.commit();
    if (by === 'harin') toast(`하린이 할 일 추가: ${text}${whenName(plan) && ` (${whenName(plan)})`}`, () => this.remove(task));
    return task;
  }

  // 입력창에서 적은 할 일. 이미 있으면 알려 준다
  addFrom(input: HTMLInputElement, plan?: Plan): Task | null {
    if (!input.value.trim()) return null;
    const task = this.add(input.value, 'user', plan);
    if (task) input.value = '';
    else toast('이미 있는 할 일입니다', undefined, 'now');
    return task;
  }

  move(id: string, { due, at }: Plan): boolean {
    const task = this.open.find((t) => t.id === id);
    if (!task) return false;
    const before = { due: task.due, at: task.at };
    const put = (plan: Plan) => {
      setPlan(task, plan);
      this.records.commit();
    };
    put({ due, at: at ?? task.at });
    toast(`하린이 날짜 변경: ${task.text} (${whenName(task)})`, () => put(before));
    return true;
  }

  finish(id: string): boolean {
    const task = this.open.find((t) => t.id === id);
    if (!task) return false;
    const note = structuredClone(this.state.note);
    task.done = Date.now();
    if (this.goal === task.text) this.goal = '';
    judge(this.state, { finished: id });
    this.records.commit();
    toast(`완료됨: ${task.text}`, () => {
      const same = this.find(id);
      if (same) same.done = null;
      if (this.state.note) this.state.note = note;
      this.records.commit();
    });
    return true;
  }

  remove(task: Task) {
    this.state.tasks = this.state.tasks.filter((t) => t.id !== task.id);
    if (this.state.note?.taskId === task.id && !this.state.note.result) this.state.note = null;
    if (this.goal === task.text) this.goal = '';
    this.records.commit();
  }

  // 카드에서 누르는 것들
  readonly actions: TaskActions = {
    toggle: (task) => {
      if (!task.done) {
        this.finish(task.id);
        return this.bus.emit('checked');
      }
      task.done = null;
      this.records.commit();
    },
    choose: (task) => {
      this.goal = this.goal === task.text ? '' : task.text;
      this.bus.emit('change');
    },
    edit: (task, text, plan) => {
      const name = cleanText(text, TASK_LENGTH);
      if (name) {
        if (this.goal === task.text) this.goal = name;
        task.text = name;
      }
      setPlan(task, plan);
      this.records.commit();
    },
    place: (id, column, before) => this.place(id, column, before),
    remove: (task) => {
      const at = this.state.tasks.indexOf(task);
      this.remove(task);
      toast(`삭제됨: ${task.text}`, () => {
        this.state.tasks.splice(at, 0, task);
        this.records.commit();
      });
    },
  };

  private place(id: string, column: Column, before: string | null) {
    const task = this.find(id);
    if (!task) return;
    if (column === 'done') return void this.finish(id);
    if (column === 'today') {
      if (isLater(task)) setPlan(task, { at: task.at });
      moveBefore(this.state, id, before);
    } else if (!isLater(task)) setPlan(task, { due: addDays(dayKey(), 1), at: task.at }); // 날짜는 카드를 펼쳐 고친다
    this.records.commit();
  }
}

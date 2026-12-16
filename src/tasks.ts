// 할 일을 나누고 옮기는 규칙. 날짜가 없는 일은 오늘 할 일이다.
import { dayKey, newId, type State, type Task } from '../shared/data.ts';

export type Plan = { due?: string; at?: string }; // 'YYYY-MM-DD', 'HH:MM'
export type Column = 'today' | 'later' | 'done';

export const addDays = (day: string, n: number) => {
  const date = new Date(`${day}T12:00`);
  date.setDate(date.getDate() + n);
  return dayKey(date);
};

export const isLater = (task: Task, today = dayKey()) => Boolean(task.due && task.due > today);
// 달력에서 이 일이 놓이는 날. 지나간 일은 탓하지 않고 오늘로 가져온다
export const dayOf = (task: Task, today = dayKey()) => (task.done ? dayKey(task.done) : isLater(task, today) ? task.due! : today);

// 오늘 할 일은 내가 정한 순서, 다음에 할 일은 날짜순, 끝낸 일은 최근 순서
export function boardOf(state: Pick<State, 'tasks'>, today = dayKey()): Record<Column, Task[]> {
  const open = state.tasks.filter((t) => !t.done);
  const when = (t: Task) => `${t.due} ${t.at ?? '99:99'}`;
  return {
    today: open.filter((t) => !isLater(t, today)),
    later: open.filter((t) => isLater(t, today)).toSorted((a, b) => when(a).localeCompare(when(b))),
    done: state.tasks.filter((t) => t.done).toSorted((a, b) => b.done! - a.done!),
  };
}

export function newTask(text: string, by: Task['by'], { due, at }: Plan = {}): Task {
  return { id: newId(), text, by, created: Date.now(), done: null, ...(due && { due }), ...(at && { at }) };
}

export function setPlan(task: Task, { due, at }: Plan): void {
  task.due = due || undefined;
  task.at = at || undefined;
}

// before 앞으로 옮긴다. null이면 맨 뒤
export function moveBefore(state: Pick<State, 'tasks'>, id: string, before: string | null): void {
  const task = state.tasks.find((t) => t.id === id);
  if (!task || id === before) return;
  const rest = state.tasks.filter((t) => t !== task);
  const at = before ? rest.findIndex((t) => t.id === before) : -1;
  rest.splice(at < 0 ? rest.length : at, 0, task);
  state.tasks = rest;
}

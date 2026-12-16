// 할 일 앱. 오늘, 예정, 완료로 나누고 끌어서 옮긴다.
import { dayKey, type State, type Task } from '../shared/data.ts';
import { $, $$, el, iconButton, label } from './dom.ts';
import { author, checkbox, clockName, dayName, redraw } from './panels.ts';
import { boardOf, type Column, type Plan } from './tasks.ts';

export type TaskActions = {
  toggle: (task: Task) => void;
  choose: (task: Task) => void;
  edit: (task: Task, text: string, plan: Plan) => void;
  remove: (task: Task) => void;
  place: (id: string, column: Column, before: string | null) => void;
};

const DONE_SHOWN = 40;
let editing: string | null = null; // 펼쳐서 고치는 중인 일
let dragged: string | null = null;

export function renderBoard(state: State, act: TaskActions, goal: string) {
  const board = boardOf(state);
  const again = () => renderBoard(state, act, goal);
  const open = (id: string | null) => {
    const back = editing;
    editing = id;
    again();
    if (id) document.querySelector<HTMLElement>('.card-edit textarea')?.focus();
    else document.querySelector<HTMLElement>(`[data-task="${back}"] .card-name`)?.focus();
  };
  for (const section of $$('.board [data-column]')) {
    const column = section.dataset.column as Column;
    const tasks = board[column];
    const list = section.querySelector<HTMLElement>('.cards')!;
    section.querySelector('h2 span')!.textContent = tasks.length ? String(tasks.length) : '';
    section.querySelector<HTMLElement>('.empty')!.hidden = tasks.length > 0;
    bindDrop(section, column, act);
    redraw(list, [tasks, goal, dayKey(), tasks.some((t) => t.id === editing) && editing], () =>
      list.replaceChildren(
        ...tasks.slice(0, column === 'done' ? DONE_SHOWN : undefined).map((task, i) =>
          task.id === editing && !task.done ? editor(task, { act, column, close: () => open(null), above: tasks[i - 1], after: tasks[i + 2], last: i === tasks.length - 1 }) : card(task, act, goal, () => open(task.id)),
        ),
      ),
    );
  }
}

function card(task: Task, act: TaskActions, goal: string, open: () => void) {
  const item = el('li', { draggable: !task.done, className: task.done ? 'card-task done' : 'card-task' });
  item.dataset.task = task.id;
  // 하린이 방금 적은 일은 눈에 띄게 들어온다
  if (task.by === 'harin' && !task.done && Date.now() - task.created < 2500) item.classList.add('fresh');
  item.ondragstart = (ev) => {
    dragged = task.id;
    ev.dataTransfer?.setData('text/plain', task.text);
    item.classList.add('lifted');
  };
  item.ondragend = () => {
    dragged = null;
    item.classList.remove('lifted');
    clearMarks();
  };
  const when = task.done ? dayName(dayKey(task.done)) : [task.due && task.due !== dayKey() ? dayName(task.due) : '', task.at ? clockName(task.at) : ''].filter(Boolean).join(' ');
  const body = [el('span', { className: 'card-text', textContent: task.text }), ...(when ? [el('small', { textContent: when })] : [])];
  if (task.done) {
    item.append(checkbox(task, act), el('div', { className: 'card-name' }, ...body), author(task), iconButton('trash', `${task.text} 삭제`, () => act.remove(task), '삭제'));
    return item;
  }
  const name = el('button', { type: 'button', className: 'card-name', onclick: open }, ...body);
  name.setAttribute('aria-label', `${task.text}${when ? `, ${when}` : ''}, 수정`);
  const chosen = task.text === goal;
  const choose = iconButton('focus', `${task.text}, 집중할 일로 선택`, () => act.choose(task), chosen ? '선택됨' : '집중할 일로 선택');
  choose.setAttribute('aria-pressed', String(chosen));
  item.append(checkbox(task, act), name, author(task), choose);
  return item;
}

type Editing = { act: TaskActions; column: Column; close: () => void; above?: Task; after?: Task; last: boolean };
function editor(task: Task, { act, column, close, above, after, last }: Editing) {
  const text = el('textarea', { value: task.text, rows: 2, maxLength: 60 });
  text.setAttribute('aria-label', '할 일');
  const due = el('input', { type: 'date', value: task.due ?? '' });
  due.setAttribute('aria-label', '날짜');
  const at = el('input', { type: 'time', value: task.at ?? '' });
  at.setAttribute('aria-label', '시간');
  const save = () => {
    act.edit(task, text.value, { due: due.value, at: at.value });
    close();
  };
  const move = (name: string, title: string, off: boolean, before: string | null) => {
    const button = iconButton(name, title, () => act.place(task.id, column, before));
    button.disabled = off;
    return button;
  };
  const order = column === 'today' ? [move('up', '위로 이동', !above, above?.id ?? null), move('down', '아래로 이동', last, after?.id ?? null)] : [];
  const form = el('form', { className: 'card-edit' }, text, el('div', {}, due, at), el('div', {}, ...order, iconButton('trash', `${task.text} 삭제`, () => act.remove(task), '삭제'), el('button', { type: 'button', className: 'text', textContent: '취소', onclick: close }), el('button', { className: 'main', textContent: '저장' })));
  form.onsubmit = (ev) => {
    ev.preventDefault();
    save();
  };
  form.onkeydown = (ev) => {
    if (ev.isComposing) return;
    if (ev.key === 'Escape') {
      ev.stopPropagation();
      close();
    } else if (ev.key === 'Enter' && ev.target === text) {
      ev.preventDefault();
      save();
    }
  };
  return el('li', {}, form);
}

// ---------- 끌어서 옮기기. 같은 일을 키보드로는 펼친 카드의 버튼과 날짜로 한다 ----------
const clearMarks = () => $$('.board :is(.before, .over)').forEach((x) => x.classList.remove('before', 'over'));
function bindDrop(section: HTMLElement, column: Column, act: TaskActions) {
  const under = (ev: DragEvent) => {
    const cards = [...section.querySelectorAll<HTMLElement>('[data-task]')].filter((c) => c.dataset.task !== dragged);
    return column === 'today' ? cards.find((c) => ev.clientY < c.getBoundingClientRect().top + c.offsetHeight / 2) : undefined; // 다른 칸은 날짜순이라 자리를 고르지 않는다
  };
  section.ondragover = (ev) => {
    if (!dragged) return;
    ev.preventDefault();
    clearMarks();
    section.classList.add('over');
    under(ev)?.classList.add('before');
  };
  section.ondrop = (ev) => {
    if (!dragged) return;
    ev.preventDefault();
    const before = under(ev)?.dataset.task ?? null;
    clearMarks();
    act.place(dragged, column, before);
  };
}

// 다른 화면에서 일을 눌렀을 때 그 카드를 펼친다
export const editTask = (id: string) => (editing = id);

// ---------- 첫 화면의 작은 카드: 세 개만. 고른 일이 맨 위에 온다 ----------
const CARD_TASKS = 3;
export function renderTaskCard(state: State, act: TaskActions, goal: string) {
  const { today, done } = boardOf(state);
  const open = today.toSorted((a, b) => Number(b.text === goal) - Number(a.text === goal));
  const top = open.slice(0, CARD_TASKS);
  redraw($('task-top'), [top, goal], () => $('task-top').replaceChildren(...top.map((t) => {
    const item = el('li', {}, checkbox(t, act), pick(t, act, goal), ...(t.by === 'harin' ? [author(t)] : []));
    if (t.by === 'harin' && Date.now() - t.created < 2500) item.classList.add('fresh');
    return item;
  })));
  const finished = done.filter((t) => dayKey(t.done!) === dayKey()).length;
  $('open-tasks').textContent = open.length > CARD_TASKS ? `전체 보기 (${open.length})` : finished ? `완료 ${finished}` : '전체 보기';
  $('open-tasks').dataset.count = String(open.length);
}

export function pick(task: Task, act: TaskActions, goal: string) {
  const chosen = task.text === goal;
  const button = el('button', { type: 'button', className: 'pick', onclick: () => act.choose(task) }, el('span', { textContent: task.text }), ...(task.at ? [el('small', { textContent: clockName(task.at) })] : []));
  button.setAttribute('aria-pressed', String(chosen));
  label(button, `${task.text}, 집중할 일로 선택`, chosen ? '선택됨' : '집중할 일로 선택');
  return button;
}

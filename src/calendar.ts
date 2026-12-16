// 캘린더 앱. 한 달을 보고, 날짜를 누르면 그날의 일과 집중, 일지를 본다.
import { dayKey, type State, type Task } from '../shared/data.ts';
import { $, el, icon, iconButton } from './dom.ts';
import { journalDays } from './journal.ts';
import { author, checkbox, clockName, dayFacts, dayName, duration, redraw } from './panels.ts';
import { addDays, dayOf } from './tasks.ts';

export type CalendarDay = { day: string; inMonth: boolean; tasks: Task[]; minutes: number; written: boolean };
export type CalendarActions = { toggle: (task: Task) => void; open: (task: Task) => void; write: (day: string) => void };

const CELL_TASKS = 2;
let month = dayKey().slice(0, 7);
let picked = dayKey();
export const pickedDay = () => picked;
// 다른 화면에서 날짜를 눌렀을 때 그날을 펼친다
export function pickDay(day: string) {
  picked = day;
  month = day.slice(0, 7);
}

const inOrder = (a: Task, b: Task) => Number(Boolean(a.done)) - Number(Boolean(b.done)) || (a.at ?? '99').localeCompare(b.at ?? '99');

// 일요일부터 여섯 주. 달마다 높이가 달라지지 않는다
export function monthOf(state: Pick<State, 'tasks' | 'sessions' | 'journal'>, name: string, today = dayKey()): CalendarDay[] {
  const first = `${name}-01`;
  const start = addDays(first, -new Date(`${first}T12:00`).getDay());
  const tasks = Map.groupBy(state.tasks, (t) => dayOf(t, today));
  return Array.from({ length: 42 }, (_, i) => {
    const day = addDays(start, i);
    return {
      day,
      inMonth: day.startsWith(name),
      tasks: (tasks.get(day) ?? []).toSorted(inOrder),
      minutes: state.sessions.filter((s) => s.day === day).reduce((sum, s) => sum + s.minutes, 0),
      written: state.journal.some((e) => e.day === day && e.text),
    };
  });
}

export function renderCalendar(state: State, act: CalendarActions) {
  const today = dayKey();
  const again = () => renderCalendar(state, act);
  const go = (day: string, focus = false) => {
    pickDay(day);
    again();
    if (focus) $('month-days').querySelector<HTMLElement>('[aria-pressed=true]')?.focus();
  };
  const turnMonth = (n: number) => {
    const [y, m] = month.split('-').map(Number);
    month = dayKey(new Date(y, m - 1 + n, 1)).slice(0, 7);
    again();
  };
  const [y, m] = month.split('-').map(Number);
  $('month-title').textContent = `${y}년 ${m}월`;
  if (!$('month-tools').childElementCount) {
    $('month-tools').append(iconButton('left', '이전 달', () => turnMonth(-1)), el('button', { type: 'button', className: 'text', textContent: '오늘', onclick: () => go(dayKey()) }), iconButton('right', '다음 달', () => turnMonth(1)));
    $('calendar').querySelector('.weekdays')!.append(...['일', '월', '화', '수', '목', '금', '토'].map((d) => el('span', { textContent: d })));
  }

  const days = monthOf(state, month, today);
  const reach = days.some((d) => d.day === picked) ? picked : `${month}-01`; // Tab으로 들어갈 자리
  redraw($('month-days'), [days, picked, today], () => $('month-days').replaceChildren(...days.map((d) => cell(d, today, reach, go))));

  const about = journalDays(state).find((d) => d.day === picked);
  const mine = monthOf(state, picked.slice(0, 7), today).find((d) => d.day === picked)!;
  $('picked-title').textContent = dayName(picked);
  $('picked-form').hidden = picked < today;
  redraw($('picked-body'), [mine, about?.entries, today], () => {
    const parts: Node[] = about ? dayFacts(about).slice(0, about.minutes ? 1 : 0) : [];
    if (mine.tasks.length)
      parts.push(el('ul', { className: 'rows' }, ...mine.tasks.map((t) => el('li', { className: t.done ? 'done' : '' }, checkbox(t, act), t.done ? el('span', { textContent: t.text }) : el('button', { type: 'button', className: 'pick', onclick: () => act.open(t) }, el('span', { textContent: t.text }), ...(t.at ? [el('small', { textContent: clockName(t.at) })] : [])), ...(t.by === 'harin' ? [author(t)] : [])))));
    else parts.push(el('p', { className: 'empty', textContent: picked < today ? '완료한 할 일이 없습니다.' : '할 일이 없습니다.' }));
    for (const e of about?.entries ?? []) parts.push(el('p', { className: 'excerpt', textContent: e.text }));
    if (picked <= today) parts.push(el('button', { type: 'button', className: 'text write', onclick: () => act.write(picked) }, icon('journal'), '일지 작성'));
    $('picked-body').replaceChildren(...parts);
  });
}

function cell({ day, inMonth, tasks, minutes, written }: CalendarDay, today: string, reach: string, go: (day: string, focus?: boolean) => void) {
  const button = el('button', { type: 'button', className: `day-cell${inMonth ? '' : ' far'}${day === today ? ' today' : ''}`, tabIndex: day === reach ? 0 : -1, onclick: () => go(day, true) });
  const open = tasks.filter((t) => !t.done);
  button.setAttribute('aria-pressed', String(day === picked));
  button.setAttribute('aria-label', [dayName(day), open.length && `할 일 ${open.length}개`, tasks.length > open.length && `완료 ${tasks.length - open.length}개`, minutes && `${duration(minutes)} 집중`, written && '일지 있음'].filter(Boolean).join(', '));
  const marks = el('span', { className: 'marks' }, ...(written ? [icon('journal')] : []), ...(minutes ? [el('small', { textContent: `${minutes}분` })] : []));
  const shown = tasks.length > CELL_TASKS ? CELL_TASKS - 1 : CELL_TASKS; // 넘치면 한 줄을 '+3'에 내준다
  const lines = tasks.slice(0, shown).map((t) => el('span', { className: `line ${t.done ? 'done' : t.by}`, textContent: t.text }));
  button.append(el('span', { className: 'top' }, el('b', { textContent: String(Number(day.slice(8))) }), marks), ...lines);
  if (tasks.length > CELL_TASKS) button.append(el('small', { textContent: `+${tasks.length - shown}` }));
  button.onkeydown = (ev) => {
    const step = { ArrowLeft: -1, ArrowRight: 1, ArrowUp: -7, ArrowDown: 7 }[ev.key];
    if (!step) return;
    ev.preventDefault();
    go(addDays(day, step), true);
  };
  return button;
}

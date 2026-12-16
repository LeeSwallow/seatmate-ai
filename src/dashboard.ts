// 내 모니터의 첫 화면. 배경화면 위에 오늘 볼 것만 위젯으로 놓는다. 자세한 것은 위젯 제목을 눌러 앱에서 본다.
import { dayKey, type State, type Task } from '../shared/data.ts';
import type { ThemeId } from '../shared/rules.ts';
import { statsOf } from '../shared/stats.ts';
import { pick, type TaskActions } from './board.ts';
import { monthOf } from './calendar.ts';
import { $, el } from './dom.ts';
import { author, checkbox, clockName, dayName, duration, redraw, renderThemes, weekBars } from './panels.ts';
import { boardOf } from './tasks.ts';

export type HomeActions = { task: TaskActions; edit: (task: Task) => void; day: (day: string) => void; theme: (id: ThemeId) => void };
const TASKS = 9;
const PLANS = 4;
const none = (text: string) => el('p', { className: 'empty', textContent: text });

export function renderHome(state: State, act: HomeActions, goal: string) {
  const today = dayKey();
  const { today: open, later, done } = boardOf(state);
  const finished = done.filter((t) => dayKey(t.done!) === today);

  $('home-left').textContent = open.length ? String(open.length) : '';
  redraw($('home-tasks'), [open, finished, goal], () => {
    const rows = [...open, ...finished].slice(0, TASKS).map((t) =>
      el('li', { className: t.done ? 'done' : '' }, checkbox(t, act.task), t.done ? el('span', { textContent: t.text }) : pick(t, act.task, goal), ...(t.by === 'harin' ? [author(t)] : [])));
    $('home-tasks').replaceChildren(...(rows.length ? rows : [none('오늘 할 일이 없습니다.')]));
  });

  const month = today.slice(0, 7);
  const days = monthOf(state, month, today);
  $('home-month').textContent = new Date(`${today}T12:00`).toLocaleDateString('ko', { year: 'numeric', month: 'long' });
  redraw($('home-days'), [days.map((d) => [d.day, d.tasks.length]), today], () => $('home-days').replaceChildren(
    ...['일', '월', '화', '수', '목', '금', '토'].map((d) => el('small', { textContent: d })),
    ...days.map(({ day, inMonth, tasks }) => {
      if (!inMonth) return el('span');
      const left = tasks.filter((t) => !t.done).length;
      const button = el('button', { type: 'button', className: `${day === today ? 'today' : ''}${left ? ' busy' : ''}`, textContent: String(Number(day.slice(8))), onclick: () => act.day(day) });
      button.setAttribute('aria-label', `${dayName(day)}${left ? `, 할 일 ${left}개` : ''}`);
      return button;
    }),
  ));

  const { todayMinutes, todayCount, week } = statsOf(state);
  $('home-minutes').textContent = duration(todayMinutes);
  $('home-count').textContent = `${todayCount}회`;
  redraw($('home-week'), week, () => $('home-week').replaceChildren(...weekBars(week)));

  redraw($('home-plans'), [later, today], () => $('home-plans').replaceChildren(
    ...(later.length
      ? later.slice(0, PLANS).map((t) => el('li', {}, el('button', { type: 'button', className: 'plan', onclick: () => act.edit(t) }, el('small', { textContent: [dayName(t.due!), t.at && clockName(t.at)].filter(Boolean).join(' ') }), el('span', { textContent: t.text }))))
      : [none('예정된 할 일이 없습니다.')]),
  ));
  renderThemes(state, act.theme);
}

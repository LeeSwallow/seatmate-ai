// 음악, 일지, 기록, 지난 대화, 설정과 여러 화면이 함께 쓰는 조각을 그린다. 무엇을 할지는 부르는 쪽(main.ts)이 정한다.
import { dayKey, type JournalEntry, type LogTurn, type Memory, type State, type Task, type Track } from '../shared/data.ts';
import { PLACES, levelName, openedLevel, type Place } from '../shared/place.ts';
import { THEMES, type AiEvent, type ThemeId } from '../shared/rules.ts';
import { statsOf } from '../shared/stats.ts';
import { $, $$, el, icon, iconButton, label } from './dom.ts';
import { journalDays, type JournalDay } from './journal.ts';
import { MOMENTS } from './moments.ts';
import { CHOICES, prefs, type PrefName } from './prefs.ts';
import { addDays } from './tasks.ts';

export const duration = (minutes: number) => (minutes >= 60 ? `${Math.floor(minutes / 60)}시간${minutes % 60 ? ` ${minutes % 60}분` : ''}` : `${minutes}분`);
export function dayName(day: string, now = new Date()): string {
  if (day === dayKey(now)) return '오늘';
  if (day === addDays(dayKey(now), -1)) return '어제';
  if (day === addDays(dayKey(now), 1)) return '내일';
  const date = new Date(`${day}T12:00`);
  return date.toLocaleDateString('ko', { year: date.getFullYear() === now.getFullYear() ? undefined : 'numeric', month: 'long', day: 'numeric', weekday: 'short' });
}

export const clockName = (at: string) => new Date(`2000-01-01T${at}`).toLocaleTimeString('ko', { hour: 'numeric', minute: '2-digit' });

// 내용이 그대로면 다시 그리지 않는다. 다시 그릴 때는 보고 있던 자리의 초점을 지킨다
export function redraw(box: HTMLElement, key: unknown, draw: () => void) {
  const now = JSON.stringify(key);
  if (box.dataset.key === now) return;
  box.dataset.key = now;
  const targets = () => [...box.querySelectorAll<HTMLElement>('button, input, textarea, summary')];
  const at = targets().indexOf(document.activeElement as HTMLElement);
  draw();
  if (at >= 0) (targets()[at] ?? targets().at(-1))?.focus({ preventScroll: true });
}

export function checkbox(task: Task, act: { toggle: (task: Task) => void }) {
  const check = el('input', { type: 'checkbox', checked: Boolean(task.done), onchange: () => act.toggle(task) });
  check.setAttribute('aria-label', `${task.text} 완료`);
  return check;
}

// 누가 적었는지 보여 주는 작은 얼굴
export function author(task: Task) {
  const harin = task.by === 'harin';
  const face = el('span', { className: harin ? 'face harin' : 'face', role: 'img' }, harin ? icon('harin') : '나');
  label(face, harin ? '하린이 추가함' : '내가 추가함');
  return face;
}

// ---------- 음악 ----------
export function renderTracks(tracks: Track[], current: Track | null, playing: boolean, choose: (index: number) => void) {
  const none = !tracks.length;
  for (const button of $$<HTMLButtonElement>('[data-music=toggle]')) {
    button.replaceChildren(icon(playing ? 'pause' : 'play'));
    label(button, playing ? '일시중지' : '재생');
  }
  for (const button of $$<HTMLButtonElement>('[data-music=next], [data-music=prev]')) button.hidden = tracks.length < 2;
  $('track-title').textContent = none ? '음악 없음' : (current?.title ?? '재생목록');
  $('track-artist').textContent = none ? '파일 추가' : (current?.artist ?? '');
  document.body.toggleAttribute('data-playing', playing);
  $('playing').hidden = none;
  $('playing-title').textContent = current?.title ?? '';
  $('playing-artist').textContent = current?.artist ?? '';
  $('track-empty').hidden = !none;
  $('track-list').replaceChildren(
    ...tracks.map((t, i) => {
      const b = el('button', { type: 'button', className: 'track', onclick: () => choose(i) }, el('strong', { textContent: t.title }), el('small', { textContent: t.artist }));
      if (t === current) b.setAttribute('aria-current', 'true');
      if (t === current && playing) b.append(el('span', { className: 'wave', ariaLabel: '재생 중' }, el('i'), el('i'), el('i')));
      return el('li', {}, b);
    }),
  );
}

// ---------- 일지 ----------
export type JournalActions = { edit: (entry: JournalEntry, text: string) => void; remove: (entry: JournalEntry) => void };
let journalShown = 14; // 한 번에 보여 주는 날 수

function entryView(entry: JournalEntry, act: JournalActions): HTMLElement {
  const time = dayKey(entry.at) === entry.day ? new Date(entry.at).toLocaleTimeString('ko', { hour: 'numeric', minute: '2-digit' }) : `${dayName(dayKey(entry.at))}에 작성`;
  const body = el('p', { textContent: entry.text });
  const view = el('article', {}, el('small', { textContent: time }), body);
  const edit = el('button', { type: 'button', className: 'text', textContent: '수정' });
  edit.setAttribute('aria-label', `${time} 일지 수정`);
  const remove = el('button', { type: 'button', className: 'text', textContent: '삭제', onclick: () => act.remove(entry) });
  remove.setAttribute('aria-label', `${time} 일지 삭제`);
  const tools = el('div', { className: 'entry-tools' }, edit, remove);
  view.append(tools);
  edit.onclick = () => {
    const area = el('textarea', { value: entry.text, rows: Math.min(10, entry.text.split('\n').length + 2), maxLength: 2000 });
    area.setAttribute('aria-label', '일지 수정');
    const done = el('button', { type: 'button', className: 'main', textContent: '저장', onclick: () => act.edit(entry, area.value) });
    const cancel = el('button', { type: 'button', className: 'text', textContent: '취소', onclick: () => view.replaceWith(entryView(entry, act)) });
    body.replaceWith(area);
    tools.replaceChildren(cancel, done);
    area.focus();
  };
  return view;
}

export function dayFacts({ minutes, count, done }: JournalDay): HTMLElement[] {
  const facts: HTMLElement[] = [];
  if (minutes) facts.push(el('p', { className: 'fact' }, icon('timer'), `집중 ${count}회 · ${duration(minutes)}`));
  if (done.length) facts.push(el('p', { className: 'fact' }, icon('check'), done.map((t) => t.text).join(', ')));
  return facts;
}

export function renderJournal(state: State, act: JournalActions) {
  const days = journalDays(state).filter((d) => d.entries.length || d.minutes || d.done.length);
  const list = days.slice(0, journalShown).map((d) => el('section', { className: 'day' }, el('h3', { textContent: dayName(d.day) }), ...dayFacts(d), ...d.entries.map((e) => entryView(e, act))));
  if (days.length > journalShown)
    list.push(el('button', { type: 'button', className: 'text', textContent: '더 보기', onclick: () => {
      journalShown += 30;
      renderJournal(state, act);
    } }));
  $('journal-list').replaceChildren(...(list.length ? list : [el('p', { className: 'empty', textContent: '작성한 일지가 없습니다.' })]));
}

// ---------- 기록 ----------
export function renderRecords(state: State) {
  const { total, days, todayCount, todayMinutes, week } = statsOf(state);
  $('records-empty').hidden = total > 0;
  $('records-body').hidden = total === 0;
  $('today-minutes').textContent = duration(todayMinutes);
  $('today-count').textContent = `집중 ${todayCount}회 · 할 일 ${state.tasks.filter((t) => t.done && dayKey(t.done) === dayKey()).length}개 완료`;
  $('together').textContent = `누적 ${days}일 · ${duration(total)}`;
  $('week').replaceChildren(...weekBars(week));
  renderMoments(state);
}

// 최근 7일의 집중 시간 막대. 통계와 대시보드가 함께 쓴다
export function weekBars(week: { day: string; minutes: number }[]): HTMLElement[] {
  const max = Math.max(25, ...week.map((d) => d.minutes));
  return week.map(({ day, minutes }, i) => {
    const name = i === 6 ? '오늘' : new Date(`${day}T12:00`).toLocaleDateString('ko', { weekday: 'short' });
    const bar = el('i');
    bar.style.height = `${(minutes / max) * 100}%`;
    const li = el('li', { tabIndex: 0, className: i === 6 ? 'today' : '' }, el('b', { textContent: minutes ? duration(minutes) : '' }), el('span', { className: 'plot' }, bar), el('small', { textContent: name }));
    li.setAttribute('aria-label', `${name} ${minutes ? duration(minutes) : '집중 기록 없음'}`);
    return li;
  });
}

function renderMoments(state: State) {
  const got = MOMENTS.filter((m) => state.moments[m.id]).toSorted((a, b) => state.moments[b.id] - state.moments[a.id]);
  const rest = MOMENTS.filter((m) => !state.moments[m.id]);
  $('moment-count').textContent = got.length ? String(got.length) : '';
  $('moment-list').replaceChildren(
    ...[...got, ...rest].map((m) => {
      const at = state.moments[m.id];
      return el('li', { className: at ? 'got' : '' }, icon(m.icon), el('div', {}, el('strong', { textContent: m.name }), el('span', { textContent: m.how })), el('small', { textContent: at ? dayName(dayKey(at)) : '' }));
    }),
  );
}

// ---------- 지난 대화 ----------
const EVENT_LABEL: Record<AiEvent, string> = { arrive: '접속', comeback: '오랜만에 접속', quiet: '대화 없음', headpat: '머리 쓰다듬기', cheek: '볼 찌르기', poke: '어깨 톡톡', complete: '집중 완료', quit: '집중 중단' };
const SPEAKER: Partial<Record<LogTurn['role'], string>> = { user: '나: ', assistant: '하린: ', thought: '속마음: ' };

export function renderLog(state: State, forget: (memory: Memory) => void) {
  $('log-list').replaceChildren(
    ...state.history.map((h) => el('p', { className: h.role }, el('span', { className: 'sr-only', textContent: SPEAKER[h.role] ?? '' }), h.role === 'event' ? EVENT_LABEL[h.event] : h.text)),
  );
  $('memories').replaceChildren(...state.memories.map((m) => el('li', {}, el('span', { textContent: m.text }), iconButton('trash', `"${m.text}" 삭제`, () => forget(m), '삭제'))));
  $('memory-section').hidden = state.memories.length === 0;
  $('memory-count').textContent = `${state.memories.length}개`;
  $('log-empty').hidden = state.history.length > 0;
  $('log-list').hidden = state.history.length === 0;
  $('clear-log').hidden = !state.history.length && !state.memories.length;
}

// ---------- 설정 ----------
export function renderPlaces(now: Place, choose: (place: Place) => void) {
  $('places').append(el('div', {}, ...PLACES.map(({ id, name }) =>
    el('label', {}, el('input', { type: 'radio', name: 'place', value: id, checked: id === now, onchange: () => choose(id) }), el('span', { textContent: name })))));
  // 대학교에서는 모니터 대신 태블릿을 쓴다
  if (now !== 'campus') return;
  for (const name of $$('[data-screen]')) name.textContent = '내 태블릿';
  $('to-monitor').setAttribute('aria-label', '내 태블릿 보기');
  $('monitor').setAttribute('aria-label', '내 태블릿');
}

// 하나만 고르는 버튼 묶음
export function renderSegments(choose: (name: PrefName, value: string) => void) {
  for (const set of $$('[data-pref]')) {
    const name = set.dataset.pref as PrefName;
    const row = el('div');
    for (const [value, title] of CHOICES[name]) {
      const input = el('input', { type: 'radio', name, value, checked: prefs[name] === value, onchange: () => choose(name, value) });
      row.append(el('label', {}, input, el('span', { textContent: title })));
    }
    set.append(row);
  }
}

export function renderThemes(state: State, choose: (id: ThemeId) => void) {
  const level = openedLevel(state);
  // 설정과 대시보드 위젯에 같은 것이 있다
  for (const [i, box] of $$('.themes').entries()) redraw(box, [state.theme, level], () => box.replaceChildren(
    box.firstElementChild!,
    ...THEMES.map((t) => {
      const locked = t.level > level;
      const input = el('input', { type: 'radio', name: `theme-${i}`, value: t.id, checked: state.theme === t.id, disabled: locked, onchange: () => choose(t.id) });
      return el('label', { className: t.id }, input, el('span', { className: 'swatch' }), el('span', { textContent: t.name }), ...(locked ? [el('small', { textContent: `'${levelName(t.level, state.place)}' 단계에서 해제` })] : []));
    }),
  ));
}

export function renderStepper(box: HTMLElement, name: string, minutes: number, change: (step: number) => void) {
  const shown = box.querySelector('output');
  if (shown) return void (shown.textContent = `${minutes}분`);
  const value = el('output', { textContent: `${minutes}분` });
  box.replaceChildren(iconButton('minus', `${name} 5분 줄이기`, () => change(-5), '5분 줄이기'), value, iconButton('plus', `${name} 5분 늘리기`, () => change(5), '5분 늘리기'));
}

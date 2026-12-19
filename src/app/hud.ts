import { FOCUS_MINUTES } from '../../shared/commands.ts';
import { levelName } from '../../shared/place.ts';
import { LEVELS, levelOf } from '../../shared/rules.ts';
import { renderTaskCard } from '../board.ts';
import { LENGTH } from '../constants.ts';
import type { Bus } from '../core/bus.ts';
import type { Dialogue } from '../dialogue.ts';
import { $, $$, el, flushToasts, icon, label } from '../dom.ts';
import { renderStepper } from '../panels.ts';
import { prefs } from '../prefs.ts';
import type { Stage } from '../scene.ts';
import type { Conversation } from './conversation.ts';
import type { AppEvents } from './events.ts';
import type { Mic } from './mic.ts';
import type { Records } from './records.ts';
import type { Session } from './session.ts';
import type { TaskList } from './task-list.ts';
import type { View } from './view.ts';

type Parts = { records: Records; tasks: TaskList; session: Session; talk: Dialogue; conversation: Conversation; mic: Mic; view: View; scene: Stage; bus: Bus<AppEvents> };

// 지금 상태를 화면에 그린다. 여기서는 상태를 바꾸지 않는다.
export class Hud {
  private p: Parts;

  constructor(parts: Parts) {
    this.p = parts;
    parts.bus.on('change', () => this.render());
    parts.bus.on('focusStart', () => ($('jot').hidden = true));
    // 이야기가 다 끝난 뒤에만 일지를 권한다
    parts.session.machine.onChange(({ to }) => {
      if (to === 'rest') $('jot').hidden = false;
      if (to === 'idle') $('jot').hidden = !$('jot-input').value; // 적던 글이 있으면 남겨 둔다
    });
  }

  render() {
    const { session, scene, talk, conversation, mic, view, records, tasks } = this.p;
    const { state } = records;
    const now = session.mode;
    const { busy } = conversation;
    document.body.dataset.mode = now;
    document.body.toggleAttribute('data-hold', session.machine.is('wrapup'));
    $('session').hidden = $('progress').hidden = now !== 'focus';
    $('session-label').textContent = tasks.find(state.session?.taskId)?.text ?? '';
    $('quit').textContent = session.machine.is('quitting') ? '종료할까요?' : '종료';
    $('rest').hidden = $('mini-clock').hidden = now !== 'break';
    $('start').textContent = '집중 시작';
    this.lengths();
    scene.setWorking(now === 'focus');

    $('chat').hidden = !talk.chatting || talk.choosing;
    $('talk-close').hidden = !talk.chatting;
    $('reply').hidden = now === 'focus' || busy;
    $('send').disabled = busy;
    for (const b of $$<HTMLButtonElement>('#starters button')) b.disabled = busy;
    $('mic').setAttribute('aria-pressed', String(mic.on));
    $('message').placeholder = mic.machine.is('listening') ? '듣는 중...' : '메시지 입력';
    for (const b of $$('[data-full]')) {
      const name = view.full ? '전체 화면 종료' : '전체 화면';
      label(b, name);
      const text = b.querySelector('span');
      if (text) text.textContent = name;
    }
    $('auto').setAttribute('aria-pressed', String(prefs.auto));
    $('auto-switch').checked = prefs.auto;

    this.hearts();
    const { win, lose } = state.record;
    $('note').hidden = !state.note && !win && !lose;
    $('note').textContent = state.note ? '하린의 쪽지 1개' : `쪽지 내기 ${win}승 ${lose}패`;
    scene.setNote(Boolean(state.note));
    renderTaskCard(state, tasks.actions, tasks.goal);
    if (view.monitor.showing('home') || view.monitor.showing('tasks') || view.monitor.showing('calendar')) view.monitor.redraw();
    $('voice').checked = state.voice;
    $('sound').checked = state.sound;
    $('notify').checked = state.notify;
    view.layout();
    flushToasts();
  }

  // 초마다 바뀌는 것
  tick() {
    const { session } = this.p;
    const now = new Date();
    const show = (id: string, text: string) => $(id).textContent === text || ($(id).textContent = text);
    show('now-time', now.toLocaleTimeString('ko', { hour: 'numeric', minute: '2-digit', hour12: false }));
    show('now', now.toLocaleDateString('ko', { month: 'long', day: 'numeric', weekday: 'long' }));
    show('monitor-now', now.toLocaleString('ko', { month: 'long', day: 'numeric', weekday: 'short', hour: 'numeric', minute: '2-digit' }));
    if (!session.span) {
      document.title = 'SeatMate AI';
      return;
    }
    const { seconds, ratio } = session.left;
    const clock = `${String(Math.floor(seconds / 60)).padStart(2, '0')}:${String(seconds % 60).padStart(2, '0')}`;
    for (const id of ['clock', 'rest-clock']) $(id).textContent = clock;
    $('mini-clock').textContent = `휴식 ${clock}`;
    $('progress').value = ratio;
    document.title = `${clock} ${session.mode === 'focus' ? '집중' : '휴식'}`;
  }

  // 하트 네 개. 지금 단계만큼 차 있고, 다음 하트가 호감도만큼 차오른다
  private hearts() {
    const { affection } = this.p.records.state;
    const level = levelOf(affection);
    const next = LEVELS[level]?.need;
    const part = next ? (affection - LEVELS[level - 1].need) / (next - LEVELS[level - 1].need) : 1;
    if (!$('hearts').childElementCount) $('hearts').append(...LEVELS.map(() => el('span', {}, icon('heart'), icon('heart'))));
    [...$('hearts').children].forEach((heart, i) => (heart as HTMLElement).style.setProperty('--full', String(i < level ? 1 : i === level ? part : 0)));
    $('level').textContent = levelName(level, this.p.records.state.place);
    $('hearts').setAttribute('aria-label', next ? `${LEVELS.length}단계 중 ${level}단계, 다음 단계까지 ${Math.round(part * 100)}%` : `${LEVELS.length}단계 중 ${level}단계`);
  }

  private lengths() {
    const { state } = this.p.records;
    const list = [...new Set([...FOCUS_MINUTES, state.minutes])].toSorted((a, b) => a - b);
    const box = $('lengths');
    if (box.dataset.key !== list.join()) {
      box.dataset.key = list.join();
      box.replaceChildren(box.firstElementChild!, ...list.map((n) => {
        const input = el('input', { type: 'radio', name: 'minutes', value: String(n), onchange: () => this.setLength('minutes', n) });
        return el('label', {}, input, el('span', { textContent: `${n}분` }));
      }));
    }
    for (const input of box.querySelectorAll('input')) input.checked = Number(input.value) === state.minutes;
    for (const stepper of $$('[data-length]')) {
      const name = stepper.dataset.length as keyof typeof LENGTH;
      renderStepper(stepper, LENGTH[name][0], state[name], (step) => this.setLength(name, Math.round((state[name] + step) / 5) * 5));
    }
  }

  private setLength(name: keyof typeof LENGTH, minutes: number) {
    this.p.records.state[name] = Math.min(LENGTH[name][1], Math.max(5, minutes));
    this.p.records.commit();
  }
}

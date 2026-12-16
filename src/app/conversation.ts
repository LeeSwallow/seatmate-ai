import { parseCommand, type Command } from '../../shared/commands.ts';
import { dayKey } from '../../shared/data.ts';
import { LEVELS, levelOf, timeOfDay, type ChatState, type Turn } from '../../shared/rules.ts';
import { stageOf, statsHere } from '../../shared/stats.ts';
import { AI_STATUS, cancelChat, requestChat } from '../api.ts';
import { STARTERS, VIEW_TODAY } from '../constants.ts';
import type { Bus } from '../core/bus.ts';
import type { MachineManager } from '../core/manager.ts';
import { untilVisible, type Dialogue } from '../dialogue.ts';
import type { Line } from '../director.ts';
import { $, el, toast } from '../dom.ts';
import { addMemory, heardTurns, pushHistory } from '../store.ts';
import { crisisAt, replyAt } from '../script.ts';
import { isCrisis } from '../story.ts';
import type { Voice } from '../voice/voice.ts';
import type { Commands } from './commands.ts';
import type { AppEvents } from './events.ts';
import { flowMachine } from './machines.ts';
import type { Mic } from './mic.ts';
import type { Records } from './records.ts';
import type { Session } from './session.ts';
import type { TaskList } from './task-list.ts';

type Parts = { records: Records; tasks: TaskList; session: Session; commands: Commands; talk: Dialogue; mic: Mic; voice: Voice; bus: Bus<AppEvents>; machines: MachineManager; hour?: number; playing: () => string };

// 사용자와 주고받는 말. 부탁이면 바로 하고, 아니면 AI에게 묻고, AI가 안 되면 준비된 대사를 쓴다.
export class Conversation {
  readonly flow;
  private p: Parts;
  private lastTrouble = '';

  constructor(parts: Parts) {
    this.p = parts;
    this.flow = parts.machines.add(flowMachine());
    this.flow.onChange(() => parts.bus.emit('change'));
    parts.bus.on('cutIn', () => {
      parts.mic.close();
      parts.talk.closeChat();
      this.interrupt();
    });
    parts.mic.ready = () => !this.busy && parts.session.mode !== 'focus' && !parts.talk.choosing;
    parts.mic.onHeard = (text) => void this.hear(text);
    parts.mic.machine.onChange(() => parts.bus.emit('change'));
  }

  // 하린이 대답을 준비하거나 이야기하는 중
  get busy() {
    return !this.flow.is('free');
  }
  private get state() {
    return this.p.records.state;
  }

  interrupt() {
    cancelChat();
    this.p.talk.interrupt();
    this.flow.send('FREE');
  }

  // 사용자가 한 말에 답한다
  async hear(text: string): Promise<boolean> {
    const { commands, tasks, bus } = this.p;
    const input: Turn = { role: 'user', text };
    if (isCrisis(text)) {
      // 위험한 말에는 AI를 기다리지 않고 도움받을 곳부터 보여 준다
      pushHistory(this.state, input);
      bus.emit('crisis');
      return this.answer(crisisAt(this.state.place));
    }
    const command = parseCommand(text, tasks.open);
    if (!command) return this.respond(input, replyAt(this.state.place, text, stageOf(this.state)));
    pushHistory(this.state, input);
    if (command.type === 'focus_start') return commands.run(command);
    return this.answer(commands.lines(command, await commands.run(command)));
  }

  async perform(command: Command): Promise<void> {
    const { commands } = this.p;
    const ok = await commands.run(command);
    if (command.type !== 'focus_start') await this.answer(commands.lines(command, ok));
  }

  // 준비된 대사로 답한다
  async answer(lines: Line[]): Promise<boolean> {
    const { talk, records, mic, bus } = this.p;
    this.interrupt();
    const id = talk.begin();
    const line = records.pick(lines, (l) => l[1]);
    pushHistory(this.state, { role: 'assistant', text: line[1] });
    records.save();
    talk.forgetAsked();
    if (!(await talk.say([line], id, 'caption'))) return false;
    if (mic.on) void mic.hear();
    else {
      if (!(await talk.finish(line, id))) return false;
      talk.close();
      bus.emit('answered');
    }
    return true;
  }

  // AI에게 대사를 받고, 안 되면 준비된 대사를 쓴다
  async respond(input: Turn, fallback: Line[]): Promise<boolean> {
    const { talk, records, commands, bus, session, mic } = this.p;
    const id = talk.begin();
    const event = input.role === 'event';
    this.flow.send('REPLY');
    talk.think(event ? null : input.text);
    pushHistory(this.state, input);
    records.save();
    const result = await requestChat(heardTurns(this.state.history), this.brief(input));
    await untilVisible();
    if (id !== talk.turn || !result) return false;
    const failed = 'error' in result;
    // 같은 안내를 대답마다 되풀이하지 않는다
    const trouble = failed ? (AI_STATUS[result.error] ?? AI_STATUS.default) : '';

    let lines: Line[] = failed ? [records.pick(fallback, (l) => l[1])] : result.beats.map((b): Line => [b.emotion, b.text, b.gesture]);
    let start: Command | null = null;
    let offer: Command | null = null;
    if (!failed) {
      if (result.safety === 'crisis') bus.emit('crisis');
      for (const { command, asked } of result.actions) {
        if (!asked) offer ??= command;
        else if (command.type === 'focus_start') start = command;
        // 실제로 된 일만 됐다고 말한다
        else if (command.type === 'todo_list') lines.push(...commands.lines(command, true));
        else if (!(await commands.run(command))) lines = [records.pick(commands.lines(command, false), (l) => l[1])];
      }
      if (id !== talk.turn) return false;
      if (input.role === 'user' && addMemory(this.state, result.memory)) toast('메모리가 업데이트되었습니다');
    }
    pushHistory(this.state, { role: 'assistant', text: lines.map((l) => l[1]).join(' ') });
    records.save();
    if (!(await talk.say(lines, id, lines.length > 1 ? 'box' : 'caption'))) return false;
    if (!event && trouble !== this.lastTrouble) $('ai').textContent = this.lastTrouble = trouble;
    this.flow.send('FREE');
    if (start) return (await talk.finish(lines.at(-1)!, id)) && commands.run(start);
    if (offer && session.mode !== 'focus') {
      const picked = await talk.choose([{ text: commands.label(offer), emotion: 'happy', reply: '', act: offer }, { text: '나중에', emotion: 'neutral', reply: '' }]);
      bus.emit('change');
      if (id !== talk.turn) return false;
      if (picked.act) void this.perform(picked.act);
      else talk.close();
    } else if (!mic.on) {
      if (!(await talk.finish(lines.at(-1)!, id))) return false;
      talk.close();
    }
    if (id === talk.turn && mic.on) void mic.hear();
    return id === talk.turn;
  }

  // 기록하지 않고 대사만 해 본다. 디버그 패널이 쓴다
  async rehearse(lines: Line[]) {
    const { talk } = this.p;
    this.interrupt();
    const id = talk.begin();
    if ((await talk.say(lines, id, lines.length > 1 ? 'box' : 'caption')) && (await talk.finish(lines.at(-1)!, id))) talk.close();
  }

  // ---------- 말 걸기 ----------
  open() {
    if (this.p.session.mode === 'focus') return;
    const { close } = this.p.records;
    $('starters').replaceChildren(
      ...STARTERS[close ? 'close' : 'polite'].map((text) => el('button', { type: 'button', textContent: text, onclick: () => this.send(text) })),
    );
    this.p.talk.openChat(close ? '하린이 이쪽을 본다.' : '하린 씨가 이쪽을 본다.');
    $('message').focus({ preventScroll: true });
  }

  close() {
    const inside = $('box').contains(document.activeElement);
    this.p.mic.close();
    if (this.busy) this.interrupt();
    else this.p.voice.hush();
    this.p.talk.closeChat();
    this.p.bus.emit('change');
    if (inside) $('open-talk').focus({ preventScroll: true });
  }

  send(raw: string) {
    const text = raw.trim();
    if (!text || this.busy || this.p.session.mode === 'focus') return;
    $('message').value = '';
    $('starters').replaceChildren(); // 첫말을 고르는 건 한 번이면 된다
    void this.hear(text);
    $('message').focus({ preventScroll: true });
  }

  // ---------- AI에게 알려 주는 지금 상태 ----------
  private brief(input: Turn): ChatState {
    const { state } = this;
    const { tasks, session, playing } = this.p;
    const now = new Date();
    const { total, days, todayCount } = statsHere(state, now);
    return {
      place: state.place,
      affection: stageOf(state) < levelOf(state.affection) ? LEVELS[2].need - 1 : state.affection, // 말을 놓기 전에는 AI도 존댓말을 쓴다
      total,
      days,
      todayCount,
      date: dayKey(now),
      tasks: tasks.listed().map(({ id, text, due }) => ({ id, text, due })),
      doneToday: state.tasks.filter((t) => t.done && dayKey(t.done) === dayKey(now)).map((t) => t.text),
      focusTask: tasks.find(state.session?.taskId ?? state.sessions.at(-1)?.taskId)?.text ?? '',
      memories: state.memories.map((m) => m.text),
      playing: playing(),
      view: input.role === 'event' ? this.windowView() : '',
      mode: session.mode,
      weekday: now.getDay(),
      hour: now.getHours(),
      minute: now.getMinutes(),
    };
  }

  // 창밖 이야기는 하루 한 번만. 화면에 실제로 보이는 풍경을 알려 준다
  private windowView(): string {
    const { state } = this;
    if (state.seen.window === dayKey()) return '';
    state.seen.window = dayKey();
    if (state.theme !== 'auto') return { rain: '비', sunset: '노을', snow: '눈 내리는 밤' }[state.theme];
    return VIEW_TODAY[timeOfDay(this.p.hour)];
  }
}

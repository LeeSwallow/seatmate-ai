import { dayKey, type Task } from '../../shared/data.ts';
import { LEVELS } from '../../shared/rules.ts';
import { stageOf } from '../../shared/stats.ts';
import type { Bus } from '../core/bus.ts';
import { NUDGES, TIME } from '../constants.ts';
import { untilVisible, wait, type Dialogue } from '../dialogue.ts';
import { chooseScene, contextOf, leftoverOf, memoryOf, type Context, type Line, type Scene, type Trigger } from '../director.ts';
import { toast } from '../dom.ts';
import { promiseName, settle, writeNote } from '../notes.ts';
import type { Touch } from '../scene.ts';
import { pushHistory } from '../store.ts';
import { scenesAt } from '../script.ts';
import type { Conversation } from './conversation.ts';
import type { AppEvents } from './events.ts';
import type { Mic } from './mic.ts';
import type { Records } from './records.ts';
import type { Session } from './session.ts';
import type { TaskList } from './task-list.ts';
import type { View } from './view.ts';

type Parts = { records: Records; tasks: TaskList; session: Session; talk: Dialogue; conversation: Conversation; mic: Mic; view: View; bus: Bus<AppEvents> };

// 언제 어떤 이야기를 들려줄지 정하고 재생한다. 고르는 규칙은 director.ts에, 대본은 story.ts에 있다.
export class Storyteller {
  private p: Parts;
  private lastTouch = 0;
  private cheeks = 0; // 잇달아 볼을 찌른 횟수
  private noTouchUntil = 0;
  private nudges = 0;

  constructor(parts: Parts) {
    this.p = parts;
    const { bus, records, session } = parts;
    bus.on('focusStart', () => {
      this.nudges = 0;
      void this.run('start');
    });
    bus.on('focusQuit', () => void this.run('quit'));
    bus.on('focusDone', (done) => void this.afterFocus(done));
    bus.on('breakEnd', () => {
      if (this.occupied) return;
      if (records.state.note?.result) void this.revealNote();
      else void this.run('breakEnd');
    });
    bus.on('checked', () => parts.view.onMonitor || void this.revealNote());
    bus.on('back', () => session.machine.is('wrapup') || void this.revealNote());
    bus.on('answered', () => {
      if (records.state.note?.result) void this.settled().then((ok) => ok && this.revealNote());
    });
  }

  private get state() {
    return this.p.records.state;
  }
  // 사용자가 무언가 하고 있어 끼어들면 안 되는 때
  private get occupied() {
    const { conversation, view, talk } = this.p;
    return conversation.busy || view.writing || talk.chatting || talk.choosing;
  }

  // 지금 순간에 맞는 씬을 감독이 고르고 재생한다
  run(trigger: Trigger, extra: Partial<Context> = {}, value?: number): Promise<boolean> {
    const next = chooseScene(scenesAt(this.state.place), trigger, contextOf(this.state, extra));
    return next ? this.play(next, value) : Promise.resolve(false);
  }

  async play(scene: Scene, value?: number): Promise<boolean> {
    const { talk, conversation, records, mic, view } = this.p;
    const { flow } = conversation;
    if (scene.ai) {
      this.markSeen(scene);
      return conversation.respond({ role: 'event', event: scene.ai, value }, scene.variants);
    }
    const id = talk.begin();
    flow.send('SCENE');
    await untilVisible();
    if (id !== talk.turn) return false;
    const lines = (scene.beats ?? [records.pick(scene.variants, (l) => l[1])]).map(([emotion, text, gesture, cue]): Line => [emotion, this.fill(text), gesture, cue]);
    const long = lines.length > 1 || Boolean(scene.choices);
    if (scene.type === 'story' && long && view.onMonitor) {
      // 이야기는 하린을 보며 듣는다. 적던 글이 있으면 손을 멈출 때까지 기다린다
      while (Date.now() - view.lastKey < TIME.typing) await wait(500);
      if (id !== talk.turn) return false;
      view.machine.send('BACK');
      await wait(TIME.lookBack);
      if (id !== talk.turn) return false;
    }
    if (!long) flow.send('FREE');
    talk.forgetAsked();
    if (scene.type === 'story' && long) talk.story();
    if (!(await talk.say(lines, id, long ? 'box' : 'caption'))) return false;
    const choice = scene.choices && (await talk.choose(scene.choices));
    if (id !== talk.turn) return false;
    // 끝까지 본 씬만 봤다고 기록한다. 중간에 끊기면 다음에 다시 나온다.
    if (scene.when?.memory) Object.assign(memoryOf(this.state) ?? {}, { asked: true });
    if (scene.when?.promise) this.state.promise = null;
    this.markSeen(scene);
    for (const line of lines) this.log(line);
    records.save();
    if (!choice) {
      if (!mic.on && !(await talk.finish(lines.at(-1)!, id))) return false;
      flow.send('FREE');
      talk.close();
      return true;
    }
    flow.send('FREE');
    pushHistory(this.state, { role: 'user', text: choice.text });
    // 남겨 둔 일을 하기로 했으면 그 일로 시작한다
    if (scene.when?.leftover && choice.act) this.p.tasks.goal = leftoverOf(this.state)?.text ?? '';
    if (choice.note) this.state.note = writeNote(this.state, choice.note.topic, choice.note.pick);
    if (choice.bonus !== 0) records.addAffection(choice.bonus ?? 1);
    const reply: Line = [choice.emotion, choice.reply, choice.gesture, choice.cue];
    this.log(reply);
    if (!(await talk.say([reply], id, 'box'))) return false;
    if ((!mic.on || choice.act) && !(await talk.finish(reply, id))) return false;
    talk.close();
    if (choice.act) await conversation.perform(choice.act);
    else if (mic.on) void mic.hear();
    return id === talk.turn || Boolean(choice.act);
  }

  // 결과가 나온 쪽지를 펼친다
  async revealNote(): Promise<boolean> {
    const { conversation, talk, session, records } = this.p;
    if (!this.state.note?.result || conversation.busy || talk.chatting || session.mode === 'focus') return false;
    const won = this.state.note.result === 'won';
    if (!(await this.run('reveal'))) return false;
    settle(this.state);
    records.commit();
    if (won && this.state.promise) toast(`하린의 약속: ${promiseName(this.state.promise, this.state.place)}`);
    return true;
  }

  // 이야기 하나가 끝난 뒤 잠깐 쉰다. 그사이 사용자가 끼어들었으면 false
  async settled(): Promise<boolean> {
    const { talk, session } = this.p;
    const id = talk.turn;
    await wait(TIME.settle);
    return id === talk.turn && session.mode !== 'focus' && !this.occupied;
  }

  // 얼마나 가까운 사이인지(0~1). 손길을 받아들이는 정도가 이것으로 달라진다
  get close() {
    return (stageOf(this.state) - 1) / (LEVELS.length - 1);
  }

  // 쓰다듬기로는 호감도가 오르지 않는다. 호감도는 함께 집중해서 쌓는다.
  // more: 한마디 한 뒤에도 계속 쓰다듬고 있다. 반응했으면 true를 돌려준다
  touch(kind: Touch, more = false): boolean {
    const { conversation, talk, session } = this.p;
    const now = Date.now();
    if (conversation.busy || talk.choosing || now - this.lastTouch < TIME.touchGap || now < this.noTouchUntil) return false;
    this.cheeks = kind === 'cheek' && now - this.lastTouch < TIME.teasing ? this.cheeks + 1 : 1;
    this.lastTouch = now;
    // 몸에 손대는 건 장난으로 받아 주지 않는다. 분명히 거절하고 한동안 손길을 받지 않는다
    if (kind === 'refuse') {
      this.noTouchUntil = now + TIME.noTouch;
      void this.run('refuse');
    } else if (session.mode === 'focus') {
      if (more) return false; // 집중 중에는 한 번만 말린다
      void this.run('focusTouch');
    } else if (more) {
      void this.run('headpatMore');
    } else {
      pushHistory(this.state, { role: 'event', event: kind });
      void this.run(kind === 'cheek' && this.cheeks > 2 ? 'cheekMad' : kind);
    }
    return true;
  }

  // 휴식 중 조용하면 하린이 먼저 말을 건다. 부담스럽지 않게 휴식마다 한 번만.
  nudge() {
    const { session, mic, view, talk } = this.p;
    if (!session.machine.is('rest') || this.nudges >= NUDGES || this.occupied || document.hidden) return;
    if (mic.on || view.onMonitor || talk.form || document.querySelector('dialog[open]') || Date.now() - talk.lastTalk < TIME.nudge) return;
    this.nudges += 1;
    void this.run('silence');
  }

  // 한 가지 이야기가 끝나야 다음으로 넘어간다. 사용자가 끼어들면 거기서 멈춘다
  private async afterFocus({ minutes, taskId }: AppEvents['focusDone']) {
    const { session, tasks } = this.p;
    const own = session.span;
    // 미리 쓴 씬이 나와도 AI는 집중을 마친 사실을 알아야 한다
    if (!chooseScene(scenesAt(this.state.place), 'complete', contextOf(this.state, { minutes }))?.ai) pushHistory(this.state, { role: 'event', event: 'complete', value: minutes });
    try {
      if (!(await this.run('complete', { minutes }, minutes)) || !(await this.settled())) return;
      const task = tasks.open.find((t) => t.id === taskId);
      if (task && (!(await this.play(this.askAbout(task))) || !(await this.settled()))) return;
      await this.revealNote();
    } finally {
      session.settle(own);
    }
  }

  // 방금 집중한 일이 끝났는지 묻는다
  private askAbout({ id, text }: Task): Scene {
    const { close } = this.p.records;
    return {
      id: 'task-check', trigger: 'complete', type: 'ambient',
      beats: [['neutral', close ? `"${text}", 이건 다 끝났어?` : `"${text}", 이건 다 끝났어요?`, 'none', { look: 'tasks' }]],
      choices: [
        { text: close ? '응, 다 끝냈어' : '네, 다 끝냈어요', emotion: 'happy', reply: close ? '오, 잘했다. 목록에도 체크해 둘게.' : '오, 잘됐네요. 목록에도 체크해 둘게요.', bonus: 2, act: { type: 'todo_done', id } },
        { text: close ? '아직 남았어' : '아직 남았어요', emotion: 'neutral', reply: close ? '그래, 좀 쉬고 이어서 하자.' : '네, 좀 쉬고 이어서 해요.', bonus: 0 },
      ],
    };
  }

  // 대사 속 {note} 같은 자리를 지금 값으로 채운다
  private fill(text: string): string {
    const values: Record<string, string | undefined> = { note: this.state.note?.text, leftover: leftoverOf(this.state)?.text, memory: memoryOf(this.state)?.text };
    return text.replace(/\{(\w+)\}/g, (_, key) => values[key] ?? '');
  }

  // 속마음은 하린이 한 말이 아니다
  private log([, text, , cue]: Line) {
    pushHistory(this.state, { role: cue?.who === 'me' ? 'thought' : 'assistant', text });
  }

  private markSeen(scene: Scene) {
    this.state.seen[scene.id] = dayKey();
  }
}

// 대화창. 대사를 한 글자씩 보여 주고, 사용자가 넘길 때까지 기다린다.
//
// 모습은 두 가지다.
//   box      이야기와 대화. 아래 바가 물러나고 대화창이 올라온다
//   caption  짧은 한마디. 바 위에 자막처럼 떴다가 저절로 사라진다. 집중 중에는 늘 이 모습이다
//
// 누르지 않아도 넘어가는 때: 자동으로 넘기기, 음성 대화, 집중 중
import { talkMachine } from './app/machines.ts';
import type { MachineManager } from './core/manager.ts';
import type { Choice, Line } from './director.ts';
import { $, el } from './dom.ts';
import { EMOTIONS } from './emotions.ts';
import { prefs } from './prefs.ts';
import type { Cut, Shot, Stage } from './scene.ts';
import { duck } from './sound.ts';
import { LATE } from './config/voice.ts';
import { stopListening } from './voice/listen.ts';
import { SILENT } from './voice/engine.ts';
import type { Voice } from './voice/voice.ts';

export type Form = 'box' | 'caption';
type Options = {
  machines: MachineManager;
  scene: () => Stage;
  voice: Voice;
  focusing: () => boolean;
  home: () => Shot; // 이야기가 없을 때의 구도. 모니터를 보는 중이면 'monitor'
  handsFree: () => boolean;
  onChange: () => void; // 대화창이 뜨거나 사라졌을 때
};

// 속마음과 "..."은 소리 내지 않는다
const isSpoken = ([, text, , cue]: Line) => cue?.who !== 'me' && /[가-힣a-z0-9]/i.test(text);
export const wait = (ms: number) => new Promise<void>((r) => setTimeout(r, ms));
const SPEED = { slow: 48, normal: 28, fast: 13, instant: 0 }; // 한 글자에 걸리는 시간(ms)
const CHOSEN = 260; // 고른 대답을 잠깐 보여 준다

// 다른 탭을 보는 동안에는 장면을 시작하거나 넘기지 않고 기다린다
export const untilVisible = () =>
  new Promise<void>((resolve) => {
    if (!document.hidden) return resolve();
    const check = () => {
      if (document.hidden) return;
      document.removeEventListener('visibilitychange', check);
      resolve();
    };
    document.addEventListener('visibilitychange', check);
  });

export function createDialogue({ machines, scene, voice, focusing, home, handsFree, onChange }: Options) {
  const { dataset } = document.body;
  const machine = machines.add(talkMachine());
  machine.onChange(({ to, by }) => {
    document.body.toggleAttribute('data-choosing', to === 'choosing');
    if (to !== 'waiting') delete dataset.next;
    if (by === 'debug' && to === 'quiet') interrupt();
  });
  let turn = 0; // 새 대사가 시작되면 이전 대사와 늦게 온 응답을 버린다
  let form: Form | null = null;
  let chatting = false; // 사용자가 '말 걸기'로 연 대화
  let skip: (() => void) | null = null; // 나오는 중인 대사를 한 번에 보여 준다
  let advance: (() => void) | null = null; // 다음 대사로 넘어간다
  let lastTalk = Date.now();
  let lastCut: Cut | null = null; // 씬이 구도를 바꿨다면 그 방법

  const hands = () => prefs.auto || handsFree() || focusing();

  function show(next: Form | null) {
    if (next && focusing()) next = 'caption';
    else if (next && chatting) next = 'box';
    if (next === form) return;
    form = next;
    if (next) {
      dataset.talk = dataset.form = next; // 사라지는 동안에도 모습은 그대로여야 해서 form은 남겨 둔다
    } else delete dataset.talk;
    onChange();
  }

  // 아직 나오지 않은 글자도 자리를 잡아 둔다. 줄이 바뀌며 글자가 튀지 않는다
  function print(text: string, shown = text.length) {
    const rest = el('span', { className: 'rest', textContent: text.slice(shown) });
    $('line').replaceChildren(text.slice(0, shown), rest);
  }

  async function speak(line: Line, id: number, want: Form, next?: Line): Promise<boolean> {
    stopListening();
    voice.hush();
    const [emotion, text, gesture = 'none', cue = {}] = line;
    const inner = cue.who === 'me';
    machine.send('SPEAK');
    $('ai').textContent = '';
    // 모니터를 보는 동안에는 고개를 마음대로 돌리지 않는다
    if (cue.shot && home() !== 'monitor') {
      lastCut = cue.cut ?? 'move';
      const covered = lastCut === 'fade' || lastCut === 'light';
      if (covered) dataset.cutting = ''; // 화면이 덮이는 동안 대화창도 함께 비킨다
      await scene().setShot(cue.shot, cue.cut);
      delete dataset.cutting;
      if (id !== turn) return false;
    }
    // 표정과 시선이 먼저, 말은 그다음이다
    scene().setLook(cue.look ?? null);
    scene().setEmotion(emotion);
    scene().setGesture(gesture);
    lastTalk = Date.now();
    if (cue.before) {
      print('');
      $('asked').hidden = true;
      await wait(cue.before * 1000);
      if (id !== turn) return false;
    }
    $('box').classList.toggle('inner', inner);
    $('mark').textContent = inner ? '' : (EMOTIONS[emotion]?.mark ?? '');
    show(want);

    const spoken = isSpoken(line);
    $('spoken').textContent = inner ? `(속마음) ${text}` : text; // 화면 낭독기에는 한 글자씩이 아니라 문장 전체를 전달한다
    let skipped = false;
    const quiet = new Promise<void>((resolve) => {
      skip = () => {
        skipped = true;
        voice.hush();
        resolve();
      };
    });
    const aloud = spoken && voice.canSpeak;
    const speech = aloud ? voice.say(text, emotion) : SILENT;
    if (next && isSpoken(next)) voice.prepare(next[1], next[0]);
    if (aloud) {
      // 소리와 글자와 입이 함께 시작하게 잠깐 기다린다. 늦으면 글자부터 보여 준다. 그동안 빈 창이 떠 있지 않게 점을 찍어 둔다
      $('line').replaceChildren(el('span', { className: 'dots' }, el('i'), el('i'), el('i')));
      await Promise.race([speech.started, wait(LATE), quiet]);
      if (id !== turn) return false;
      duck(true);
    }
    scene().setTalking(spoken);
    for (let i = 0; i < text.length; i++) {
      if (id !== turn) return false;
      if (skipped || document.hidden || !SPEED[prefs.speed]) break;
      print(text, i + 1);
      await wait(/[.,?!]/.test(text[i]) ? SPEED[prefs.speed] * 4 : SPEED[prefs.speed]);
    }
    if (id !== turn) return false;
    print(text);
    await Promise.race([speech.ended, quiet]); // 목소리가 끝날 때까지 입을 움직인다
    if (id !== turn) return false;
    scene().setTalking(false);
    duck(false);
    if (cue.after) await Promise.race([wait(cue.after * 1000), quiet]);
    if (id !== turn) return false;
    skip = null;
    machine.send('SAID');
    lastTalk = Date.now();
    // 말이 끝나고 잠시 뒤 평소 얼굴로 돌아온다. 넘기기를 기다리는 동안에는 그대로 둔다
    const settle = () => {
      if (id !== turn || skip) return;
      if (advance || Date.now() - lastTalk < 3000) return void setTimeout(settle, 1000);
      scene().setEmotion('neutral');
      scene().setLook(null);
    };
    setTimeout(settle, 3500);
    return true;
  }

  // 넘길 때까지 기다린다. 손대지 않아도 되는 때에는 읽을 시간을 준 뒤 넘어간다
  async function turnPage([, text, , cue]: Line, id: number, linger = 0): Promise<boolean> {
    const pressed = new Promise<void>((resolve) => (advance = resolve));
    const reading = cue?.who !== 'me' && voice.canSpeak ? 450 : 900 + text.length * 45;
    if (form === 'caption' || hands()) {
      await Promise.race([wait(reading + linger), pressed]);
      await untilVisible();
    } else {
      dataset.next = '';
      await pressed;
    }
    if (id !== turn) return false;
    advance = null;
    delete dataset.next;
    return true;
  }

  function clearChoices() {
    $('choices').replaceChildren();
    machine.send('PICK');
  }

  function close() {
    delete dataset.story;
    machine.send('CLOSE');
    if (lastCut) void scene().setShot(home(), lastCut === 'fade' || lastCut === 'light' ? lastCut : 'move');
    lastCut = null;
    if (!chatting) show(null);
  }

  // 하던 말을 멈춘다
  function interrupt() {
    turn += 1;
    stopListening();
    voice.hush();
    duck(false);
    skip = advance = null;
    clearChoices();
    scene().setTalking(false);
    close();
  }

  return {
    get turn() {
      return turn;
    },
    get form() {
      return form;
    },
    get chatting() {
      return chatting;
    },
    get choosing() {
      return machine.is('choosing');
    },
    get lastTalk() {
      return lastTalk;
    },
    begin: () => ++turn,

    // 여러 대사를 차례로 말한다. 마지막 대사가 다 나오면 끝난다
    async say(lines: Line[], id: number, want: Form): Promise<boolean> {
      for (const [i, line] of lines.entries()) {
        if (!(await speak(line, id, want, lines[i + 1]))) return false;
        if (i < lines.length - 1 && !(await turnPage(line, id))) return false;
      }
      return true;
    },
    // 마지막 대사를 읽을 때까지 기다린다. 내가 연 대화이거나 이미 닫혔으면 기다리지 않는다
    async finish(last: Line, id: number): Promise<boolean> {
      if (chatting || !form) return id === turn;
      return turnPage(last, id, 1200);
    },
    // 대화를 닫고 평소 구도로 돌아온다
    close,
    // 이야기의 시작. 화면 위아래에 얇은 띠를 두른다
    story() {
      if (!focusing()) dataset.story = '';
    },

    choose(choices: Choice[]): Promise<Choice> {
      show('box');
      machine.send('ASK');
      return new Promise((resolve) => {
        $('choices').replaceChildren(
          ...choices.map((choice, i) => {
            const button = el('button', { type: 'button' }, el('kbd', { textContent: String(i + 1) }), el('span', { textContent: choice.text }));
            button.style.setProperty('--i', String(i));
            button.onclick = async () => {
              for (const b of $('choices').querySelectorAll('button')) b.disabled = true;
              button.classList.add('chosen');
              await wait(CHOSEN);
              clearChoices();
              resolve(choice);
            };
            return button;
          }),
        );
        onChange();
      });
    },

    // 대답을 기다리는 동안. 내가 한 말이 있으면 함께 보여 준다
    think(said: string | null) {
      voice.hush();
      scene().setTalking(false);
      machine.send('THINK');
      $('box').classList.remove('inner');
      $('mark').textContent = '';
      $('ai').textContent = '';
      $('asked').hidden = said === null;
      $('asked').textContent = said ?? '';
      const dots = el('span', { className: 'dots' }, el('i'), el('i'), el('i'));
      $('line').replaceChildren(dots);
      show(said === null ? 'caption' : 'box');
    },
    forgetAsked: () => ($('asked').hidden = true),

    interrupt,

    // 화면을 누르거나 Space, Enter를 눌렀을 때. 할 일이 있었으면 true
    press(): boolean {
      if (skip) skip();
      else if (advance) advance();
      else return false;
      return true;
    },

    openChat(opening: string) {
      chatting = true;
      if (!form) {
        // 아직 아무 말이 없으면 장면을 글로 보여 준다
        $('box').classList.add('inner');
        $('asked').hidden = true;
        print(opening);
        $('spoken').textContent = opening;
      }
      advance?.();
      scene().setLook('user');
      show('box');
      onChange();
    },
    closeChat() {
      if (!chatting) return;
      chatting = false;
      scene().setLook(null);
      close();
      onChange();
    },
  };
}
export type Dialogue = ReturnType<typeof createDialogue>;

// 개발용 패널. 주소에 ?debug를 붙이면 열린다. 저장은 평소와 따로 쓴다.
// 상태 머신은 MachineManager만 보고 그리므로, 머신을 새로 등록하면 패널에도 저절로 나타난다.
import { EMOTION_NAMES, LEVELS, THEMES, levelOf, type Emotion, type Gesture, type ThemeId } from '../shared/rules.ts';
import type { State } from '../shared/data.ts';
import { CUTS, SHOTS, type Cut, type Shot } from './config/camera.ts';
import { GESTURES, LOOKS, type Look } from './config/poses.ts';
import type { Line, Scene } from './director.ts';
import { EMOTIONS } from './emotions.ts';
import { CHOICES, prefs } from './prefs.ts';
import type { Stage } from './scene.ts';
import { replyAt, scenesAt } from './script.ts';
import { kindOf } from './story.ts';

export type DebugApi = {
  scene: Stage;
  play: (scene: Scene) => Promise<unknown>;
  say: (lines: Line[]) => Promise<unknown>;
  state: State;
  refresh: () => void; // 상태를 고친 뒤 화면을 다시 그린다
};

const EMOTION_LABEL: Record<Emotion, string> = {
  neutral: '평소', smirk: '짓궂음', happy: '기쁨', laugh: '웃음', pout: '뾰로통', surprised: '놀람', flustered: '당황', shy: '수줍음',
  serious: '진지', sleepy: '졸림', sulky: '시무룩', proud: '의기양양', huffy: '발끈', firm: '단호', curious: '갸웃', touched: '감동',
};
const TYPE_LABEL = { note: '쪽지', story: '이야기', special: '특별', ambient: '평소' };

const el = <K extends keyof HTMLElementTagNameMap>(tag: K, props: object = {}, ...children: (Node | string)[]): HTMLElementTagNameMap[K] => {
  const node = document.createElement(tag);
  Object.assign(node, props);
  node.append(...children);
  return node;
};
const button = (text: string, onclick: () => void, title = '') => el('button', { type: 'button', textContent: text, title, onclick });
const keys = <T extends object>(o: T) => Object.keys(o) as (keyof T & string)[];

const STYLE = `
:host { all: initial; }
aside { position: fixed; top: 0; right: 0; bottom: 0; z-index: 99; width: 340px; overflow-y: auto; box-sizing: border-box; padding: 12px;
  font: 12px/1.5 ui-sans-serif, system-ui, sans-serif; color: #e8eaf2; background: rgba(18, 21, 33, .93); }
aside.closed { width: auto; bottom: auto; padding: 6px; }
aside.closed > :not(header) { display: none; }
header { display: flex; gap: 6px; align-items: center; justify-content: space-between; }
details { border-top: 1px solid #343a52; padding: 8px 0; }
summary { cursor: pointer; font-weight: 700; }
.row { display: flex; flex-wrap: wrap; gap: 4px; margin-top: 6px; align-items: center; }
button, select, input { font: inherit; color: inherit; background: #2a3048; border: 1px solid #434b6b; border-radius: 6px; padding: 3px 7px; }
button { cursor: pointer; }
button:hover { background: #3a4263; }
button:focus-visible, input:focus-visible, select:focus-visible, summary:focus-visible { outline: 2px solid #ffc38a; }
button[aria-pressed=true], .now { background: #c9694f; border-color: #e58c73; }
button:disabled { opacity: .35; cursor: default; }
input[type=range] { flex: 1; padding: 0; }
input[type=text], input[type=search] { flex: 1; min-width: 0; }
.machine { margin-top: 8px; padding: 6px; border-radius: 8px; background: #1d2235; }
.machine b { display: flex; justify-content: space-between; align-items: center; }
small, pre { color: #a9b0c9; }
pre { margin: 6px 0 0; white-space: pre-wrap; font: 11px/1.5 ui-monospace, monospace; }
.scene { margin-top: 6px; }
.line { display: block; width: 100%; text-align: left; margin-top: 3px; }
`;

export function openDebug({ scene, play, say, state, refresh }: DebugApi) {
  const host = el('div');
  const root = host.attachShadow({ mode: 'open' });
  const panel = el('aside', { ariaLabel: '디버그 패널' });
  root.append(el('style', { textContent: STYLE }), panel);
  document.body.append(host);

  const section = (title: string, open: boolean, ...children: (Node | string)[]) => {
    const box = el('details', { open }, el('summary', { textContent: title }), ...children);
    panel.append(box);
    return box;
  };
  // 하나만 고르는 버튼 묶음
  const choices = <T extends string>(items: T[], label: (item: T) => string, choose: (item: T) => void, first?: T) => {
    const row = el('div', { className: 'row' });
    const mark = (item: T) => buttons.forEach((b, i) => (b.ariaPressed = String(items[i] === item)));
    const buttons = items.map((item) => button(label(item), () => (mark(item), choose(item)), item));
    row.append(...buttons);
    if (first) mark(first);
    return { row, mark };
  };

  panel.append(el('header', {}, el('strong', { textContent: '디버그' }), button('접기', () => panel.classList.toggle('closed'))));

  // ---------- 표정과 연출 ----------
  const now: { emotion: Emotion; gesture: Gesture; look: Look | 'auto'; shot: Shot; cut: Cut } = { emotion: 'neutral', gesture: 'none', look: 'auto', shot: 'seat', cut: 'move' };
  const code = el('pre');
  const write = () => {
    const cue = [now.look !== 'auto' && `look: '${now.look}'`, now.shot !== 'seat' && `shot: '${now.shot}'`, now.cut !== 'move' && `cut: '${now.cut}'`].filter(Boolean).join(', ');
    code.textContent = `['${now.emotion}', '대사', '${now.gesture}'${cue ? `, { ${cue} }` : ''}]`;
  };
  const act = {
    emotion: (x: Emotion) => scene.setEmotion((now.emotion = x)),
    gesture: (x: Gesture) => scene.setGesture((now.gesture = x), true),
    look: (x: Look | 'auto') => scene.setLook((now.look = x) === 'auto' ? null : (x as Look)),
  };
  const emotions = choices([...EMOTION_NAMES], (x) => EMOTION_LABEL[x], (x) => (act.emotion(x), write()), 'neutral');
  const gestures = choices(keys(GESTURES), (x) => GESTURES[x].label, (x) => (act.gesture(x), write()), 'none');
  const looks = choices<Look | 'auto'>(['auto', ...keys(LOOKS)], (x) => (x === 'auto' ? '자동' : LOOKS[x].label), (x) => (act.look(x), write()), 'auto');
  const cuts = choices(keys(CUTS), (x) => CUTS[x].label, (x) => ((now.cut = x), write()), 'move');
  const shots = choices(keys(SHOTS), (x) => SHOTS[x].label, (x) => (void scene.setShot((now.shot = x), now.cut), write()), 'seat');

  const worn = { outfit: prefs.outfit, hair: prefs.hair };
  // 표정과 몸짓을 차례로 모두 보여 준다
  let touring = 0;
  const tour = async <T extends string>(items: T[], mark: (x: T) => void, show: (x: T) => void, seconds: (x: T) => number) => {
    const id = ++touring;
    for (const item of items) {
      if (id !== touring) return;
      mark(item);
      show(item);
      await new Promise((done) => setTimeout(done, seconds(item) * 1000));
    }
  };
  section('표정과 연출', true,
    el('div', { className: 'row' },
      button('표정 차례로', () => void tour([...EMOTION_NAMES], emotions.mark, act.emotion, () => 1.8)),
      button('몸짓 차례로', () => void tour(keys(GESTURES), gestures.mark, act.gesture, (x) => (GESTURES[x].time ?? 0.5) + 0.8)),
      button('멈춤', () => void touring++),
      button('하트', () => scene.celebrate())),
    el('small', { textContent: '표정' }), emotions.row,
    el('small', { textContent: '몸짓' }), gestures.row,
    el('small', { textContent: '옷차림' }), choices(CHOICES.outfit.map(([id]) => id), (x) => CHOICES.outfit.find(([id]) => id === x)![1], (x) => scene.wear({ ...worn, outfit: (worn.outfit = x) }), prefs.outfit).row,
    el('small', { textContent: '머리 색' }), choices(CHOICES.hair.map(([id]) => id), (x) => CHOICES.hair.find(([id]) => id === x)![1], (x) => scene.wear({ ...worn, hair: (worn.hair = x) }), prefs.hair).row,
    el('small', { textContent: '시선' }), looks.row,
    el('small', { textContent: '구도' }), shots.row,
    el('small', { textContent: '전환 방법(구도를 누를 때 쓴다)' }), cuts.row,
    code, button('대본 형식으로 복사', () => void navigator.clipboard.writeText(code.textContent)));
  write();

  // ---------- 시간과 빛 ----------
  let theme: ThemeId = state.theme;
  const clock = el('output', { textContent: '--:--' });
  const hour = el('input', { type: 'range', min: '0', max: '24', step: '0.1', value: String(new Date().getHours()), ariaLabel: '시각' });
  const light = (instant = true) => {
    const h = Number(hour.value);
    clock.textContent = `${String(Math.floor(h) % 24).padStart(2, '0')}:${String(Math.round((h % 1) * 60) % 60).padStart(2, '0')}`;
    scene.setTheme(theme, h % 24, instant);
  };
  hour.oninput = () => light();
  let spinning = 0;
  section('시간과 빛', false,
    el('div', { className: 'row' }, hour, clock, button('하루 흐르기', () => {
      if (spinning) return void clearInterval(spinning), void (spinning = 0);
      spinning = window.setInterval(() => ((hour.value = String((Number(hour.value) + 0.05) % 24)), light()), 50);
    })),
    choices(THEMES.map((t) => t.id), (x) => THEMES.find((t) => t.id === x)!.name, (x) => ((theme = x), light(false)), theme).row);

  // ---------- 상태 머신 ----------
  const machines = section('상태 머신', true);
  const log = el('pre');
  const drawn = new Map<string, () => void>();
  const drawMachines = () => {
    for (const machine of scene.machines.all) {
      if (drawn.has(machine.name)) continue;
      const time = el('small');
      const freeze = button('멈춤', () => {
        machine.frozen = !machine.frozen;
        draw();
      }, '시간과 사건에 반응하지 않게 한다');
      const states = keys(machine.table).map((s) => button(machine.table[s].label, () => machine.force(s), `${s} 상태로 바로 옮긴다`));
      const events = el('div', { className: 'row' });
      const draw = () => {
        keys(machine.table).forEach((s, i) => states[i].classList.toggle('now', s === machine.state));
        freeze.ariaPressed = String(machine.frozen);
        events.replaceChildren(...keys(machine.table[machine.state].on ?? {}).map((event) => {
          const b = button(event, () => machine.send(event), '지금 보낼 수 있는 사건');
          b.disabled = machine.frozen;
          return b;
        }));
      };
      machines.append(el('div', { className: 'machine' }, el('b', {}, machine.label, time, freeze), el('div', { className: 'row' }, ...states), events));
      drawn.set(machine.name, () => (time.textContent = `${machine.time.toFixed(1)}초`));
      machine.onChange(draw);
      draw();
    }
    if (log.parentNode !== machines || machines.lastChild !== log) machines.append(log);
  };
  const NOISY = ['blink', 'typing']; // 너무 자주 바뀌어 기록을 덮는 것
  scene.machines.onChange(() => {
    log.textContent = scene.machines.log.filter((x) => !NOISY.includes(x.machine)).slice(-14).reverse()
      .map((x) => `${new Date(x.at).toLocaleTimeString('ko', { hour12: false })} ${x.machine}: ${x.from} → ${x.to} (${x.by})`).join('\n');
  });
  setInterval(() => {
    drawMachines();
    for (const tick of drawn.values()) tick();
  }, 250);
  drawMachines();

  // ---------- 관계 ----------
  const affection = el('input', { type: 'range', min: '0', max: String(LEVELS.at(-1)!.need + 50), value: String(state.affection), ariaLabel: '호감도' });
  const level = el('output');
  const showLevel = () => (level.textContent = `${levelOf(state.affection)}단계 (${state.affection})`);
  affection.oninput = () => {
    state.affection = Number(affection.value);
    showLevel();
    refresh();
  };
  showLevel();
  section('관계', false, el('div', { className: 'row' }, affection, level),
    el('div', { className: 'row' },
      button('말 놓기 전으로', () => (delete state.seen['talk-casual'], refresh())),
      button('말 놓은 뒤로', () => ((state.seen['talk-casual'] = new Date().toISOString().slice(0, 10)), refresh())),
      button('본 장면 지우기', () => (keys(state.seen).forEach((id) => delete state.seen[id]), refresh()))));

  // ---------- 장면 ----------
  const list = el('div');
  const search = el('input', { type: 'search', placeholder: '이름, 대사, 계기로 찾기', ariaLabel: '장면 찾기' });
  const drawScenes = () => {
    const want = search.value.trim();
    const found = scenesAt(state.place).filter((s) => !want || JSON.stringify(s).includes(want));
    list.replaceChildren(el('small', { textContent: `${found.length}개` }), ...found.map((s) => {
      const lines = s.beats ?? s.variants!;
      const box = el('details', { className: 'scene' }, el('summary', { textContent: `${s.id} · ${TYPE_LABEL[s.type]} · ${[s.trigger].flat().join(', ')}` }));
      box.ontoggle = () => {
        if (!box.open || box.childElementCount > 1) return;
        box.append(el('pre', { textContent: s.when ? `조건 ${JSON.stringify(s.when)}` : '조건 없음' }),
          button(s.beats ? '장면 재생' : '하나 골라 재생', () => void play(s)),
          ...lines.map((line) => {
            const b = button(`${line[3]?.who === 'me' ? '(속마음) ' : ''}${EMOTION_LABEL[line[0]]}: ${line[1]}`, () => void say([line]), '이 대사만 본다');
            b.className = 'line';
            return b;
          }));
      };
      return box;
    }));
  };
  search.oninput = drawScenes;
  drawScenes();
  section('장면', false, el('div', { className: 'row' }, search), list);

  // ---------- 말 걸기 ----------
  const input = el('input', { type: 'text', placeholder: '예: 너 별로야', ariaLabel: '시험할 말' });
  const result = el('pre');
  const answer = () => {
    if (!input.value.trim()) return;
    const lines = replyAt(state.place, input.value, levelOf(state.affection));
    result.textContent = `분류: ${kindOf(input.value)}\n${lines.map(([e, t, g]) => `${EMOTION_LABEL[e]}${g ? `+${GESTURES[g].label}` : ''}: ${t}`).join('\n')}`;
    void say(lines);
  };
  input.onkeydown = (e: KeyboardEvent) => {
    e.stopPropagation();
    if (e.key === 'Enter' && !e.isComposing) answer();
  };
  section('말 걸기(AI 없이)', false, el('div', { className: 'row' }, input, button('말하기', answer)), result);
  panel.addEventListener('keydown', (e) => e.stopPropagation()); // 앱의 단축키가 눌리지 않게 한다
  for (const e of keys(EMOTIONS)) if (!(e in EMOTION_LABEL)) console.warn('이름이 없는 표정', e);
}

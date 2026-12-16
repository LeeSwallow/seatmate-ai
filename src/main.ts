import '@fontsource/gowun-dodum/korean-400.css';
import '@fontsource/gowun-dodum/latin-400.css';
import './style.css';
import { Commands } from './app/commands.ts';
import { bindControls } from './app/controls.ts';
import { Conversation } from './app/conversation.ts';
import type { AppEvents } from './app/events.ts';
import { Hud } from './app/hud.ts';
import { Mic } from './app/mic.ts';
import { Notebook } from './app/notebook.ts';
import { Records } from './app/records.ts';
import { Session } from './app/session.ts';
import { Settings } from './app/settings.ts';
import { Storyteller } from './app/storyteller.ts';
import { TaskList } from './app/task-list.ts';
import { View } from './app/view.ts';
import { TIME } from './constants.ts';
import { Bus } from './core/bus.ts';
import { MachineManager } from './core/manager.ts';
import { createDialogue, type Dialogue } from './dialogue.ts';
import { $, toast } from './dom.ts';
import { createMusic } from './music.ts';
import { dropStale } from './notes.ts';
import { createScene, type Rect, type Shot, type Stage } from './scene.ts';
import { scenesAt } from './script.ts';
import type { Place } from '../shared/place.ts';
import { Voice } from './voice/voice.ts';

// 주소 끝에 ?fast를 붙이면 1분이 1초로 흐른다. 기록도 따로 저장하고 서버로 보내지 않는다.
// ?debug는 검토용 패널을 연다. 이때도 기록을 따로 저장한다.
const query = new URLSearchParams(location.search);
const FAST = query.has('fast');
const DEBUG = query.has('debug');
const TEST = FAST || DEBUG;
const HOUR = TEST && query.get('hour') ? Number(query.get('hour')) : undefined; // ?fast&hour=18.3으로 그 시각의 빛을 본다
const SAVE_KEY = DEBUG ? 'companion-debug' : FAST ? 'companion-fast' : 'companion';

// 두 탭이 같은 기록을 서로 덮어쓰지 않도록 한 탭만 사용한다
function claimTab() {
  if (!navigator.locks) return Promise.resolve(true);
  return new Promise<boolean>((resolve) => {
    navigator.locks.request(SAVE_KEY, { ifAvailable: true }, (lock) => {
      resolve(Boolean(lock));
      return lock ? new Promise(() => {}) : undefined;
    });
  });
}

// 3D를 쓸 수 없는 환경에서도 타이머와 대화는 동작한다
function safeScene(machines: MachineManager, place: Place): Stage {
  try {
    return createScene($('stage'), machines, place);
  } catch (error) {
    console.error(error);
    const none = () => {};
    let watch: (rect: Rect | null) => void = none;
    const middle = () => {
      const width = Math.min(innerWidth * 0.9, innerHeight * 0.9 * 1.6);
      return { left: (innerWidth - width) / 2, top: (innerHeight - width / 1.6) / 2, width, height: width / 1.6 };
    };
    return {
      machines, load: async () => {}, touchAt: () => null, setTheme: none, setEmotion: none, setGesture: none, setTalking: none, setWorking: none,
      celebrate: none, setLook: none, setInset: none, setNote: none, notice: none, wear: none,
      setShot: async (shot: Shot) => watch(shot === 'monitor' ? middle() : null),
      onMonitor: (listener: typeof watch) => (watch = listener),
    };
  }
}

// 부품을 만들어 잇는 곳. 동작은 src/app의 각 모듈에 있다.
async function open() {
  if (!(await claimTab())) {
    $('loading-text').textContent = '다른 탭에서 이미 실행 중입니다. 해당 탭을 닫고 새로고침하세요.';
    return;
  }
  const bus = new Bus<AppEvents>();
  const machines = new MachineManager();
  const records = new Records(bus, SAVE_KEY, !TEST);
  await records.load();
  dropStale(records.state);

  const { place } = records.state;
  const scene = safeScene(machines, place);
  const voice = new Voice(machines);
  const tasks = new TaskList(records, bus);
  const session = new Session(records, tasks, bus, machines, FAST ? 1000 : 60_000);
  const music = createMusic(() => notebook.draw.music(), toast);
  const commands = new Commands(records, tasks, session, music);
  const mic = new Mic(machines, voice);
  const notebook: Notebook = new Notebook({ records, tasks, music, open: (app) => view.openApp(app), setTheme: (id) => settings.setTheme(id) });
  const view: View = new View({ session, scene: () => scene, talk: () => talk, bus, machines, draw: notebook.draw });
  const talk: Dialogue = createDialogue({
    machines,
    scene: () => scene,
    voice,
    focusing: () => session.mode === 'focus',
    home: () => view.home,
    handsFree: () => mic.on,
    onChange() {
      if (talk.form) view.machine.send('SHOW'); // 말을 시작하면 숨겨 둔 화면을 되돌린다
      bus.emit('change');
    },
  });
  const playing = () => (music.playing ? (music.current?.title ?? '') : '');
  const conversation = new Conversation({ records, tasks, session, commands, talk, mic, voice, bus, machines, hour: HOUR, playing });
  const settings: Settings = new Settings({ records, scene, talk, voice, bus, hour: HOUR });
  const hud = new Hud({ records, tasks, session, talk, conversation, mic, view, scene, bus });
  const story = new Storyteller({ records, tasks, session, talk, conversation, mic, view, bus });
  bus.on('levelUp', () => scene.celebrate());
  scene.onMonitor((rect) => view.monitor.place(rect));
  notebook.bindClear();
  bindControls({ tasks, session, talk, conversation, story, mic, view, notebook, music, scene, bus });

  if (TEST) {
    // 콘솔에서 companion.play('level-3'), companion.setEmotion('shy')처럼 바로 확인한다
    const play = (id: string) => {
      const found = scenesAt(place).find((x) => x.id === id);
      conversation.interrupt();
      return found ? story.play(found) : Promise.reject(new Error(`없는 씬: ${id}`));
    };
    Object.assign(window, { companion: { ...scene, voice, ids: scenesAt(place).map((x) => x.id), play } });
  }
  if (DEBUG) {
    const refresh = () => {
      settings.applyTheme(true);
      hud.render();
    };
    const { openDebug } = await import('./debug.ts');
    openDebug({ scene, play: (x) => story.play(x), say: (lines) => conversation.rehearse(lines), state: records.state, refresh });
  }

  tasks.goal = tasks.open.find((t) => t.id === records.state.session?.taskId)?.text ?? '';
  music.setTracks(records.tracks, records.state.track);
  settings.applyTheme(true);
  setInterval(() => settings.applyTheme(), 60_000);
  if (session.mode === 'focus') void view.shoot('cut');
  hud.render();
  hud.tick();
  try {
    await scene.load((ratio) => ($('loading-text').textContent = `불러오는 중... ${Math.round(ratio * 100)}%`));
  } catch (error) {
    console.error(error);
    toast('캐릭터를 불러오지 못했습니다. public/character.vrm 파일을 확인하세요.');
  }
  $('loading').classList.add('done');
  document.body.dataset.ready = '';

  const { state } = records;
  const gap = Date.now() - (state.lastVisit ?? 0);
  const away = state.lastVisit ? Math.floor(gap / 86_400_000) : 0;
  const leave = () => {
    if (records.state.place !== place) return; // 다른 장소로 옮기는 중
    records.state.lastVisit = Date.now();
    records.save();
  };
  leave();
  addEventListener('pagehide', leave);
  document.addEventListener('visibilitychange', () => document.hidden && leave());

  // 새로고침해도 진행 중이던 타이머는 이어진다
  const resumed = session.mode === 'focus';
  startClock(() => {
    session.tick();
    story.nudge();
    hud.tick();
  }, [session.machine, view.controls]);
  if (resumed) return;
  const greeted = await (state.seen['first-hello'] && gap < TIME.backSoon ? story.run('back') : story.run('arrive', { away }, away));
  if (greeted && (await story.settled())) void story.revealNote();
}

// 다른 탭을 보는 동안에도 시계가 멈추지 않게 워커가 박자를 준다
function startClock(tick: () => void, timed: { update(dt: number): void }[]) {
  let last = performance.now();
  new Worker(new URL('./ticker.ts', import.meta.url), { type: 'module' }).onmessage = () => {
    const now = performance.now();
    for (const machine of timed) machine.update((now - last) / 1000);
    last = now;
    tick();
  };
}

void open();

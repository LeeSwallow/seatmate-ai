import { cleanText } from '../../shared/commands.ts';
import { dayKey } from '../../shared/data.ts';
import { pickedDay } from '../calendar.ts';
import type { Bus } from '../core/bus.ts';
import type { Dialogue } from '../dialogue.ts';
import { $, $$, notify, toast } from '../dom.ts';
import type { App } from '../monitor.ts';
import type { createMusic } from '../music.ts';
import type { Pressed, Stage } from '../scene.ts';
import { canListen } from '../voice/listen.ts';
import type { Conversation } from './conversation.ts';
import type { AppEvents } from './events.ts';
import type { Mic } from './mic.ts';
import type { Notebook } from './notebook.ts';
import { bindPetting, handAt } from './petting.ts';
import type { Session } from './session.ts';
import type { Storyteller } from './storyteller.ts';
import type { TaskList } from './task-list.ts';
import type { Drawer, View } from './view.ts';

type Parts = {
  tasks: TaskList; session: Session; talk: Dialogue; conversation: Conversation; story: Storyteller; mic: Mic; view: View; notebook: Notebook;
  music: ReturnType<typeof createMusic>; scene: Stage; bus: Bus<AppEvents>;
};
const form = (id: 'setup' | 'chat' | 'home-form' | 'task-form' | 'picked-form' | 'park' | 'jot-form' | 'journal-form', run: () => void) => {
  $(id).onsubmit = (ev) => {
    ev.preventDefault();
    run();
  };
};

// 키보드와 버튼을 각 모듈의 동작에 잇는다
export function bindControls(p: Parts) {
  bindKeys(p);
  bindStage(p);
  bindTasks(p);
  const { session, talk, conversation, mic, view, music, bus } = p;

  form('setup', () => session.start());
  $('goal').oninput = () => bus.emit('change');
  $('quit').onclick = () => session.quit();
  $('first-ten').onclick = () => session.start(10);
  $('care-close').onclick = () => $('care').close();

  // 적은 말이 없으면 Enter는 다음 대사로 넘긴다
  form('chat', () => ($('message').value.trim() ? conversation.send($('message').value) : void talk.press()));
  $('next').onclick = () => void talk.press();
  $('angle').onclick = () => view.nextAngle();
  $('rest').onclick = () => view.plan();
  $('plan-close').onclick = () => view.plan(false);
  $('reply').onclick = $('open-talk').onclick = () => conversation.open();
  $('talk-close').onclick = () => conversation.close();
  $('mic').hidden = !canListen;
  $('mic').onclick = () => mic.toggle();

  for (const b of $$('[data-full]')) b.onclick = () => view.toggleFull();
  for (const b of $$('[data-open]')) b.onclick = () => view.toggleDrawer(b.dataset.open as Drawer);
  for (const b of $$('[data-app]')) b.onclick = () => view.openApp(b.dataset.app as App);
  for (const b of $$('[data-turn]')) b.onclick = () => view.turn();
  for (const b of $$('[data-music]'))
    b.onclick = () => {
      if (b.dataset.music === 'next') return void music.next();
      if (b.dataset.music === 'prev') return void music.next(-1);
      if (music.playing) return music.stop();
      if (!music.tracks.length) return view.openApp('music');
      void music.play().then((ok) => ok || toast('음악을 재생할 수 없습니다', undefined, 'now'));
    };
}

function bindKeys({ session, talk, conversation, view }: Parts) {
  // 한글을 조합하는 중에 누른 Enter로 전송되지 않게 한다
  addEventListener('keydown', (ev) => {
    if (ev.key === 'Enter' && ev.isComposing && ev.target instanceof HTMLInputElement) ev.preventDefault();
  }, { capture: true });

  addEventListener('keydown', (ev) => {
    if (session.mode === 'focus') view.wake();
    if (view.onMonitor && ev.target instanceof Element && ev.target.matches('input, textarea')) view.lastKey = Date.now();
    if (ev.isComposing || ev.metaKey || ev.ctrlKey || ev.altKey || $('care').open) return;
    const [inner] = ev.composedPath(); // 검토용 패널처럼 안이 가려진 요소도 실제로 누른 곳을 본다
    const target = inner instanceof Element ? inner : document.body;
    const typing = target.closest('input:not([type=checkbox], [type=radio], [type=range]), textarea');
    if (view.machine.is('bare')) {
      if (ev.key === 'Tab' || ev.key === 'Shift') return;
      ev.preventDefault();
      return void view.machine.send('SHOW');
    }
    if (ev.key === 'Escape') {
      if (view.drawer) view.closeDrawers();
      else if (talk.chatting) conversation.close();
      else if (view.planning) view.plan(false);
      else view.machine.send('BACK');
      return;
    }
    if (typing) return;
    // 대답을 고르는 중에는 하린에게서 고개를 돌리지 않는다
    if (talk.choosing) return $('choices').querySelectorAll('button')[Number(ev.key) - 1]?.click();
    if (!('story' in document.body.dataset)) {
      // 모니터는 오른쪽에 있다. 한글 자판에서도 되게 M은 키의 자리로 본다
      const free = !target.closest('[role=tab], input, dialog');
      if (ev.code === 'KeyM') return view.turn();
      if (ev.code === 'KeyF') return view.toggleFull();
      if (free && ev.key === 'ArrowRight') return void view.machine.send('LOOK');
      if (free && ev.key === 'ArrowLeft') return void view.machine.send('BACK');
    }
    if (ev.key !== ' ' && ev.key !== 'Enter') return;
    if (ev.repeat || target.closest('button, a, input, summary, dialog')) return;
    if (talk.press()) ev.preventDefault();
  });
}

function bindStage({ session, talk, conversation, story, view, scene }: Parts) {
  // 하린을 누르면 말을 걸고, 하린의 화면을 누르면 할 일을, 내 화면을 누르면 대시보드를 연다. 집중 중에는 손길만 받는다
  const press = (at: Pressed | null) => {
    const idle = session.mode !== 'focus';
    if (at === 'tasks') return void (idle && view.plan());
    if (at === 'mine') return view.openApp('home');
    if (at === 'talk') {
      view.plan(false);
      return void (idle && !conversation.busy && conversation.open());
    }
    if (at) story.touch(at);
    else view.plan(false);
  };
  for (const type of ['pointermove', 'pointerdown']) addEventListener(type, () => session.mode === 'focus' && view.wake());
  // 버튼을 숨긴 동안 누르면 먼저 버튼을 되돌린다
  addEventListener('click', (ev) => {
    if (!view.machine.is('bare') || $('care').open) return;
    ev.stopPropagation();
    view.machine.send('SHOW');
  }, { capture: true });
  $('box').onclick = (ev) => {
    if (!(ev.target instanceof Element && ev.target.closest('button, input, form'))) talk.press();
  };
  $('stage').onclick = (ev) => {
    if (talk.choosing || (talk.form === 'box' && talk.press())) return;
    press(scene.touchAt(ev.clientX, ev.clientY));
  };
  $('stage').onpointermove = (ev) => {
    const at = scene.touchAt(ev.clientX, ev.clientY);
    const over = at !== null && at !== 'refuse';
    // 머리, 볼, 어깨 위에서는 손 모양이 커서를 대신한다
    $('stage').style.cursor = handAt({ scene, talk }, ev.clientX, ev.clientY) ? 'none' : over && talk.form !== 'box' ? 'pointer' : '';
    if (over && at !== 'tasks' && at !== 'mine') scene.notice();
  };
  bindPetting({ scene, story, talk, close: () => story.close });
  $('touch-head').onclick = () => story.touch('headpat');
  $('touch-shoulder').onclick = () => story.touch('poke');
  $('touch-cheek').onclick = () => story.touch('cheek');
}

function bindTasks({ tasks, notebook, view }: Parts) {
  // 집중하지 않고 목록에만 적어 둔다
  $('goal-add').onclick = () => {
    tasks.addFrom($('goal'));
    $('goal').focus({ preventScroll: true });
  };
  form('home-form', () => tasks.addFrom($('home-input')));
  form('task-form', () => {
    if (!tasks.addFrom($('task-input'), { due: $('task-due').value, at: $('task-at').value })) return;
    $('task-due').value = $('task-at').value = '';
    $('task-input').focus();
  });
  form('picked-form', () => {
    if (tasks.addFrom($('picked-input'), { due: pickedDay(), at: $('picked-at').value })) $('picked-at').value = '';
  });
  form('park', () => {
    const task = tasks.addFrom($('park-input'));
    if (task) toast(`할 일 추가됨: ${cleanText(task.text, 60)}`, () => tasks.remove(task));
  });
  form('jot-form', () => {
    if (!notebook.write($('jot-input'))) return;
    $('jot').hidden = true;
    notify({ kind: 'now', text: '일지를 저장했습니다', open: () => view.openApp('journal') });
  });
  $('jot-close').onclick = () => {
    $('jot-input').value = '';
    $('jot').hidden = true;
  };
  form('journal-form', () => notebook.write($('journal-input'), $('journal-day').value));
  $('journal-day').value = $('journal-day').max = dayKey();
  $('journal-input').onkeydown = (ev) => {
    if (ev.key === 'Enter' && (ev.metaKey || ev.ctrlKey) && !ev.isComposing) $('journal-form').requestSubmit();
  };
}

// 내 모니터. 고개를 돌려 옆자리와 오간다. 첫 화면은 대시보드이고, 나머지 앱은 창 하나에 바꿔 띄운다.
// 타이머와 음악은 옆자리 화면에 있던 것을 그대로 옮겨 온다. 같은 화면을 두 벌 만들지 않는다.
import { $, $$ } from './dom.ts';
import type { Rect } from './scene.ts';

export const APPS = ['home', 'tasks', 'calendar', 'journal', 'records', 'music'] as const;
export type App = (typeof APPS)[number];
type Options = {
  sheet: MediaQueryList; // 좁은 화면에서는 고개를 돌리지 않고 전체 화면으로 연다
  draw: (app: App) => void;
  onTurn: () => void; // 구도를 바꾼다
};

export function createMonitor({ sheet, draw, onTurn }: Options) {
  let on = false;
  let app: App = 'home';
  let rect: Rect | null = null;
  const box = $('monitor');

  function dock(inside: boolean) {
    if (inside) {
      $('open-talk').before($('setup'));
      return $('dock').append($('session'), $('bar'), $('jot'));
    }
    $('task-card').append($('setup'));
    $('desk').append($('bar'), $('session'));
    $('today').append($('jot'));
  }

  // 3D 화면 속 모니터 자리에 맞춘다. 고개를 돌리는 동안에는 숨긴다
  function show() {
    const visible = on && (sheet.matches || rect !== null);
    const at = visible && !sheet.matches ? rect : null;
    for (const side of ['left', 'top', 'width', 'height'] as const) box.style[side] = at ? `${at[side]}px` : '';
    if (box.hidden !== visible) return;
    box.hidden = !visible;
    if (!visible) return;
    dock(true);
    select(app);
    $(`tab-${app}`).focus({ preventScroll: true });
  }

  function select(next: App) {
    app = next;
    for (const name of APPS) {
      $(`tab-${name}`).setAttribute('aria-selected', String(name === app));
      $(`tab-${name}`).tabIndex = name === app ? 0 : -1;
      $(name).hidden = name !== app;
    }
    $('window').hidden = app === 'home';
    $('app-name').textContent = $('window-title').textContent = $(`tab-${app}`).textContent;
    draw(app);
  }

  function turn(next: boolean) {
    if (next === on) return;
    on = next;
    if (on) document.body.dataset.view = 'monitor';
    else {
      delete document.body.dataset.view;
      dock(false);
    }
    onTurn();
    show();
  }

  for (const tab of $$('#apps [role=tab]')) {
    const name = tab.id.slice(4) as App;
    tab.onclick = () => select(name);
    tab.onkeydown = (ev) => {
      const step = { ArrowDown: 1, ArrowRight: 1, ArrowUp: -1, ArrowLeft: -1 }[ev.key];
      if (!step) return;
      ev.preventDefault();
      select(APPS[(APPS.indexOf(name) + step + APPS.length) % APPS.length]);
      $(`tab-${app}`).focus();
    };
  }
  $('window-close').onclick = () => {
    select('home');
    $('tab-home').focus({ preventScroll: true });
  };
  sheet.addEventListener('change', () => {
    if (on) onTurn();
    show();
  });

  return {
    get on() {
      return on;
    },
    turn,
    select,
    showing: (name: App) => on && app === name,
    place(next: Rect | null) {
      rect = next;
      show();
    },
    redraw() {
      if (on) draw(app);
    },
  };
}

import type { Bus } from '../core/bus.ts';
import type { MachineManager } from '../core/manager.ts';
import type { Dialogue } from '../dialogue.ts';
import { $, $$, holdToastsWhile, iconButton, label, notify } from '../dom.ts';
import { createMonitor, type App } from '../monitor.ts';
import { ANGLES, SHOTS, type Angle } from '../config/camera.ts';
import type { Cut, Shot, Stage } from '../scene.ts';
import type { AppEvents } from './events.ts';
import { controlsMachine, viewMachine } from './machines.ts';
import type { Session } from './session.ts';

const DRAWERS = ['settings', 'log'] as const;
export type Drawer = (typeof DRAWERS)[number];
type Parts = { session: Session; scene: () => Stage; talk: () => Dialogue; bus: Bus<AppEvents>; machines: MachineManager; draw: Record<App | Drawer, () => void> };
const NARROW = matchMedia('(max-width: 900px)');

// 어디를 보고 있고 무엇이 열려 있는가. 구도와 서랍과 버튼이 여기서 움직인다.
export class View {
  readonly machine;
  readonly controls; // 집중 중에는 마우스를 움직일 때만 조작 버튼이 나온다
  readonly monitor;
  lastKey = 0; // 모니터에서 마지막으로 글자를 친 때
  private angle: Angle = 'seat'; // 평소에 하린을 보는 시점
  private opener: HTMLElement | null = null;
  private p: Parts;

  constructor(parts: Parts) {
    this.p = parts;
    const { bus, machines, session } = parts;
    this.machine = machines.add(viewMachine());
    this.controls = machines.add(controlsMachine());
    this.monitor = createMonitor({ sheet: NARROW, draw: (app) => parts.draw[app](), onTurn: () => void this.shoot('move') });
    holdToastsWhile(() => session.mode === 'focus' || parts.talk().form === 'box' || session.machine.is('wrapup') || this.machine.is('bare'));

    this.machine.onChange(({ from, to }) => {
      document.body.toggleAttribute('data-bare', to === 'bare');
      if (to === 'bare') {
        this.closeDrawers();
        if (document.activeElement instanceof HTMLElement) document.activeElement.blur();
      }
      if (to !== 'seat') this.plan(false);
      this.monitor.turn(to === 'monitor');
      bus.emit('change');
      if (from !== 'monitor' || to === 'monitor') return;
      $(session.mode === 'focus' ? 'session' : 'to-monitor').focus({ preventScroll: true });
      bus.emit('back');
    });
    this.controls.onChange(({ to, by }) => {
      const held = $('park-input').value || document.querySelector('.controls:hover') || session.machine.is('quitting');
      if (to === 'asleep' && by === 'after' && held) return void this.controls.send('WAKE');
      document.body.toggleAttribute('data-awake', to === 'awake');
    });

    this.nameAngle();
    bus.on('focusStart', () => {
      this.closeDrawers();
      this.plan(false);
      if (!this.onMonitor) void this.shoot('fade');
      $('session').focus({ preventScroll: true });
      this.wake();
    });
    bus.on('focusQuit', () => {
      void this.shoot('move');
      document.querySelector<HTMLElement>('[data-spot=tasks]')?.focus({ preventScroll: true });
    });
    // 낮에는 빛이 번지며 돌아온다. 밤에는 하얀 화면이 눈부시니 어두워졌다 밝아진다
    bus.on('focusDone', () => this.onMonitor || void this.shoot(document.body.dataset.light === 'night' ? 'fade' : 'light'));
    bus.on('crisis', () => $('care').open || $('care').showModal());
    bus.on('moments', (fresh) => {
      const open = () => this.openMoments();
      // 예전 기록에서 한꺼번에 모이면 한 번만 알린다
      if (fresh.length > 2) notify({ kind: 'moment', icon: 'calendar', text: `업적 ${fresh.length}개 달성`, open });
      else for (const m of fresh) notify({ kind: 'moment', icon: m.icon, text: `업적 달성: ${m.name}`, open });
    });

    for (const name of DRAWERS) {
      const drawer = $(name);
      drawer.querySelector('header')!.append(iconButton('close', '닫기', () => drawer.close(), '닫기 (Esc)'));
      drawer.addEventListener('close', () => {
        this.markDrawers();
        if (drawer.contains(document.activeElement) || document.activeElement === document.body) this.opener?.focus({ preventScroll: true });
      });
    }
    addEventListener('resize', () => this.layout());
    document.addEventListener('fullscreenchange', () => {
      if (!this.full) this.machine.send('SHOW');
      bus.emit('change');
    });
  }

  // 전체 화면에서는 버튼도 숨긴다. 화면을 누르면 버튼만 돌아오고, 다시 누르면 창으로 돌아간다
  get full() {
    return Boolean(document.fullscreenElement);
  }
  toggleFull() {
    if (this.full) return void document.exitFullscreen();
    this.machine.send('HIDE');
    // 전체 화면을 지원하지 않는 기기에서는 버튼만 숨긴다
    document.documentElement.requestFullscreen?.().catch((error) => console.warn('[fullscreen]', error));
  }

  get onMonitor() {
    return this.machine.is('monitor');
  }
  // 이야기가 없을 때의 구도. 좁은 화면에서는 고개를 돌리지 않고 모니터를 전체 화면으로 연다
  get home(): Shot {
    if (this.onMonitor && !NARROW.matches) return 'monitor';
    return this.p.session.mode === 'focus' ? 'profile' : this.angle;
  }
  // 시점을 차례로 바꾼다
  nextAngle() {
    this.angle = ANGLES[(ANGLES.indexOf(this.angle) + 1) % ANGLES.length];
    this.nameAngle();
    void this.shoot('move');
  }
  private nameAngle() {
    label($('angle'), `시점 바꾸기, 지금은 ${SHOTS[this.angle].label}`, `시점: ${SHOTS[this.angle].label}`);
  }

  // 할 일과 뽀모도로를 적는 판. 장면 속 화면을 누르면 열린다
  get planning() {
    return 'plan' in document.body.dataset;
  }
  plan(open = !this.planning) {
    if (open === this.planning) return;
    if (open) this.closeDrawers();
    document.body.toggleAttribute('data-plan', open);
    if (open && !NARROW.matches) $('goal').focus({ preventScroll: true }); // 좁은 화면에서는 글쇠판이 하린을 가린다
    this.p.bus.emit('change');
  }
  // 무언가 적고 있으면 끼어들지 않는다
  get writing() {
    const at = document.activeElement;
    const typing = at?.matches('textarea, input:not([type=checkbox], [type=radio], [type=range])') && (at as HTMLInputElement).value;
    return Boolean($('message').value || $('jot-input').value || typing);
  }

  shoot(cut: Cut) {
    return this.p.scene().setShot(this.home, cut);
  }

  turn() {
    this.machine.send(this.onMonitor ? 'BACK' : 'LOOK');
  }

  wake() {
    if (this.controls.is('awake')) this.controls.renew();
    else this.controls.send('WAKE');
  }

  openApp(app: App) {
    this.closeDrawers();
    this.monitor.select(app);
    this.machine.send('LOOK');
  }
  openMoments() {
    this.openApp('records');
    $('moment-list').scrollIntoView({ block: 'nearest' });
  }

  toggleDrawer(name: Drawer) {
    if ($(name).open) return $(name).close();
    this.opener = document.activeElement instanceof HTMLElement ? document.activeElement : null;
    this.closeDrawers();
    this.p.draw[name]();
    $(name).show();
    if (name === 'log') $('log-list').scrollTop = $('log-list').scrollHeight;
    this.markDrawers();
  }
  get drawer() {
    return DRAWERS.find((name) => $(name).open) ?? null;
  }
  closeDrawers() {
    for (const name of DRAWERS) if ($(name).open) $(name).close();
  }
  private markDrawers() {
    for (const button of $$('[data-open]')) button.setAttribute('aria-expanded', String($(button.dataset.open as Drawer).open));
    this.layout();
  }

  // 화면을 덮은 만큼 하린을 남은 자리로 옮긴다
  layout() {
    const drawer = this.drawer && $(this.drawer);
    const covered = { right: 0, bottom: 0 };
    if (drawer && !NARROW.matches) covered.right = drawer.offsetWidth;
    else if (drawer) covered.bottom = drawer.offsetHeight * 0.8; // 옷이나 배경을 바꾸면 바로 보이게, 하린이 서랍 위 남은 자리에 온다
    else if (this.planning && NARROW.matches) covered.bottom = Math.min($('task-card').offsetHeight, 260);
    else if (this.p.talk().form === 'box') covered.bottom = NARROW.matches ? 150 : 90;
    document.documentElement.style.setProperty('--covered', `${covered.right}px`);
    document.body.toggleAttribute('data-drawer', Boolean(drawer));
    this.p.scene().setInset(covered);
  }
}

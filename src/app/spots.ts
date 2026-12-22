// 장면 속 물건을 바로 누르는 자리. 하린은 대화, 하린의 화면은 할 일과 뽀모도로, 내 화면은 대시보드, 휴대폰은 음악, 스탠드는 불, 창은 배경이다.
import { THEMES } from '../../shared/rules.ts';
import { openedLevel } from '../../shared/place.ts';
import type { Bus } from '../core/bus.ts';
import { $, $$ } from '../dom.ts';
import type { createMusic } from '../music.ts';
import type { SpotName, Stage } from '../scene.ts';
import type { AppEvents } from './events.ts';
import type { Records } from './records.ts';
import type { Settings } from './settings.ts';
import type { View } from './view.ts';
import type { Conversation } from './conversation.ts';

type Parts = { scene: Stage; records: Records; settings: Settings; view: View; conversation: Conversation; music: ReturnType<typeof createMusic>; bus: Bus<AppEvents> };

const ALWAYS: SpotName[] = ['talk', 'tasks']; // 화면 밖으로 나가도 가장자리에 남겨 둔다
const EDGE = { x: 76, top: 130, bottom: 120 }; // 남겨 둘 때 지키는 여백(픽셀)

export class Spots {
  private p: Parts;
  private buttons = new Map($$<HTMLButtonElement>('[data-spot]').map((b) => [b.dataset.spot as SpotName, b]));

  constructor(parts: Parts) {
    this.p = parts;
    const { scene, bus, view, conversation } = parts;
    const act: Record<SpotName, () => void> = {
      talk: () => {
        view.plan(false);
        if (!conversation.busy) conversation.open();
      },
      tasks: () => view.plan(),
      mine: () => view.openApp('home'),
      music: () => document.querySelector<HTMLElement>('#bar [data-music=toggle]')?.click(),
      lamp: () => scene.toggleLamp(),
      window: () => this.nextTheme(),
    };
    for (const [name, button] of this.buttons)
      button.onclick = () => {
        act[name]();
        this.render();
      };
    scene.onSpots((at) => {
      $('spots').toggleAttribute('data-off', !at);
      if (!at) return;
      for (const [name, button] of this.buttons) {
        let [x, y] = at[name] ?? [-1, -1];
        if (ALWAYS.includes(name) && at[name]) {
          x = Math.min(innerWidth - EDGE.x, Math.max(EDGE.x, x));
          y = Math.min(innerHeight - EDGE.bottom, Math.max(EDGE.top, y));
        }
        button.hidden = x < 12 || y < 12 || x > innerWidth - 12 || y > innerHeight - 12;
        button.style.transform = `translate(${x.toFixed(1)}px, ${y.toFixed(1)}px)`;
      }
    });
    setTimeout(() => $('spots').setAttribute('data-known', ''), 9000); // 작은 점의 이름은 처음에만 알려 준다
    bus.on('change', () => this.render());
    this.render();
  }

  private nextTheme() {
    const { records, settings } = this.p;
    const level = openedLevel(records.state);
    const open = THEMES.filter((t) => t.level <= level);
    settings.setTheme(open[(open.findIndex((t) => t.id === records.state.theme) + 1) % open.length].id);
  }

  render() {
    const { records, music, scene, view } = this.p;
    const text: Record<SpotName, string> = {
      talk: '대화하기',
      tasks: '할 일',
      mine: records.state.place === 'campus' ? '내 태블릿' : '내 모니터',
      music: music.current ? `${music.playing ? '일시중지' : '재생'}: ${music.current.title}` : '음악',
      lamp: scene.lampOn() ? '스탠드 끄기' : '스탠드 켜기',
      window: `배경: ${THEMES.find((t) => t.id === records.state.theme)!.name}`,
    };
    for (const [spot, button] of this.buttons) {
      const label = button.querySelector('span')!;
      if (label.textContent !== text[spot]) label.textContent = text[spot];
    }
    this.buttons.get('tasks')!.setAttribute('aria-expanded', String(view.planning));
  }
}

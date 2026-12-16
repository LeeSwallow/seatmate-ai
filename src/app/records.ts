import type { State, Track } from '../../shared/data.ts';
import { levelName, openedLevel } from '../../shared/place.ts';
import { THEMES, levelOf } from '../../shared/rules.ts';
import { isClose } from '../../shared/stats.ts';
import type { Bus } from '../core/bus.ts';
import { $, toast } from '../dom.ts';
import { collectMoments } from '../moments.ts';
import { pickFresh, restore } from '../store.ts';
import { createSync } from '../sync.ts';
import type { AppEvents } from './events.ts';

// 앱의 기록. 모든 모듈이 같은 state를 보고, 바꾼 뒤에는 여기서 저장한다.
export class Records {
  state: State = restore(null);
  tracks: Track[] = [];
  private bus: Bus<AppEvents>;
  private sync: ReturnType<typeof createSync>;

  constructor(bus: Bus<AppEvents>, key: string, remote: boolean) {
    this.bus = bus;
    this.sync = createSync({
      key,
      remote,
      onStatus: (waiting) => ($('offline').hidden = !waiting),
      onMerge: (merged) => {
        this.state = merged;
        bus.emit('change');
      },
    });
  }

  async load() {
    const loaded = await this.sync.load();
    this.state = loaded.state;
    this.tracks = loaded.tracks;
  }

  // 말을 놓은 사이인지
  get close() {
    return isClose(this.state);
  }

  save() {
    const fresh = collectMoments(this.state);
    this.sync.save(this.state);
    if (fresh.length) this.bus.emit('moments', fresh);
  }

  // 저장하고 화면도 다시 그린다
  commit() {
    this.save();
    this.bus.emit('change');
  }

  // 지운 글은 직전 저장본에서도 지운다
  forget() {
    this.sync.save(this.state, { forget: true });
  }

  // 최근에 하지 않은 말을 고른다
  pick<T>(list: T[], textOf: (item: T) => string): T {
    return pickFresh(this.state, list, textOf);
  }

  addAffection(amount: number) {
    const before = levelOf(this.state.affection);
    const had = openedLevel(this.state);
    this.state.affection += amount;
    const after = levelOf(this.state.affection);
    if (after > before) {
      const opened = THEMES.find((t) => t.level === after && t.level > had);
      toast(`호감도 ${after}단계: ${levelName(after, this.state.place)}${opened ? ` · 새 배경 '${opened.name}'` : ''}`);
      this.bus.emit('levelUp');
    } else toast(`호감도 +${amount}`);
    this.commit();
  }
}

import { editTask, renderBoard } from '../board.ts';
import { pickDay, renderCalendar, type CalendarActions } from '../calendar.ts';
import { renderHome } from '../dashboard.ts';
import { $, toast } from '../dom.ts';
import { editJournal, writeJournal } from '../journal.ts';
import type { App } from '../monitor.ts';
import type { createMusic } from '../music.ts';
import { renderJournal, renderLog, renderRecords, renderThemes, renderTracks, type JournalActions } from '../panels.ts';
import type { ThemeId } from '../../shared/rules.ts';
import type { Records } from './records.ts';
import type { TaskList } from './task-list.ts';
import type { Drawer } from './view.ts';

type Parts = { records: Records; tasks: TaskList; music: ReturnType<typeof createMusic>; open: (app: App) => void; setTheme: (id: ThemeId) => void };

// 모니터 속 앱과 옆 서랍의 내용. 일지는 나만 보는 글이라 하린의 말이나 AI 쪽으로 가지 않는다.
export class Notebook {
  private p: Parts;

  constructor(parts: Parts) {
    this.p = parts;
  }

  readonly draw: Record<App | Drawer, () => void> = {
    home: () => renderHome(this.state, {
      task: this.p.tasks.actions,
      edit: (task) => this.calendar.open(task),
      day: (day) => {
        pickDay(day);
        this.p.open('calendar');
      },
      theme: this.p.setTheme,
    }, this.p.tasks.goal),
    tasks: () => renderBoard(this.state, this.p.tasks.actions, this.p.tasks.goal),
    calendar: () => renderCalendar(this.state, this.calendar),
    journal: () => renderJournal(this.state, this.journal),
    records: () => renderRecords(this.state),
    music: () => {
      const { music } = this.p;
      if (music.current) this.state.track = music.current.file;
      renderTracks(music.tracks, music.current, music.playing, (i) => void music.pick(i));
    },
    settings: () => renderThemes(this.state, this.p.setTheme),
    log: () => renderLog(this.state, (memory) => {
      this.state.memories = this.state.memories.filter((m) => m.id !== memory.id);
      this.p.records.forget();
      this.draw.log();
    }),
  };

  private get state() {
    return this.p.records.state;
  }

  write(input: HTMLInputElement | HTMLTextAreaElement, day?: string): boolean {
    if (!writeJournal(this.state, input.value, new Date(), day)) return false;
    input.value = '';
    this.p.records.save();
    this.draw.journal();
    return true;
  }

  // '대화 기록 및 메모리 삭제'. 한 번 되묻는다
  bindClear() {
    const button = $('clear-log');
    let armed = false;
    button.onclick = () => {
      if (!armed) {
        armed = true;
        button.textContent = '삭제하면 복구할 수 없습니다. 삭제';
        return;
      }
      Object.assign(this.state, { history: [], memories: [], recent: [] });
      this.p.records.forget();
      this.draw.log();
    };
    $('log').addEventListener('close', () => {
      armed = false;
      button.textContent = '대화 기록 및 메모리 삭제';
    });
  }

  private readonly calendar: CalendarActions = {
    toggle: (task) => this.p.tasks.actions.toggle(task),
    open: (task) => {
      editTask(task.id);
      this.p.open('tasks');
    },
    write: (day) => {
      $('journal-day').value = day;
      this.p.open('journal');
      $('journal-input').focus();
    },
  };

  private readonly journal: JournalActions = {
    edit: (entry, text) => {
      if (!text.trim()) return this.journal.remove(entry);
      editJournal(this.state, entry.id, text);
      this.p.records.save();
      this.draw.journal();
    },
    remove: (entry) => {
      const { text } = entry;
      editJournal(this.state, entry.id, '');
      this.p.records.forget();
      this.draw.journal();
      toast('일지를 삭제했습니다', () => {
        editJournal(this.state, entry.id, text);
        this.p.records.save();
        this.draw.journal();
      });
    },
  };
}

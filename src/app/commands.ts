import type { Command } from '../../shared/commands.ts';
import { dayKey, type Task } from '../../shared/data.ts';
import type { Line } from '../director.ts';
import type { createMusic } from '../music.ts';
import { COMMAND_LINES, tasksAloud } from '../story.ts';
import type { Records } from './records.ts';
import type { Session } from './session.ts';
import { whenName, type TaskList } from './task-list.ts';

// 하린이 대신 해 주는 일. 버튼을 눌렀을 때와 같은 함수를 쓴다.
export class Commands {
  private records: Records;
  private tasks: TaskList;
  private session: Session;
  private music: ReturnType<typeof createMusic>;

  constructor(records: Records, tasks: TaskList, session: Session, music: ReturnType<typeof createMusic>) {
    this.records = records;
    this.tasks = tasks;
    this.session = session;
    this.music = music;
  }

  // 실제로 했으면 true
  async run(command: Command, by: Task['by'] = 'harin'): Promise<boolean> {
    switch (command.type) {
      case 'todo_add':
        return Boolean(this.tasks.add(command.text, by, command));
      case 'todo_move':
        return this.tasks.move(command.id, command);
      case 'todo_list':
        return true; // 목록을 읽는 말은 lines가 만든다
      case 'todo_done':
        return this.tasks.finish(command.id);
      case 'focus_start':
        this.session.start(command.minutes || undefined);
        return true;
      case 'music_stop':
        if (!this.music.playing) return false;
        this.music.stop();
        return true;
      case 'music_play':
        return this.music.play();
      case 'music_next':
        return this.music.next();
    }
  }

  // 하고 나서 할 말
  lines(command: Command, ok: boolean): Line[] {
    if (command.type === 'todo_list') return tasksAloud(this.tasks.listed(command.due).map((t) => t.text), this.records.close ? 3 : 1, Boolean(command.due && command.due > dayKey()));
    const set = COMMAND_LINES[command.type];
    return ok ? (this.records.close ? set.close : set.polite) : set.failed;
  }

  // 하린이 먼저 권할 때 버튼에 쓰는 말
  label(command: Command): string {
    if (command.type === 'todo_add') return `할 일 추가: ${command.text}${whenName(command) && ` (${whenName(command)})`}`;
    if (command.type === 'todo_move') return `날짜 변경: ${this.tasks.find(command.id)?.text} (${whenName(command)})`;
    if (command.type === 'todo_list') return '할 일 보기';
    if (command.type === 'todo_done') return `완료: ${this.tasks.find(command.id)?.text}`;
    if (command.type === 'focus_start') return `${command.minutes}분 집중 시작`;
    return { music_play: '음악 재생', music_stop: '음악 정지', music_next: '다음 곡' }[command.type];
  }
}

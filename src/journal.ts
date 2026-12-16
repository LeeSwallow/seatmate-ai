// 일지. 하루에 몇 번이든 적을 수 있고, 날짜별로 그날의 집중과 끝낸 일을 함께 본다.
// 개인적인 글이라 AI로 보내는 내용과 대화 기록에는 넣지 않는다.
import { dayKey, newId, type JournalEntry, type State, type Task } from '../shared/data.ts';

export const JOURNAL_LENGTH = 2000;
const tidy = (text: string) => text.replace(/\r\n?/g, '\n').trim().slice(0, JOURNAL_LENGTH);

export function writeJournal(state: State, raw: string, now = new Date(), day = dayKey(now)): JournalEntry | null {
  const text = tidy(raw);
  if (!text) return null;
  const entry = { id: newId(), day, at: now.getTime(), edited: now.getTime(), text };
  state.journal.push(entry);
  return entry;
}

// 지운 글은 내용만 비우고 자리는 남긴다. 다른 곳의 예전 기록과 합칠 때 되살아나지 않게 한다
export function editJournal(state: State, id: string, raw: string, now = Date.now()): void {
  const entry = state.journal.find((e) => e.id === id);
  if (!entry) return;
  entry.text = tidy(raw);
  entry.edited = Math.max(now, entry.edited + 1);
}

export type JournalDay = { day: string; entries: JournalEntry[]; minutes: number; count: number; done: Task[] };

// 최근 날부터. 글이 없어도 집중했거나 일을 끝낸 날이면 나온다
export function journalDays(state: Pick<State, 'journal' | 'sessions' | 'tasks'>, now = new Date()): JournalDay[] {
  const days = new Map<string, JournalDay>();
  const at = (day: string) => days.get(day) ?? days.set(day, { day, entries: [], minutes: 0, count: 0, done: [] }).get(day)!;
  at(dayKey(now));
  for (const e of state.journal) if (e.text) at(e.day).entries.push(e);
  for (const s of state.sessions) {
    at(s.day).minutes += s.minutes;
    at(s.day).count += 1;
  }
  for (const t of state.tasks) if (t.done) at(dayKey(t.done)).done.push(t);
  for (const d of days.values()) d.entries.sort((a, b) => a.at - b.at);
  return [...days.values()].toSorted((a, b) => b.day.localeCompare(a.day));
}

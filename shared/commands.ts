// 하린이 실제로 할 수 있는 일. AI는 제안만 하고, 실행은 화면이 버튼과 같은 함수로 한다.
export const COMMAND_NAMES = ['todo_add', 'todo_done', 'todo_move', 'todo_list', 'focus_start', 'music_play', 'music_stop', 'music_next'] as const;
export type Command =
  | { type: 'todo_add'; text: string; due?: string; at?: string } // due는 'YYYY-MM-DD', at은 'HH:MM'
  | { type: 'todo_move'; id: string; due: string; at?: string }
  | { type: 'todo_list'; due?: string }
  | { type: 'todo_done'; id: string }
  | { type: 'focus_start'; minutes: number }
  | { type: 'music_play' | 'music_stop' | 'music_next' };

export const FOCUS_MINUTES = [10, 25, 50];
export const TASK_LENGTH = 60;

type TaskRef = { id: string; text: string };
export const cleanText = (value: unknown, max: number) => (typeof value === 'string' ? value.replace(/\s+/g, ' ').trim().slice(0, max) : '');

const DAYS = '일월화수목금토';
const pad = (n: number) => String(n).padStart(2, '0');
export const dateKey = (d: Date) => `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}`;
const after = (now: Date, days: number) => new Date(now.getFullYear(), now.getMonth(), now.getDate() + days);
const DATE = /^(?:(\d{4})-(\d\d)-(\d\d)|(오늘|내일|모레|글피)|(이번\s*주|다음\s*주)?\s*([일월화수목금토])요일|(?:(\d{1,2})\s*월\s*)?(\d{1,2})\s*일)(?:까지|에|로|으로)?(?=\s|$)\s*/;
const TIME = /^(?:(오전|오후|아침|낮|저녁|밤)\s*)?(?:(\d{1,2}):(\d\d)|(\d{1,2})\s*시(?:\s*(?:(\d{1,2})\s*분|(반)))?)(?:까지|에|로|으로)?(?=\s|$)\s*/;

function readDate(m: RegExpExecArray, now: Date): string | null {
  const [, year, month, day, word, week, weekday, onMonth, onDay] = m;
  if (year) return dateKey(new Date(Number(year), Number(month) - 1, Number(day))) === `${year}-${month}-${day}` ? `${year}-${month}-${day}` : null;
  if (word) return dateKey(after(now, ['오늘', '내일', '모레', '글피'].indexOf(word)));
  if (weekday) {
    // 한 주는 월요일에 시작한다. '금요일'은 다가오는 금요일, '다음 주 금요일'은 다음 주의 금요일이다
    const order = (DAYS.indexOf(weekday) + 6) % 7;
    const today = (now.getDay() + 6) % 7;
    if (!week) return dateKey(after(now, (order - today + 7) % 7));
    return dateKey(after(now, order - today + (week.startsWith('다음') ? 7 : 0)));
  }
  const date = new Date(now.getFullYear(), onMonth ? Number(onMonth) - 1 : now.getMonth(), Number(onDay));
  if (date.getDate() !== Number(onDay)) return null;
  // 이미 지난 날짜는 다음 달이나 내년을 뜻한다
  if (dateKey(date) < dateKey(now)) date[onMonth ? 'setFullYear' : 'setMonth']((onMonth ? now.getFullYear() : now.getMonth()) + 1);
  return dateKey(date);
}

function readTime([, half, hour, minute, oclock, minutes, thirty]: RegExpExecArray): string | null {
  let h = Number(hour ?? oclock);
  const m = Number(minute ?? minutes ?? (thirty ? 30 : 0));
  if (h > 24 || m > 59) return null;
  if (half && /오후|낮|저녁|밤/.test(half) && h < 12) h += 12;
  if (half && /오전|아침/.test(half) && h === 12) h = 0;
  if (half === '밤' && Number(hour ?? oclock) === 12) h = 0;
  if (!half && !hour && h >= 1 && h <= 6) h += 12; // '3시 회의'는 오후로 본다
  return `${pad(h % 24)}:${pad(m)}`;
}

// 문장 앞에 붙은 날짜와 시각을 떼어 낸다. "내일 3시에 회의" → 회의, 내일, 15:00
export function splitWhen(input: string, now = new Date()): { text: string; due?: string; at?: string } {
  let text = input.trim();
  const when: { due?: string; at?: string } = {};
  const day = DATE.exec(text);
  const due = day && readDate(day, now);
  if (due) {
    when.due = due;
    text = text.slice(day[0].length);
  }
  const clock = TIME.exec(text);
  const at = clock && readTime(clock);
  if (at) {
    when.at = at;
    text = text.slice(clock[0].length);
  }
  return { text: text.trim(), ...when };
}

// 모델이나 문장에서 나온 값을 실행할 수 있는 명령으로 바꾼다. 아는 값이 아니면 버린다
export function toCommand(type: unknown, value: unknown, tasks: TaskRef[], now = new Date()): Command | null {
  if (type === 'todo_add') {
    const { text, ...when } = splitWhen(cleanText(value, TASK_LENGTH + 30), now);
    const name = text.slice(0, TASK_LENGTH);
    return name ? { type, text: name, ...when } : null;
  }
  // AI가 주는 값은 'id 날짜 시각' 순서다
  if (type === 'todo_move') {
    const [, id = '', rest = ''] = /^(\S+)\s+(.+)$/.exec(cleanText(value, 100)) ?? [];
    const { text, due, at } = splitWhen(rest, now);
    return due && !text && tasks.some((t) => t.id === id) ? { type, id, due, ...(at && { at }) } : null;
  }
  if (type === 'todo_list') return { type };
  if (type === 'todo_done') return tasks.some((t) => t.id === value) ? { type, id: value as string } : null;
  if (type === 'focus_start') return FOCUS_MINUTES.includes(Number(value)) ? { type, minutes: Number(value) } : null;
  if (type === 'music_play' || type === 'music_stop' || type === 'music_next') return { type };
  return null;
}

// AI 없이도 또렷한 부탁은 바로 알아듣는다. 문장 전체가 맞을 때만 실행한다.
// "추가하지 마", "시작할까?"처럼 부탁이 아닌 말은 대화로 넘긴다.
const PLEASE = '(?:해|해요|해\\s*줘|해\\s*줘요|해\\s*주세요|해\\s*줄래요?|해\\s*놔|해\\s*둬)';
const ADD = new RegExp(`^(?:(?:오늘\\s*)?할\\s*일(?:에|로)?\\s+)?["'“]?(.+?)["'”]?(?:을|를)?\\s*(?:할\\s*일(?:에|로)\\s*)?(?:추가|등록)\\s*${PLEASE}$`);
const DONE = /^["'“]?(.+?)["'”]?(?:을|를|은|는)?\s*(?:다\s*)?(?:끝냈어|끝났어|했어|완료했어|완료)요?$/;
const START = /^(?:(10|25|50)\s*분(?:만|짜리)?\s*)?(?:집중\s*)?(?:시작|집중)(?:하자|할게|할래|해|해\s*줘|해\s*주세요|합시다)?요?$/;
// '보고서 금요일로 미뤄 줘'
const MOVE = /\s(?:미뤄|옮겨|바꿔|미룰래|변경\s*해)\s*(?:줘|줘요|주세요|줄래요?)?$/;
// '오늘 뭐 남았어?'. 묻는 말이라 물음표가 있어도 알아듣는다
const LIST = /^(?:(오늘|내일|모레|이번\s*주)\s*)?(?:(?:나|내|제)\s*)?(?:할\s*일|일정|뭐|뭘|일)(?:이|은|는|을)?\s*(?:뭐|뭐가|얼마나|몇\s*개|좀|더)?\s*(?:남았(?:어|지|나)|남았더라|있(?:어|지|나|더라)|해야\s*(?:해|하지|돼|되지)|알려\s*줘|보여\s*줘|읽어\s*줘)(?:요|주세요)?$/;
const MUSIC = '(?:음악|노래|브금|플레이리스트)';
const PLAY = new RegExp(`^${MUSIC}(?:을|를)?\\s*(?:좀\\s*|하나\\s*)?(?:틀어|켜|재생\\s*해)\\s*(?:줘|줘요|주세요|줄래요?|봐)?$`);
const STOP = new RegExp(`^${MUSIC}(?:을|를)?\\s*(?:좀\\s*|그만\\s*)?(?:꺼|멈춰|정지\\s*해|틀어\\s*그만)\\s*(?:줘|줘요|주세요|줄래요?)?$`);
const NEXT = /^(?:다음|다른)\s*(?:곡|노래|음악)(?:으로|로)?\s*(?:(?:틀어|넘겨|넘어가|바꿔|재생\s*해)\s*(?:줘|줘요|주세요|줄래요?)?)?$/;

const squash = (text: string) => text.replace(/[\s"'“”.,!~]/g, '').toLowerCase();

// 하나로 좁혀질 때만 고른다
function findTask(name: string, tasks: TaskRef[]): TaskRef | null {
  const want = squash(name);
  const found = want.length >= 2 ? tasks.filter((t) => squash(t.text).includes(want) || want.includes(squash(t.text))) : [];
  return found.length === 1 ? found[0] : null;
}

export function parseCommand(input: string, tasks: TaskRef[], now = new Date()): Command | null {
  const asked = LIST.exec(input.trim().replace(/[.!?~]+$/, '').trim());
  if (asked) {
    const { due } = splitWhen(asked[1] ?? '', now);
    return { type: 'todo_list', ...(due && { due }) };
  }
  if (/\?/.test(input)) return null;
  const text = input.trim().replace(/[.!~]+$/, '').trim();
  if (PLAY.test(text)) return { type: 'music_play' };
  if (STOP.test(text)) return { type: 'music_stop' };
  if (NEXT.test(text)) return { type: 'music_next' };
  const start = START.exec(text);
  if (start) return { type: 'focus_start', minutes: Number(start[1] ?? 0) }; // 0이면 화면에서 고른 시간
  const add = ADD.exec(text);
  if (add) return toCommand('todo_add', add[1], tasks, now);
  if (MOVE.test(text)) {
    // 할 일 이름과 날짜의 경계는 목록에 있는 이름으로 찾는다
    const words = text.replace(MOVE, '').split(/\s+/);
    for (let i = 1; i < words.length; i++) {
      const { text: rest, due, at } = splitWhen(words.slice(i).join(' '), now);
      const found = due && !rest ? findTask(words.slice(0, i).join(' ').replace(/(?:을|를|은|는)$/, ''), tasks) : null;
      if (due && found) return { type: 'todo_move', id: found.id, due, ...(at && { at }) };
    }
    return null;
  }
  const done = DONE.exec(text);
  if (done) {
    const found = findTask(done[1], tasks);
    if (found) return { type: 'todo_done', id: found.id };
  }
  return null;
}

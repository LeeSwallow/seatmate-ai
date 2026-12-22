// 저장소의 대사를 채팅 학습 자료로 바꾼다:  node build_seed.mjs
// 하린의 말은 모두 원본에서 가져오고, audit.json의 status가 rejected가 아닌 줄만 제안 글로 바꾼다. 여기서 하린의 말을 새로 짓지 않는다.
// 새로 적은 것은 두 가지뿐이다: 상황을 알려 주는 글(cue가 true인 줄)과 짧은 사용자 말(user_from이 new인 줄).
import assert from 'node:assert/strict';
import { readFileSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { pathToFileURL } from 'node:url';
import { CASUAL, POLITE, ASKS, CUES, SKIP_CHAT, WORK } from './seed_inputs.mjs';
import { HERE, REPO, byId, commands, lines, prompt, rules, story } from './repo_lines.mjs';

const { toUser } = await import(pathToFileURL(join(REPO, 'server/campus.ts')).href);
const audit = JSON.parse(readFileSync(join(HERE, 'audit.json'), 'utf8'));
const fixed = new Map([...audit.items, ...audit.twins].filter((i) => i.status !== 'rejected').flatMap((i) => i.apply_to.map((id) => [id, i.proposed])));
for (const id of fixed.keys()) assert.ok(byId.has(id), `감사에 없는 id: ${id}`);
const say = (l) => fixed.get(l.id) ?? l.text;

// ---------- 상태. 같은 장면이면 늘 같은 값이 나온다 ----------
const hash = (s) => [...s].reduce((n, c) => (Math.imul(n, 31) + c.codePointAt(0)) >>> 0, 7);
const pick = (list, key) => list[hash(key) % list.length];
const TASKS = {
  campus: [['토익 단어 30개', '통계 과제'], ['논문 2장 초고', '발표 자료 만들기'], ['독후감 쓰기'], ['영어 회화 연습', '이력서 고치기', '통계 과제'], ['시험 범위 정리', '토익 단어 30개']],
  office: [['주간 보고서', '회의록 정리'], ['견적서 검토', '메일 답장'], ['발표 자료 만들기'], ['토익 단어 30개', '주간 보고서', '거래처 연락'], ['예산표 정리', '회의록 정리']],
};
const DATES = ['2026-04-21', '2026-05-13', '2026-07-09', '2026-09-08', '2026-10-14', '2026-10-22', '2026-11-18', '2026-12-16'];
const AFFECTION = { 1: 6, 2: 48, 3: 104, 4: 182 };
const HOURS = { morning: [8, 40], day: [14, 20], sunset: [18, 10], night: [22, 30] };
const task = (text) => ({ id: hash(text).toString(16).padStart(8, '0').slice(0, 8), text });

function stateFor(key, place, level, when = {}, more = {}) {
  const date = more.date ?? (when.weekday === 5 ? '2026-10-16' : when.date ? `2026-${pick([when.date].flat(), key)}` : pick(DATES, key));
  const [hour, minute] = HOURS[when.time] ?? pick([[10, 20], [13, 40], [15, 10], [16, 30], [20, 15]], key);
  const { date: _, tasks = pick(TASKS[place], key), ...rest } = more;
  return {
    place, affection: AFFECTION[level], total: Math.max(when.total ?? 0, [25, 110, 230, 420][level - 1]), days: Math.max(when.days ?? 1, [1, 4, 9, 15][level - 1]), todayCount: when.today ?? 1, date,
    tasks: tasks.map(task), doneToday: [], focusTask: '', memories: [], playing: '', view: '', mode: 'idle',
    weekday: new Date(`${date}T12:00:00`).getDay(), hour, minute, ...rest,
  };
}

// ---------- 상황 글 ----------
// AI가 실제로 받는 사건(arrive, comeback, complete, quiet, headpat, poke, cheek, quit)은 server/prompt.ts의 글을 그대로 쓴다.
// 나머지는 앱에서 정해진 대사로만 나오는 장면이라 서버에 글이 없다. 무슨 일인지 적어 주지 않으면 모델이 아무 때나 그 이야기를 꺼내게 된다
const EVENT_OF = { arrive: 'arrive', complete: 'complete', silence: 'quiet', quit: 'quit', headpat: 'headpat', poke: 'poke', cheek: 'cheek' };
const BASE = {
  arrive: '대리님이 방금 자리에 앉았다.', complete: '대리님이 25분 집중을 끝까지 해냈다. 이제 휴식 시간이다.', breakEnd: '휴식 시간이 끝났다.', start: '대리님이 25분 집중을 시작한다.', back: '대리님이 잠깐 자리를 비웠다가 돌아왔다.',
  focusTouch: '대리님이 집중하는 도중에 하린을 톡 건드렸다.', cheekMad: '대리님이 장난으로 하린의 볼을 몇 번이나 계속 찔렀다.', refuse: '대리님이 하린의 몸에 손을 대려고 했다. 하린은 장난으로 넘기지 않고 분명하게 거절한다.', reveal: '',
};
const plain = (scene) => scene.replace(/-\d$/, '');
const cueOf = (place, scene) => CUES[`${place}/${scene}`] ?? CUES[scene] ?? CUES[plain(scene)] ?? '';
const SAME = { 'plant-professor': 'plant', 'plant-boss': 'plant', pocky: 'pepero', 'pepero-day': 'pepero', 'empty-floor': 'overtime', night: 'overtime', 'first-period': 'half-awake', 'task-check-close': 'task-check', 'arrive-morning': 'arrive', 'arrive-day': 'arrive', 'arrive-sunset': 'arrive', 'arrive-night': 'arrive' };
// 회사와 대학교, 존댓말과 반말에 같은 대사가 있으므로 학습과 평가로 나눌 때 함께 움직이게 묶는다
const groupOf = (scene) => SAME[plain(scene)] ?? plain(scene);

// ---------- 줄 만들기 ----------
const rows = [];
const excluded = [];
const used = new Set();
const skip = (l, why) => excluded.push({ id: l.id, text: l.text, why });

function add(id, l, { history, state, custom, target, actions = [], safety = 'ok', level, fill = {}, userFrom = null, register, tier, once = false }) {
  const put = (text) => text.replace(/\{(\w+)\}/g, (_, k) => (assert.ok(fill[k], `${id}: {${k}}`), fill[k]));
  const flat = (content) => (typeof content === 'string' ? content : content.map((c) => c.text).join(''));
  const messages = [{ role: 'system', content: prompt.systemFor({ state }) }];
  for (const m of prompt.buildMessages({ history, state })) {
    // 앱은 하린의 말풍선을 하나씩 따로 기록한다. Gemma 4의 채팅 틀은 이어진 assistant를 띄어쓰기 없이 붙이므로 여기서 한 칸 띄워 합친다
    if (m.role === 'assistant' && messages.at(-1).role === 'assistant') messages.at(-1).content += ` ${flat(m.content)}`;
    else messages.push({ role: m.role, content: flat(m.content) });
  }
  if (custom !== undefined) {
    const at = messages.find((m) => m.role === 'user' && m.content.startsWith('[상황]'));
    at.content = `[상황] ${put(l.place === 'campus' ? toUser(custom) : custom)}`;
  }
  for (const m of messages) if (m.role === 'assistant') m.content = put(m.content);
  const reply = { safety, actions, beats: target.map((b) => ({ text: put(say(b)), emotion: b.emotion, gesture: b.gesture })), memory: '' };
  assert.ok(reply.beats.length >= 1 && reply.beats.length <= rules.LIMITS.beats, `${id}: beats ${reply.beats.length}`);
  assert.deepEqual(messages.slice(-2).map((m) => m.role), ['user', 'system']);
  target.forEach((b) => used.add(b.id));
  rows.push({
    id, group: groupOf(l.scene), place: l.place, level, levels: l.levels, trigger: l.trigger, type: l.type, register: register ?? (l.place === 'campus' || level >= 3 ? 'banmal' : 'polite'),
    runtime: tier, once, corrected: target.some((b) => fixed.has(b.id)), shared: l.shared, lines: target.map((b) => b.id), from_user: history.at(-1).role === 'user', user_from: userFrom, cue: custom !== undefined,
    task_ids: state.tasks.map((x) => x.id), messages, reply,
  });
}

// ---------- 1. 장면 ----------
const scenes = new Map();
for (const l of lines) if (!['chat', 'command'].includes(l.type) && !['open-chat', 'voice-preview'].includes(l.scene)) scenes.set(`${l.place}/${l.scene}`, [...(scenes.get(`${l.place}/${l.scene}`) ?? []), l]);
for (const [key, all] of scenes) {
  const first = all[0];
  const { place, scene, when } = first;
  const trigger = first.trigger[0];
  const beats = all.filter((l) => l.id.includes('/beat/'));
  const spoken = beats.filter((b) => b.who === 'harin');
  const minutes = when.minutes ?? 25;
  const known = scene.startsWith('comeback') ? 'comeback' : EVENT_OF[trigger];
  const event = { role: 'event', event: known ?? 'arrive', ...(known === 'comeback' && { value: 5 }), ...(known === 'complete' && { value: minutes }) };
  const leftover = scene.startsWith('leftover');
  const once = first.type === 'story';
  const setup = (salt) => {
    // 말을 놓자고 하는 말은 아직 존댓말을 쓰는 사이에서 나온다
    // 이야기는 열리자마자 나오므로 가장 낮은 단계, 나머지는 돌아가며 하나를 고른다
    const level = scene === 'talk-casual' && salt === '/open' ? 2 : once ? first.levels[0] : pick(first.levels, key + salt);
    const state = stateFor(key + salt, place, level, when, {
      mode: ['complete', 'silence', 'reveal'].includes(trigger) ? 'break' : 'idle',
      ...(trigger === 'arrive' && { todayCount: 0 }), ...(scene === 'first-hello' && { total: 0 }), ...(leftover && { tasks: WORK[place] }), ...(scene.startsWith('remember') && { memories: ['금요일에 토익 시험이 있다'] }),
    });
    if (trigger === 'complete') state.focusTask = state.tasks[0].text;
    const fill = { note: hash(key + salt) % 2 ? '이번엔 25분 할 것 같다' : `${state.tasks.at(-1).text}부터 끝낼 것 같다`, leftover: state.tasks[0].text, memory: '금요일에 토익 시험이 있다', task: state.tasks[0].text };
    const cue = cueOf(place, scene);
    const seen = beats.filter((b) => b.who === 'narration').map(say).join(' ');
    const custom = cue || !known ? [BASE[trigger].replace('25분', `${minutes}분`), cue, seen].filter(Boolean).join(' ') : undefined;
    return { level, state, fill, custom };
  };
  const tier = first.ai ? 'ai' : 'scripted';
  if (spoken.length && scene.startsWith('remember')) spoken.forEach((l) => skip(l, '저장된 메모를 그대로 읽는 틀이라 낭독처럼 들린다 (audit.json의 structural)'));
  else if (spoken.length) add(`seed/${key}/open`, first, { ...setup('/open'), history: [event], target: spoken, tier, once, register: scene === 'talk-casual' ? 'polite' : undefined, actions: leftover ? [{ type: 'focus_start', value: '10', asked: false }] : [] });
  all.filter((l) => l.part === 'variant').forEach((v, i) => add(`seed/${key}/variant/${i}`, v, { ...setup(`/v${i}`), history: [event], target: [v], tier }));
  for (let i = 0; byId.has(`${key}/choice/${i}/text`); i++) {
    const text = byId.get(`${key}/choice/${i}/text`);
    const reply = byId.get(`${key}/choice/${i}/reply`);
    const s = setup(`/c${i}`);
    const actions = reply.act ? [{ type: reply.act.type, value: String(reply.act.minutes), asked: true }] : scene.startsWith('task-check') && i === 0 ? [{ type: 'todo_done', value: s.state.tasks[0].id, asked: true }] : [];
    const history = [event, ...spoken.map((b) => ({ role: 'assistant', text: say(b) })), { role: 'user', text: say(text) }];
    add(`seed/${key}/choice/${i}`, reply, { ...s, history, target: [reply], tier: 'scripted', once, register: scene === 'talk-casual' ? 'switch' : undefined, actions, userFrom: 'repo' });
  }
}

// ---------- 2. 잡담 ----------
// 앞말이 있어야 뜻이 통하는 대답
const before = (place, close) => {
  const chat = (kind, i) => byId.get(place === 'campus' ? `campus/chat/${kind}/${i}` : `office/chat-${close ? 'close' : 'polite'}/${kind}/${i}`);
  const scene = (name, i) => byId.get(`${place}/${place === 'office' && close ? `${name}-3` : name}/variant/${i}`);
  const sulk = (i) => [{ role: 'user', text: (close ? CASUAL : POLITE).dislike[i][0] }, { role: 'assistant', text: say(chat('dislike', i)) }];
  const done = (l) => [{ role: 'event', event: 'complete', value: 25 }, { role: 'assistant', text: say(l) }];
  const poke = byId.get(close ? `${place}/poke-3/variant/0` : 'office/poke-1/variant/0');
  // 하린이 말을 잘못 알아듣고 엉뚱하게 대답한 뒤
  const off = (i) => (i ? [{ role: 'user', text: close ? '이 노래 별로야' : '이 노래 별로예요' }, { role: 'assistant', text: say(chat('meal', 0)) }] : [{ role: 'user', text: close ? '점심 뭐 먹지' : '점심 뭐 먹죠?' }, { role: 'assistant', text: say(chat('ate', 0)) }]);
  return { confused: off, joking: sulk, sulking: sulk, no: (i) => (i ? [{ role: 'event', event: 'poke' }, { role: 'assistant', text: say(poke) }] : done(scene('break-end', 0))) };
};
const SAFETY = { crisis: 'crisis', care: 'care', selfdown: 'care' };
const ONLY_EARLY = ['campus/chat/crush/1', 'campus/chat/blush/1']; // 이 두 제안은 1, 2단계용이다
for (const l of lines.filter((x) => x.type === 'chat')) {
  if (SKIP_CHAT[l.kind]) { skip(l, SKIP_CHAT[l.kind]); continue; }
  const i = Number(l.id.split('/').at(-1));
  const close = l.place === 'campus' || l.id.includes('chat-close');
  const texts = (close ? CASUAL : POLITE)[l.kind];
  const crisis = l.kind === 'crisis';
  // 위기는 대사가 하나라 사용자 말 둘을 모두 쓴다. 둘째는 앱의 낱말 검사에 안 걸리는 돌려 한 말이다
  for (const [j, [text, from]] of crisis ? [...texts.entries()] : [[i, texts[i]]]) {
    if (!(crisis && j === 1)) assert.equal(story.kindOf(text), l.kind, `${l.id}: ${text} → ${story.kindOf(text)}`);
    const levels = (crisis && l.place === 'office') || (ONLY_EARLY.includes(l.id) && fixed.has(l.id)) ? [1, 2] : l.levels;
    const level = pick(levels, l.id + j);
    const state = stateFor(l.id + j, l.place, level, {}, { mode: hash(l.id) % 2 ? 'break' : 'idle' });
    assert.equal(commands.parseCommand(text, state.tasks), null, text);
    // "딱 10분만 해 봐"는 하린이 권하는 말이라 버튼으로 나온다
    const actions = l.kind === 'lazy' && i === 1 ? [{ type: 'focus_start', value: '10', asked: false }] : [];
    add(`seed/${l.id}${crisis ? `/${j}` : ''}`, { ...l, levels }, { history: [...(before(l.place, close)[l.kind]?.(i) ?? []), { role: 'user', text }], state, target: [l], level, safety: SAFETY[l.kind] ?? 'ok', actions, userFrom: from, tier: 'ai' });
  }
}

// ---------- 3. 부탁 ----------
const DAY = '2026-12-16'; // 수요일
const NOW = new Date(2026, 11, 16, 15, 10);
const idOf = (place, i) => task(WORK[place][i]).id;
for (const l of lines.filter((x) => x.type === 'command')) {
  const ask = ASKS[`${l.command}/${l.set === 'failed' ? 'failed' : l.id.split('/').at(-1)}`];
  if (!ask) { skip(l, '실행이 실패했을 때 화면이 하는 말이다. 모델은 실패를 알 수 없다'); continue; }
  // 단계와 상관없는 혼잣말(failed)은 회사에서 존댓말을 쓰는 사용자와 짝지어 한 번 쓴다
  const level = pick(l.set === 'failed' && l.place === 'office' ? [1, 2] : l.levels, l.id);
  const raw = ask[l.place === 'campus' ? 'campus' : level >= 3 ? 'close' : 'polite'] ?? ask.close;
  const text = raw.replace('{일}', WORK[l.place][0]);
  const state = stateFor(l.id, l.place, level, {}, { date: DAY, tasks: WORK[l.place], ...ask.state });
  const actions = ask.does ? [{ type: ask.does[0], value: (ask.does[l.place === 'campus' && ask.does[2] ? 2 : 1] ?? '').replace('{0}', idOf(l.place, 0)).replace('{1}', idOf(l.place, 1)), asked: true }] : [];
  assert.equal(commands.parseCommand(text, state.tasks, NOW), null, `앱이 AI보다 먼저 알아듣는 말: ${text}`);
  for (const a of actions) assert.ok(commands.toCommand(a.type, a.value, state.tasks, NOW), `${l.id}: 실행할 수 없는 값 ${a.value}`);
  add(`seed/${l.id}`, l, { history: [{ role: 'user', text }], state, target: [l], level, actions, userFrom: raw === ask.close ? (ask.from ?? 'new') : 'new', tier: 'ai', register: l.set === 'failed' ? 'any' : undefined });
}
// 남은 일을 읽어 주는 말은 story.ts의 tasksAloud가 만든다
for (const [place, level, text] of [['campus', 2, '내가 오늘 뭐 하기로 했더라?'], ['campus', 3, '나 뭐 남았는지 좀 말해 줄래?'], ['office', 1, '제가 오늘 뭐 하기로 했더라요?'], ['office', 4, '나 뭐 남았는지 좀 말해 줄래?']]) {
  const names = level % 2 ? WORK[place].slice(0, 1) : WORK[place];
  const state = stateFor(`aloud${place}${level}`, place, level, {}, { date: DAY, tasks: names });
  const [emotion, line, gesture = 'none'] = story.tasksAloud(names, place === 'campus' ? 3 : level)[0];
  assert.equal(commands.parseCommand(text, state.tasks, NOW), null, text);
  const l = { id: `${place}/tasks-aloud/${names.length}`, place, scene: 'command-todo_list', type: 'command', trigger: ['command'], levels: place === 'campus' ? [1, 2, 3, 4] : level > 2 ? [3, 4] : [1, 2], shared: true, text: line, emotion, gesture };
  add(`seed/${l.id}/${level}`, l, { history: [{ role: 'user', text }], state, target: [l], level, userFrom: 'new', tier: 'ai' });
}
for (const place of ['campus', 'office']) skip(byId.get(`${place}/voice-preview/line/0`), '설정 화면에서 목소리를 들어 보는 글이다');

// ---------- 확인하고 쓴다 ----------
assert.equal(new Set(rows.map((r) => r.id)).size, rows.length);
const missing = lines.filter((l) => l.who === 'harin' && !used.has(l.id) && !excluded.some((e) => e.id === l.id));
assert.deepEqual(missing.map((l) => l.id), [], '쓰지도 빼지도 않은 대사');
writeFileSync(join(HERE, 'seed.jsonl'), `${rows.map((r) => JSON.stringify(r)).join('\n')}\n`);
const count = (of) => Object.fromEntries(Object.entries(Object.groupBy(rows, (r) => String(of(r)))).map(([k, v]) => [k, v.length]));
const meta = {
  rows: rows.length, unique_replies: new Set(rows.map((r) => r.reply.beats.map((b) => b.text).join(' '))).size, groups: new Set(rows.map((r) => r.group)).size,
  by_place_register: count((r) => `${r.place} ${r.register}`), by_place_level: count((r) => `${r.place} ${r.level}`), by_type: count((r) => r.type), by_runtime: count((r) => r.runtime), campus_runtime_ai: rows.filter((r) => r.place === 'campus' && r.runtime === 'ai').length,
  corrected: rows.filter((r) => r.corrected).length, user_from: count((r) => r.user_from), with_cue: rows.filter((r) => r.cue).length, safety: count((r) => r.reply.safety),
  actions: count((r) => r.reply.actions.map((a) => `${a.type}${a.asked ? '' : ' (권함)'}`).join('+') || '없음'), prior_assistant_turns: count((r) => r.messages.filter((m) => m.role === 'assistant').length),
  memory_filled: rows.filter((r) => r.reply.memory).length, prompt_version: prompt.PROMPT_VERSION, excluded: excluded.length,
};
writeFileSync(join(HERE, 'seed_meta.json'), `${JSON.stringify({ ...meta, excluded_lines: excluded }, null, 1)}\n`);
console.log(JSON.stringify(meta, null, 1));

// Study-Companion의 대사를 읽어 id를 붙인다. 원본 저장소는 읽기만 한다.
// 다른 스크립트가 가져다 쓴다. 직접 실행하면 lines.json을 만든다:  node repo_lines.mjs
import { readFileSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

export const HERE = dirname(fileURLToPath(import.meta.url));
export const REPO = process.env.STUDY_COMPANION ?? 'D:/Workspace/Projects/Study-Companion';
const load = (path) => import(pathToFileURL(join(REPO, path)).href);
const read = (path) => readFileSync(join(REPO, path), 'utf8').split(/\r?\n/);

export const story = await load('src/story.ts');
export const campus = await load('src/campus.ts');
export const rules = await load('shared/rules.ts');
export const commands = await load('shared/commands.ts');
export const prompt = await load('server/prompt.ts');

const FILES = Object.fromEntries(['src/campus.ts', 'src/story.ts', 'src/app/storyteller.ts', 'src/app/conversation.ts', 'src/config/voice.ts'].map((f) => [f, read(f)]));
// 대사가 적힌 줄 번호. 같은 글이 여러 번 나오면 장면 id 뒤에서 처음 나오는 줄을 쓴다
function where(file, text, after) {
  const rows = FILES[file];
  const from = after ? Math.max(0, rows.findIndex((r) => r.includes(after))) : 0;
  let at = rows.findIndex((r, i) => i >= from && r.includes(text));
  if (at < 0) at = rows.findIndex((r) => r.includes(text));
  if (at < 0) throw new Error(`${file}에 없는 대사: ${text}`);
  return `${file}:${at + 1}`;
}

const POLITE_END = /(요|니다|세요|죠)[.?!,]|(요|죠)$/;
const lines = [];
const add = (line) => {
  if (lines.some((l) => l.id === line.id)) throw new Error(`겹친 id: ${line.id}`);
  lines.push(line);
};

const levelsOf = (when = {}) => {
  if (when.onlyLevel !== undefined) return [when.onlyLevel].flat();
  if (when.casual) return [3];
  return [1, 2, 3, 4].filter((l) => l >= (when.level ?? 1));
};

function addScenes(place, scenes) {
  for (const s of scenes) {
    const twin = place === 'campus' ? story.SCENES.find((o) => o.id === s.id && (o.beats ?? o.variants) === (s.beats ?? s.variants)) : null;
    const file = place === 'office' || twin ? 'src/story.ts' : 'src/campus.ts';
    // 반말 짝이 있는 회사 존댓말 장면은 1, 2단계에서만 나온다
    let levels = levelsOf(s.when);
    if (place === 'office' && s.type !== 'story' && story.SCENES.some((o) => o.id === `${s.id}-3`)) levels = levels.filter((l) => l < 3);
    if (place === 'office' && ['arrive-morning', 'arrive-day', 'arrive-sunset', 'arrive-night', 'first-hello', 'first-finish', 'reveal-won', 'reveal-lost', 'promise-coffee'].includes(s.id)) levels = [1, 2];
    // 약속은 쪽지를 쓴 단계에서 정해진다(notes.ts의 PROMISES: 1 음료, 2 밥, 3 솔직한 답, 4 소원). 지키기 전에 한 단계 오를 수 있다
    const promised = { coffee: [1, 2], lunch: [2, 3], truth: [3, 4], wish: [4] }[s.when?.promise];
    if (promised) levels = promised.filter((l) => levels.includes(l));
    const base = { place, scene: s.id, trigger: [s.trigger].flat(), type: s.type, levels, when: s.when ?? {}, ...(s.ai && { ai: s.ai }), shared: Boolean(twin) };
    const push = (part, row, extra = {}) => {
      const [emotion, text, gesture = 'none', cue] = row;
      const id = `${place}/${s.id}/${part}`;
      add({ id, ...base, part: part.split('/')[0], who: cue?.who === 'me' ? 'narration' : 'harin', text, emotion, gesture, ...extra, ...(twin && { shared_with: `office/${s.id}/${part}` }), source: where(file, text, `'${s.id}'`) });
    };
    (s.beats ?? []).forEach((b, i) => push(`beat/${i}`, b));
    (s.variants ?? []).forEach((b, i) => push(`variant/${i}`, b));
    (s.choices ?? []).forEach((c, i) => {
      push(`choice/${i}/text`, [c.emotion, c.text], { who: 'user', bonus: c.bonus ?? 1 });
      push(`choice/${i}/reply`, [c.emotion, c.reply, c.gesture], { bonus: c.bonus ?? 1, ...(c.act && { act: c.act }), ...(c.note && { note: c.note }) });
    });
  }
}
addScenes('campus', campus.CAMPUS_SCENES);
addScenes('office', story.SCENES);

const chatLine = (id, place, kind, levels, [emotion, text, gesture = 'none'], file, extra = {}) =>
  add({ id, place, scene: `chat-${kind}`, trigger: ['chat'], type: 'chat', kind, levels, when: {}, shared: false, part: 'chat', who: 'harin', text, emotion, gesture, ...extra, source: where(file, text) });
for (const [kind, rows] of Object.entries(campus.CAMPUS_CHAT)) {
  const twin = story.CHAT_CLOSE[kind] === rows;
  rows.forEach((row, i) => chatLine(`campus/chat/${kind}/${i}`, 'campus', kind, [1, 2, 3, 4], row, twin ? 'src/story.ts' : 'src/campus.ts', twin ? { shared: true, shared_with: `office/chat-close/${kind}/${i}` } : {}));
}
for (const [kind, rows] of Object.entries(story.CHAT_FALLBACK)) rows.forEach((row, i) => chatLine(`office/chat-polite/${kind}/${i}`, 'office', kind, kind === 'crisis' ? [1, 2, 3, 4] : [1, 2], row, 'src/story.ts'));
for (const [kind, rows] of Object.entries(story.CHAT_CLOSE)) rows.forEach((row, i) => chatLine(`office/chat-close/${kind}/${i}`, 'office', kind, [3, 4], row, 'src/story.ts'));

// 부탁받은 일을 한 뒤의 말. close와 failed는 대학교에서도 그대로 쓴다
for (const [type, sets] of Object.entries(story.COMMAND_LINES))
  for (const [set, rows] of Object.entries(sets))
    rows.forEach(([emotion, text, gesture = 'none'], i) => {
      const row = (place, levels, extra = {}) => add({ id: `${place}/command/${type}/${set}/${i}`, place, scene: `command-${type}`, trigger: ['command'], type: 'command', command: type, set, levels, when: {}, shared: false, part: 'command', who: 'harin', text, emotion, gesture, ...extra, source: where('src/story.ts', text, `${type}: {`) });
      if (set !== 'polite') row('campus', [1, 2, 3, 4], { shared: true, shared_with: `office/command/${type}/${set}/${i}` });
      row('office', { polite: [1, 2], close: [3, 4], failed: [1, 2, 3, 4] }[set]);
    });

// 화면 코드 안에 적힌 대사. 가져올 수 없어 글을 옮겨 적고, 원본에 있는지 where가 확인한다
const loose = (id, place, levels, who, emotion, text, file, extra = {}) => add({ id, place, scene: id.split('/')[1], trigger: ['complete'], type: 'ambient', levels, when: {}, shared: false, part: 'loose', who, text, emotion, gesture: 'none', ...extra, source: where(file, text) });
const CLOSE_CHECK = [['beat/0', 'harin', 'neutral', '이건 다 끝났어?'], ['choice/0/text', 'user', 'happy', '응, 다 끝냈어'], ['choice/0/reply', 'harin', 'happy', '오, 잘했다. 목록에도 체크해 둘게.'], ['choice/1/text', 'user', 'neutral', '아직 남았어'], ['choice/1/reply', 'harin', 'neutral', '그래, 좀 쉬고 이어서 하자.']];
const POLITE_CHECK = [['beat/0', 'harin', 'neutral', '이건 다 끝났어요?'], ['choice/0/text', 'user', 'happy', '네, 다 끝냈어요'], ['choice/0/reply', 'harin', 'happy', '오, 잘됐네요. 목록에도 체크해 둘게요.'], ['choice/1/text', 'user', 'neutral', '아직 남았어요'], ['choice/1/reply', 'harin', 'neutral', '네, 좀 쉬고 이어서 해요.']];
for (const [part, who, emotion, text] of CLOSE_CHECK) {
  loose(`campus/task-check/${part}`, 'campus', [1, 2, 3, 4], who, emotion, text, 'src/app/storyteller.ts', { shared: true, shared_with: `office/task-check-close/${part}` });
  loose(`office/task-check-close/${part}`, 'office', [3, 4], who, emotion, text, 'src/app/storyteller.ts');
}
for (const [part, who, emotion, text] of POLITE_CHECK) loose(`office/task-check/${part}`, 'office', [1, 2], who, emotion, text, 'src/app/storyteller.ts');
loose('campus/open-chat/narration/0', 'campus', [1, 2, 3, 4], 'narration', 'neutral', '하린이 이쪽을 본다.', 'src/app/conversation.ts', { shared: true });
loose('campus/voice-preview/line/0', 'campus', [1, 2, 3, 4], 'harin', 'smirk', '안녕하세요, 옆자리 서하린이에요. 오늘은 뭐부터 할까요?', 'src/config/voice.ts', { shared: true, shared_with: 'office/voice-preview/line/0', trigger: ['settings'] });
loose('office/voice-preview/line/0', 'office', [1, 2, 3, 4], 'harin', 'smirk', '안녕하세요, 옆자리 서하린이에요. 오늘은 뭐부터 할까요?', 'src/config/voice.ts', { trigger: ['settings'] });

for (const l of lines) l.polite = POLITE_END.test(l.text.replace(/"[^"]*"/g, ''));
export { lines };
export const byId = new Map(lines.map((l) => [l.id, l]));

if (process.argv[1] && fileURLToPath(import.meta.url) === join(process.argv[1])) {
  writeFileSync(join(HERE, 'lines.json'), `[\n${lines.map((l) => `  ${JSON.stringify(l)}`).join(',\n')}\n]\n`);
  const count = (f) => lines.filter(f).length;
  const c = (l) => l.place === 'campus';
  console.log(JSON.stringify({
    all: lines.length,
    campus: count(c),
    campus_own: count((l) => c(l) && !l.shared),
    campus_shared: count((l) => c(l) && l.shared),
    campus_harin: count((l) => c(l) && l.who === 'harin'),
    campus_narration: count((l) => c(l) && l.who === 'narration'),
    campus_user_choice: count((l) => c(l) && l.who === 'user'),
    office: count((l) => l.place === 'office'),
    unique_harin_texts: new Set(lines.filter((l) => l.who === 'harin').map((l) => l.text)).size,
  }, null, 1));
}

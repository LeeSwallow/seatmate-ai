// 웹 버전의 대본(src/campus.ts, src/story.ts)을 이벤트 파일로 옮긴다. 웹 버전은 읽기만 한다.
//   node import_web.mjs [웹 버전 폴더]
// 함께 만드는 tests/fixtures/web_parity.json은 "같은 상황에서 웹 버전이 고른 장면"이다. 시험이 이것과 비교한다.
import { mkdirSync, writeFileSync } from 'node:fs';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const root = resolve(process.argv[2] ?? 'D:/Workspace/Projects/Study-Companion');
const here = dirname(fileURLToPath(import.meta.url));
const load = (path) => import(pathToFileURL(join(root, path)).href);
const [{ CAMPUS_SCENES }, { SCENES }, { chooseScene, TRIGGERS }] = await Promise.all([load('src/campus.ts'), load('src/story.ts'), load('src/director.ts')]);

const flat = (value) => (Array.isArray(value) ? value : [value]);
const day = (date) => Date.parse(`2024-${date}T00:00Z`) / 86400000;
// 이어지는 날짜는 '04-01~04-10'으로 줄여 적는다
function dates(value) {
  const list = flat(value);
  const inRow = list.length >= 3 && list.every((d, i) => i === 0 || day(d) === day(list[i - 1]) + 1);
  return inRow ? `${list[0]}~${list.at(-1)}` : value;
}
const cueOf = ({ before, after, look, shot, cut, who } = {}) => ({ ...(before && { before }), ...(after && { after }), ...(look && { look }), ...(shot && { shot }), ...(cut && { cut }), ...(who && { who }) });
const lineOf = ([emotion, text, motion, cue]) => ({ emotion, text, ...(motion && motion !== 'none' && { motion }), ...cueOf(cue) });
const choiceOf = ({ text, emotion, reply, gesture, bonus, note, act, cue }) => ({
  text, emotion, reply,
  ...(gesture && gesture !== 'none' && { motion: gesture }),
  affection: bonus ?? 1, // 웹 버전은 적지 않으면 1이다
  ...cueOf(cue),
  ...((note || act) && { effects: [...(note ? [{ type: 'note', ...note }] : []), ...(act ? [{ type: 'command', command: act.type, ...(({ type: _, ...rest }) => rest)(act) }] : [])] }),
});
const whenOf = ({ onlyLevel, date, ...rest }) => ({ ...rest, ...(onlyLevel !== undefined && { only_level: onlyLevel }), ...(date !== undefined && { date: dates(date) }) });
const TITLES = { sakura: ['벚꽃', 'flower'], 'rainy-season': ['장마', 'rain'], cicada: ['한여름', 'sun'], festival: ['학교 축제', 'star'], christmas: ['크리스마스', 'tree'], 'christmas-3': ['크리스마스', 'tree'], 'new-year': ['새해 첫날', 'star'], 'new-year-3': ['새해 첫날', 'star'], pocky: ['빼빼로 데이', 'candy'], pepero: ['빼빼로 데이', 'candy'], 'pepero-3': ['빼빼로 데이', 'candy'] };
const eventOf = (s) => ({
  id: s.id, type: s.type, trigger: flat(s.trigger),
  ...(s.repeat && { repeat: s.repeat }),
  ...(s.when && Object.keys(s.when).length && { when: whenOf(s.when) }),
  ...(s.ai && { ai: s.ai }),
  ...(s.beats && { beats: s.beats.map(lineOf) }),
  ...(s.variants && { variants: s.variants.map(lineOf) }),
  ...(s.choices && { choices: s.choices.map(choiceOf) }),
  ...(TITLES[s.id] && { calendar: { title: TITLES[s.id][0], stamp: TITLES[s.id][1] } }),
});

// 한 줄에 하나씩 읽히도록 안쪽의 짧은 것은 한 줄로 쓴다
function write(value, depth = 0) {
  const flatText = JSON.stringify(value, null, 1).replace(/\n\s*/g, ' ');
  if (typeof value !== 'object' || value === null || flatText.length + depth * 2 <= 150) return flatText;
  const pad = '  '.repeat(depth + 1);
  const end = '  '.repeat(depth);
  if (Array.isArray(value)) return `[\n${value.map((v) => pad + write(v, depth + 1)).join(',\n')}\n${end}]`;
  return `{\n${Object.entries(value).map(([k, v]) => `${pad}${JSON.stringify(k)}: ${write(v, depth + 1)}`).join(',\n')}\n${end}}`;
}

for (const [place, scenes, file] of [['campus', CAMPUS_SCENES, 'src/campus.ts'], ['office', SCENES, 'src/story.ts']]) {
  const dir = join(here, '../data', place);
  mkdirSync(dir, { recursive: true });
  for (const [i, type] of ['note', 'story', 'special', 'ambient'].entries()) {
    const events = scenes.filter((s) => s.type === type).map(eventOf);
    writeFileSync(join(dir, `${i + 1}0_web_${type}.json`), write({ _: `웹 버전 ${file}에서 tools/import_web.mjs로 옮긴 것이다. 고치려면 새 파일에 같은 id로 적어 덮어쓴다.`, place, order: 0, events }) + '\n');
  }
  console.log(place, scenes.length);
}

// ---------- 고르기 비교 ----------
let seed = 20261222;
const rnd = () => {
  seed = (seed + 0x6d2b79f5) | 0;
  let t = Math.imul(seed ^ (seed >>> 15), 1 | seed);
  t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
  return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
};
const one = (list) => list[Math.floor(rnd() * list.length)];
const DATES = ['12-24', '12-25', '01-01', '11-11', '04-01', '04-10', '04-11', '06-15', '06-30', '08-20', '11-05', '03-14', '09-02'];
const cases = [];
for (const [place, scenes] of [['campus', CAMPUS_SCENES], ['office', SCENES]]) {
  for (let i = 0; i < 250; i++) {
    const date = one(DATES);
    const today = `2026-${date}`;
    const seen = {};
    for (const s of scenes) if (s.type !== 'ambient' && rnd() < 0.55) seen[s.id] = rnd() < 0.5 ? today : '2026-01-02';
    const c = {
      day: today, date, weekday: Math.floor(rnd() * 7), time: one(['morning', 'day', 'sunset', 'night']), level: 1 + Math.floor(rnd() * 4), casual: rnd() < 0.2,
      total: Math.floor(rnd() * 900), days: Math.floor(rnd() * 16), today: Math.floor(rnd() * 6), offer: one([[], ['next'], ['first', 'next']]), result: one([null, null, 'won', 'lost']),
      promise: one([null, null, null, 'coffee', 'lunch', 'truth', 'wish']), leftover: rnd() < 0.3, memory: rnd() < 0.3, away: one([0, 1, 3, 9]), minutes: one([0, 10, 25, 50]), seen,
    };
    const trigger = one(TRIGGERS);
    cases.push({ place, trigger, context: c, want: chooseScene(scenes, trigger, c)?.id ?? '' });
  }
}
mkdirSync(join(here, '../tests/fixtures'), { recursive: true });
writeFileSync(join(here, '../tests/fixtures/web_parity.json'), `[\n${cases.map((c) => JSON.stringify(c)).join(',\n')}\n]\n`);
// 원본과 글자까지 같은지 보는 자료
writeFileSync(join(here, '../tests/fixtures/web_texts.json'), JSON.stringify(Object.fromEntries([['campus', CAMPUS_SCENES], ['office', SCENES]].map(([p, l]) => [p, Object.fromEntries(l.map((s) => [s.id, [...(s.beats ?? s.variants), ...(s.choices ?? []).map((c) => [c.emotion, c.reply, c.text])].map((x) => x[1])]))]))) + '\n');
console.log('cases', cases.length, 'none', cases.filter((c) => !c.want).length, 'kinds', new Set(cases.map((c) => c.want)).size);

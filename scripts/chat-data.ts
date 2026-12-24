// AI 없이 하는 대답의 규칙과 대사, AI에게 주는 설정을 웹에서 godot/modules/chat으로 옮긴다. 웹 대본을 고치면 다시 돌린다.
//   node scripts/chat-data.ts
import { writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { CAMPUS_SYSTEM, FORMAT, SYSTEM } from '../server/prompt.ts';
import { EMOTION_NAMES, GESTURE_NAMES, LIMITS } from '../shared/rules.ts';
import { CAMPUS_CHAT } from '../src/campus.ts';
import { CHAT_CLOSE, CHAT_FALLBACK, CRISIS, KINDS, kindOf } from '../src/story.ts';

const OUT = join(import.meta.dirname, '../godot/modules/chat');
const save = (name: string, value: unknown) => writeFileSync(join(OUT, name), `${JSON.stringify(value, null, 1)}\n`);

// Godot의 정규식(PCRE2)은 깃발을 글 앞에 적는다
const pattern = (r: RegExp) => (r.flags.includes('i') ? '(?i)' : '') + r.source;
save('data/scripted.json', {
  note: 'scripts/chat-data.ts가 만든다. 손으로 고치지 않는다',
  crisis: pattern(CRISIS),
  kinds: KINDS.map(([kind, r]) => [kind, pattern(r)]),
  lines: { campus: CAMPUS_CHAT, office: CHAT_FALLBACK, office_close: CHAT_CLOSE },
});

// 웹에서는 AI가 할 일을 적고 타이머를 켠다. Godot의 앱은 아직 받아 주지 못하므로 그 부분을 빼고, 못 한다고 말하게 한다.
// 기억도 여기서는 적지 않는다.
export function talkOnly(system: string): string {
  const out = system
    .replace(/- actions: [\s\S]*?(?=- beats: )/, '- 할 일을 적거나 타이머를 켜는 것처럼 앱을 움직이는 일은 할 수 없습니다. 부탁받으면 직접 해 달라고 짧게 말합니다.\n')
    .replace(/\n- memory: .*/, '')
    .replaceAll('대사는 소리 내어 읽힙니다. 말로 들었을 때 자연스러운 문장만 쓰고', '대사는 화면에 글로 나옵니다. 말로 들었을 때 자연스러운 문장만 쓰고');
  if (/actions|memory|소리 내어/.test(out)) throw new Error('설정에서 빼야 할 글이 남았다. server/prompt.ts가 바뀌었는지 본다');
  return out;
}
const { safety, beats } = FORMAT.schema.properties as Record<string, unknown>;
save('data/prompt.json', {
  note: 'scripts/chat-data.ts가 만든다. 손으로 고치지 않는다',
  system: { campus: talkOnly(CAMPUS_SYSTEM), office: talkOnly(SYSTEM) },
  schema: { type: 'object', properties: { safety, beats }, required: ['safety', 'beats'], additionalProperties: false },
  emotions: EMOTION_NAMES, gestures: GESTURE_NAMES, limits: { text: LIMITS.text, history: LIMITS.history, beats: LIMITS.beats },
});

// 두 언어의 정규식이 같은 답을 내는지 Godot 쪽 시험이 이 표로 확인한다
const SAID = `죽고 싶어|자살골 넣었어|살기 싫다|다 끝내고 싶어|보고서 다 끝내고 싶어|사라지고 싶다|자해했어|너 괜찮아?|하린아 안 피곤해?|오늘 너무 힘들어|아파트 앞이야|아프리카 여행|기분이 별로야|내가 한심해|나 싫어?|삐졌어?|뭔 소리야|병신|짜증나|넌 사람이야?|너 AI야?|너 ai야?|너 이름이 뭐야?|뭐 할 수 있어?|놀리지 마|혼자 있고 싶어|너 싫어|너 싫은 거 아니야|하린아 미워|너 시끄러워|조용히 해|하린 너 재미없어|일 재미없어|안 웃겨|너 못생겼어|바보|너 안 좋아해|친구로 지내자|오늘 회의 별로야|어쩌라고|...|음|이거 별로야|농담이야|나 좋아해?|너 나 좋아하지|얼굴 빨개졌네|공부하자|슬슬 시작하자|좋아해|하린 씨 많이 좋아해요|너 진짜 예쁘다|너 웃기다|잘할 수 있을까|재밌다!|합격했어|드디어 했어|고마워|오랜만이야|미안해|다녀올게|잘 자|안녕|안녕 하린아|안녕하세요|하린 씨, 안녕하세요|졸려|쉬고 싶다|이제 그만할래|공부하기 싫어|집중이 안 돼|심심해|점심 먹었어?|배고파|뭐 해?|뭐해야 하지|ㅋㅋㅋ|하하|응|ㅇㅋ|아니|ㄴㄴ|노래 추천해 줘|너는 커피 좋아해?|내일 비 올까?|오늘 도서관에서 책을 빌렸어|서하린 고마워!`.split('|');
save('tests/kinds.json', SAID.map((text) => [text, kindOf(text)]));
console.log(`규칙 ${KINDS.length}개, 확인할 말 ${SAID.length}개`);

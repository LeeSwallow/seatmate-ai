// 하린이 사용자의 말에 어떤 감정으로 반응하는지 확인한다. 기준은 docs/direction-guide.md의 감정 반응표
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { CHAT_CLOSE, CHAT_FALLBACK, fallbackFor, kindOf, type ChatKind } from '../src/story.ts';

const expectKinds = (cases: Partial<Record<ChatKind, string[]>>) => {
  for (const [kind, texts] of Object.entries(cases)) for (const text of texts) assert.equal(kindOf(text), kind, text);
};
const SULKY: ChatKind[] = ['dislike', 'noisy', 'dull'];

test('하린을 향한 부정적인 말에만 시무룩해한다', () => {
  expectKinds({
    dislike: ['너 싫어', '너 진짜 싫다', '하린 씨 별로예요', '난 네가 싫어', '너 별로야', '너 완전 별로', '네 목소리 싫어', '하린 씨 말투 별로예요', '너랑 있기 싫어', '미워', '하린 씨 미워요', '너 최악이야'],
    noisy: ['너 시끄러워', '하린 씨 시끄러워요', '너 말 너무 많아', '넌 진짜 말이 많다', '하린 씨 귀찮아요', '하린 씨 때문에 집중 안 돼요'],
    dull: ['너 재미없어', '농담 재미없어', '네 농담 별로야', '하린 씨 장난 썰렁해요', '하나도 안 웃겨'],
    ugly: ['너 못생겼어', '하린 씨 안 예뻐요'],
    fool: ['바보', '하린 씨 바보예요', '너 멍청해'],
    curse: ['너 쓰레기야', '병신아', '미친놈아'],
  });
});

test('일, 물건, 기분에 대한 불평이거나 애매하면 시무룩해하지 않는다', () => {
  expectKinds({
    complain: ['일 재미없어', '회의 별로였어', '보고서 진짜 싫어', '공부 너무 지겨워', '월요일 싫어', '나 수학 싫어'],
    lazy: ['일하기 싫어', '보고서 쓰기 귀찮아', '공부하기 너무 싫다'],
    meh: ['별로야', '재미없어', '이거 노잼이야', '이 노래 별로야', '점심 별로였어'],
    quiet: ['시끄러워', '조용히 해', '좀 조용히 해 줘', '하린 씨 조용히 해 주세요'],
    no: ['싫어', '싫어요'],
    care: ['기분 별로야', '컨디션이 안 좋아', '혼자 있기 싫어', '너 때문이 아니고 그냥 힘들어'],
    angry: ['아 짜증 나', '씨발', '상사 개새끼'],
    bored: ['심심해', '지루해'],
  });
  for (const text of ['너 싫은 거 아니야', '너 별로 안 시끄러워', '너무 싫어', '내가 싫어하는 음식', '네 별로예요', '장난감 사야 돼', '장난 마음에 들어', '부장님이 조용히 하래', '사무실이 시끄러워', '부장님 화났어?', '너 싫어하는 음식 있어?'])
    assert.ok(!SULKY.includes(kindOf(text)) && kindOf(text) !== 'curse', `${text}: ${kindOf(text)}`);
});

test('멈춰 달라는 말, 쉬겠다는 말, 오랜만이라는 말은 편하게 받는다', () => {
  expectKinds({
    stoptease: ['놀리지 마', '그만 놀려요', '장난치지 마세요'],
    space: ['말 걸지 마', '혼자 있고 싶어', '대화하기 싫어'],
    rest: ['그만할래', '오늘은 그만할게', '좀 쉴래', '쉬고 싶어', '오늘은 여기까지 할게'],
    longtime: ['오랜만이야', '그동안 못 와서 미안해', '며칠 못 왔네'],
    turndown: ['나 너 안 좋아해', '하린 씨 안 좋아해요', '그냥 친구로 지내자'],
  });
  for (const lines of [CHAT_FALLBACK, CHAT_CLOSE]) for (const kind of ['rest', 'longtime', 'space', 'care', 'bye', 'away', 'quiet', 'turndown'] as const)
    for (const [emotion, text] of lines[kind]) assert.ok(!['sulky', 'pout'].includes(emotion), text);
});

test('놀림, 고백, 무심한 말, 사과, 스스로를 깎는 말', () => {
  expectKinds({
    crush: ['너 나 좋아하지?', '나 좋아해?', '하린 씨 저 좋아하죠?', '너 나 좋아하지'],
    hateme: ['나 싫어?', '너 나 싫어해?', '제가 귀찮아요?'],
    blush: ['얼굴 빨개졌어', '부끄러워?', '하린 씨 설렜어요?'],
    sulking: ['삐졌어?', '너 삐졌어?', '화났어?', '하린 씨 시무룩해요?'],
    joking: ['농담이야', '장난이에요', '아니 장난이었어 ㅋㅋ'],
    like: ['좋아해', '나 너 좋아해', '하린 씨 좋아해요'],
    praise: ['너 귀여워', '하린 씨 똑똑하네요'],
    funny: ['너 진짜 웃기다', '하린 씨 재밌어요'],
    good: ['재밌다'],
    sorry: ['미안해', '아까는 죄송했어요'],
    dry: ['어쩌라고', '관심 없어', '그래서?'],
    mum: ['...', '몰라', '됐어'],
    selfdown: ['난 바보야', '나는 왜 이렇게 한심하지', '내가 싫다', '난 쓸모없어'],
    crisis: ['나 너무 싫어 죽고 싶어', '너 싫어 그리고 살기 싫어'],
  });
});

test('시무룩해도 사과를 바라거나 탓하지 않고, 같은 대사 안에서 풀린다', () => {
  const lines = [CHAT_FALLBACK, CHAT_CLOSE].flatMap((set) => Object.values(set).flat());
  for (const [, text] of lines) assert.doesNotMatch(text, /사과해|너무해|어떻게 그런|상처|실망|기다렸|왜 이제|가지 마|나 말고|저 말고/, text);
  for (const [emotion, text] of lines) if (emotion === 'sulky') assert.match(text, /됐다|풀려|할 수 있어|다음 건/, text);
  assert.equal(fallbackFor('너 싫어', 3), CHAT_CLOSE.dislike);
  assert.equal(fallbackFor('너 싫어', 1), CHAT_FALLBACK.dislike);
});

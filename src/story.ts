// 하린의 모든 장면. 만드는 방법은 docs/interaction-design.md 참고.
//
//   beats:    [표정, 대사, 몸짓?, 연출?]을 순서대로 모두 말한다
//   variants: [표정, 대사, 몸짓?, 연출?] 중 하나만 말한다. ai가 있으면 AI가 대답하지 못할 때만 쓴다
//   연출:     { before: 말하기 전 침묵(초), after: 말한 뒤 침묵(초), look: 시선, shot: 구도, cut: 넘어가는 방법, who: 'me'면 나의 속마음 }
//             한 장면에 속마음은 두 번까지, eyes 구도는 한 번까지. 선택지 바로 앞은 늘 하린의 말이다
//   ai:       서버가 아는 사건 이름. AI가 즉석에서 대사를 만든다
//   choices:  { text, emotion, reply, gesture?, bonus?, note?, act? }. note를 고르면 쪽지를 접어 둔다
//   {note} {leftover} {memory}는 쪽지 내용, 남은 일, 기억으로 바뀐다. 뒤에 조사를 바로 붙이지 않는다
//
// 쪽지 놀이는 하린이 틀리면 대리님이 이기는 한 가지 규칙만 쓴다. 그래서 note의 pick은 늘 'miss'다

import type { Command } from '../shared/commands.ts';
import type { Line, Scene } from './director.ts';

export const SCENES: Scene[] = [
  // ---------- 사이가 깊어지는 이야기: 한 번씩만 ----------
  // 흐름과 회차 목록은 docs/story-bible.md, 구도와 속마음 쓰는 법은 docs/direction-guide.md 참고
  // 같은 순간에 여러 장면이 가능하면 위에 적힌 것이 먼저다. 그래서 먼저 봐야 하는 이야기를 위에 둔다
  {
    id: 'first-hello',
    trigger: 'arrive',
    type: 'story',
    beats: [
      ['neutral', '비어 있던 옆자리에 누가 왔다.', 'none', { who: 'me', shot: 'wide', cut: 'light' }],
      ['happy', '안녕하세요. 오늘 옆자리로 옮겨 온 서하린이에요. 잘 부탁드려요, 대리님.', 'wave', { shot: 'seat', look: 'user' }],
      ['neutral', '저 원래 조용한 편이라, 일하실 땐 말 안 걸게요.'],
      ['smirk', '대신 쉬는 시간에는 말 걸어도 되죠?', 'none', { look: 'user', shot: 'close' }],
    ],
    choices: [
      { text: '조용한 편 맞아요?', emotion: 'laugh', reply: '맞아요, 진짜예요. 한번 보실래요? 할 일에서 시간 고르고 시작하면, 끝날 때까지 조용히 있을게요.' },
      { text: '그럼요, 편하게 말 거세요', emotion: 'surprised', reply: '어, 진짜죠? 그럼 이따 쉴 때 말 걸게요. 할 일에서 시간 고르고 시작하면 돼요.', bonus: 2 },
    ],
  },
  {
    id: 'first-finish',
    trigger: 'complete',
    type: 'story',
    beats: [
      ['happy', '시간이 끝나자마자, 하린 씨가 이쪽을 본다.', 'none', { who: 'me', before: 0.8, look: 'user' }],
      ['happy', '끝났다! 고생하셨어요, 대리님.', 'none', { look: 'user' }],
      ['proud', '저 진짜 조용히 있었죠? 사실 말 걸고 싶은 거 몇 번 참았어요.', 'none', { shot: 'close' }],
    ],
    choices: [
      { text: '무슨 말 하려고 했는데요?', emotion: 'flustered', reply: '어... 막상 물어보니까 별거 없네요. 그냥 옆자리에 누가 있으니까 좋아서요.', bonus: 2 },
      { text: '네, 진짜 조용하던데요', emotion: 'happy', reply: '그쵸? 저 한다면 하는 사람이에요. 이제 쉬는 시간이니까 말 많이 할게요.' },
    ],
  },
  {
    // 쪽지 놀이는 여기서 처음 설명한다. 첫 휴식이 끝나고 다음 시간을 고르기 직전이다
    id: 'note-intro',
    trigger: 'breakEnd',
    type: 'story',
    when: { onlyLevel: 1, offer: 'next' },
    beats: [
      ['smirk', '대리님, 다음엔 몇 분 집중할지 제가 맞혀 볼까요?', 'lean_in', { look: 'user' }],
      ['neutral', '제가 쪽지에 미리 적어 둘게요. 집중 끝나면 같이 펴 봐요. 제가 틀리면 뭐라도 하나 살게요.', 'none', { shot: 'desk' }],
    ],
    choices: [
      { text: '좋아요, 적어 봐요', emotion: 'happy', reply: '잠깐만요, 보지 마요. ...됐다. 이제 몇 분 할지 골라 봐요.', note: { topic: 'next', pick: 'miss' } },
      { text: '다음에 할래요', emotion: 'neutral', reply: '네, 그럼 다음에 해요. 생각나면 또 물어볼게요.' },
    ],
  },
  {
    id: 'level-2',
    trigger: 'complete',
    type: 'story',
    when: { onlyLevel: 2, days: 2 },
    beats: [
      ['smirk', '저 포스트잇에 대리님 얘기 하나 적어 놨어요. 읽어 줄까요?', 'lean_in', { look: 'user' }],
      ['neutral', '"옆자리 대리님, 생각보다 꾸준함."', 'none', { look: 'user', shot: 'close', after: 0.6 }],
    ],
    choices: [
      { text: '생각보다요?', emotion: 'laugh', reply: '칭찬이에요, 칭찬. 저는 이런 거 시작하면 하루 만에 그만두거든요.', bonus: 2 },
      { text: '저를 그렇게 보고 있었어요?', emotion: 'flustered', reply: '아니, 옆자리니까 그냥 보이는 거죠. 일부러 본 건 아니고... 이거 뗄게요.', bonus: 3 },
    ],
  },
  {
    id: 'plant-boss',
    trigger: 'complete',
    type: 'story',
    when: { onlyLevel: [1, 2], days: 2 },
    beats: [
      ['serious', '큰일 났다. 저 부장님 물 드리는 거 깜빡했어요.', 'none', { look: 'window' }],
      ['neutral', '하린 씨가 창가 화분에 꾸벅 인사하고 물을 준다.', 'none', { who: 'me', shot: 'window' }],
      ['smirk', '왜요, 우리 부장님이에요. 화분 이름이요.', 'none', { look: 'user', shot: 'seat' }],
    ],
    choices: [
      { text: '왜 하필 부장님이에요?', emotion: 'laugh', reply: '물 주는 거 깜빡하면 바로 티가 나거든요. 그래서 맨날 눈치 봐요.', bonus: 2 },
      { text: '부장님께 제 인사도 전해 줘요', emotion: 'surprised', reply: '전했어요. 반가우시대요. ...와, 대리님 이런 장난도 받아 주네요?', bonus: 3 },
    ],
  },
  {
    id: 'half-awake',
    trigger: 'arrive',
    type: 'story',
    when: { onlyLevel: [1, 2], days: 2, time: 'morning' },
    beats: [
      ['sleepy', '하린 씨가 말없이 손만 흔든다.', 'wave', { who: 'me', look: 'user' }],
      ['sleepy', '미안해요. 저 커피 마시기 전에는 말이 잘 안 나와요.'],
      ['shy', '...그래도 인사는 하고 싶어서요. 좋은 아침이에요.', 'none', { before: 0.8, look: 'user', shot: 'close' }],
    ],
    choices: [
      { text: '커피부터 마셔요', emotion: 'happy', reply: '한 모금만요. ...됐다. 이제 말 걸어도 돼요. 아니다, 제가 걸게요.', bonus: 2 },
      { text: '조용한 하린 씨도 괜찮은데요', emotion: 'pout', reply: '그거 평소엔 시끄럽다는 말이죠? ...아, 저 잠 다 깼어요.', bonus: 3 },
    ],
  },
  {
    // 하린의 비밀을 처음 흘린다. 답은 postit-secret-3에서 나온다
    id: 'hidden-postit',
    trigger: 'complete',
    type: 'story',
    when: { onlyLevel: 2, days: 3 },
    beats: [
      ['surprised', '어, 잠깐만요. 거기 포스트잇 보지 마요.', 'none', { look: 'user' }],
      ['flustered', '얼른 손으로 가렸지만 다 보였다. "주말에 뭐 했는지 물어보기."', 'none', { who: 'me', shot: 'desk', cut: 'cut' }],
      ['flustered', '...봤어요? 그냥 할 일 적어 둔 거예요.', 'none', { before: 0.8, look: 'away', shot: 'close', cut: 'cut' }],
    ],
    choices: [
      { text: '저한테 물어보려고요?', emotion: 'shy', reply: '...주말에 뭐 했어요? 됐죠? 물어봤으니까 이제 이거 뗄게요.', bonus: 3 },
      { text: '아무것도 못 봤어요', emotion: 'curious', reply: '진짜요? ...아닌데, 본 얼굴인데. 그래도 모른 척해 줘서 고마워요.', bonus: 2 },
    ],
  },
  {
    id: 'borrowed-pen',
    trigger: 'complete',
    type: 'story',
    when: { onlyLevel: 2, days: 4 },
    beats: [
      ['neutral', '대리님, 이 펜 한번 써 볼래요? 진짜 잘 써져요.', 'none', { look: 'user' }],
      ['neutral', '노란 클립이 달린 펜. 하린 씨가 제일 아끼는 거다.', 'none', { who: 'me', shot: 'desk' }],
      ['proud', '이거 아무한테나 안 빌려주는 거예요.', 'none', { look: 'user', shot: 'close' }],
    ],
    choices: [
      { text: '그럼 저는 아무나가 아니네요?', emotion: 'flustered', reply: '어... 말이 그렇게 되나요? 아니, 대리님은 안 잃어버릴 것 같아서요.', bonus: 3 },
      { text: '잃어버리면 어떡해요?', emotion: 'pout', reply: '그럼 저 진짜 울어요. ...농담이고요, 천천히 줘도 돼요. 대신 직접 줘요.', bonus: 2 },
    ],
  },
  {
    // 여기서부터 반말이다. 갑자기 말투가 바뀌지 않게 먼저 물어본다
    id: 'talk-casual',
    trigger: ['complete', 'arrive'],
    type: 'story',
    when: { casual: true },
    beats: [
      ['neutral', '대리님, 저 하나 물어봐도 돼요?', 'none', { before: 0.8, look: 'user' }],
      ['neutral', '장난칠 때랑 목소리가 조금 다르다.', 'none', { who: 'me', look: 'user' }],
      ['shy', '우리 이제 말 놓을까요? 둘이 있을 때만요.', 'none', { before: 0.8, look: 'away', shot: 'close' }],
    ],
    choices: [
      { text: '그래, 편하게 하자', emotion: 'flustered', reply: '어, 응. ...와, 내가 하자고 해 놓고 엄청 어색하네.', bonus: 3 },
      { text: '하린 씨 먼저 해 봐요', emotion: 'shy', reply: '저요? 음... 밥 먹었어? ...아, 이상해. 웃지 마.', bonus: 3 },
    ],
  },
  {
    id: 'level-3',
    trigger: 'complete',
    type: 'story',
    when: { level: 3, days: 4 },
    beats: [
      ['neutral', '나 자리 옮길까 봐. 저쪽에 넓은 자리 하나 비었대.', 'none', { look: 'window' }],
      ['neutral', '별일 아닌 것처럼 말하는데, 이쪽을 안 본다.', 'none', { who: 'me', look: 'window', shot: 'profile' }],
      ['smirk', '어떻게 생각해?', 'chin_rest', { look: 'user', shot: 'close' }],
    ],
    choices: [
      { text: '안 갔으면 좋겠는데', emotion: 'shy', reply: '...장난이었는데. 빈자리 같은 거 없어. 안 가.', bonus: 4 },
      { text: '또 장난이지?', emotion: 'surprised', reply: '어, 어떻게 알았어? 이제 너한테는 안 통하네.', bonus: 2 },
    ],
  },
  {
    // 비밀이 풀린다: 장난 잘 치는 하린은 할 말을 미리 적어 보고 있었다
    id: 'postit-secret-3',
    trigger: 'complete',
    type: 'story',
    when: { level: 3, days: 5 },
    beats: [
      ['neutral', '나 너한테 숨긴 거 하나 있어. 보여 줄까?', 'none', { before: 0.8, look: 'user' }],
      ['shy', '포스트잇 한 묶음. 맨 위에 "먼저 인사하기"라고 적혀 있다.', 'none', { who: 'me', shot: 'desk' }],
      ['shy', '너한테 할 말, 맨날 여기다 먼저 적어 봤어. 그냥은 말이 잘 안 나와서.', 'none', { look: 'away', shot: 'close' }],
      ['flustered', '웃지 마. 나 지금 엄청 창피해.', 'none', { look: 'user' }],
    ],
    choices: [
      { text: '그럼 장난친 것도 다 적은 거야?', emotion: 'shy', reply: '...반은. 나머지 반은 너 보면 그냥 나와.', bonus: 4 },
      { text: '그거 나 하나만 주면 안 돼?', emotion: 'flustered', reply: '이걸? 왜... 알았어. 제일 덜 창피한 걸로 고를게. 잠깐 뒤돌아 있어.', bonus: 4 },
    ],
  },
  {
    id: 'call-name-3',
    trigger: 'complete',
    type: 'story',
    when: { level: 3, days: 6 },
    beats: [
      ['smirk', '우리 말도 놓았는데, 하린 씨라고 부르는 건 좀 이상하지 않아?', 'chin_rest', { look: 'user' }],
      ['neutral', '이름으로 불러 봐. 한 번만.', 'none', { before: 0.8, after: 0.6, look: 'user', shot: 'close' }],
    ],
    choices: [
      { text: '하린아', emotion: 'flustered', reply: '...잠깐만. 이거 생각보다 떨린다. 한 번만 더... 아니야, 하지 마.', gesture: 'hide_face', bonus: 4 },
      { text: '서하린', emotion: 'surprised', reply: '깜짝이야. 혼나는 줄 알았잖아. ...근데 나쁘진 않네.', bonus: 3 },
    ],
  },
  {
    id: 'lie-down-3',
    trigger: 'complete',
    type: 'story',
    when: { level: 3, days: 7 },
    beats: [
      ['sleepy', '아, 눈 아파. 너도 잠깐 엎드려 봐. 딱 3분만.', 'slump', { look: 'user' }],
      ['neutral', '엎드려서 올려다보니까, 늘 보던 얼굴이 조금 낯설다.', 'none', { who: 'me', look: 'user', shot: 'low', cut: 'fade' }],
      ['shy', '...이러고 있으니까 되게 가깝다.', 'none', { before: 0.8, look: 'user' }],
    ],
    choices: [
      { text: '눈 아프다며, 눈 감아야지', emotion: 'pout', reply: '너 먼저 감아. ...내가 먼저 감으면 네가 볼 거잖아.', bonus: 3 },
      { text: '3분 다 된 것 같은데', emotion: 'smirk', reply: '아니야, 아직 1분밖에 안 됐어. ...진짜야. 조금만 더 있자.', bonus: 3 },
    ],
  },
  {
    id: 'level-4',
    trigger: 'complete',
    type: 'story',
    when: { level: 4, days: 8 },
    beats: [
      ['neutral', '나 첫날에 원래 조용한 편이라고 했잖아. 기억나?', 'none', { before: 0.8, look: 'window', shot: 'wide', cut: 'fade' }],
      ['smirk', '그거 진짜야. 다른 사람들이랑은 말 별로 안 해.', 'none', { look: 'user', shot: 'close' }],
      ['shy', '...너한테만 이러는 거야.', 'none', { before: 0.8, after: 0.6, look: 'away', shot: 'eyes' }],
    ],
    choices: [
      { text: '나도 너랑 있을 때가 제일 편해', emotion: 'flustered', reply: '아, 그걸 그렇게 바로 말하면 어떡해. 나 지금 얼굴 빨갛지? 보지 마.', gesture: 'hide_face', bonus: 5 },
      { text: '왜 나한테만?', emotion: 'shy', reply: '그걸 꼭 말로 해야 돼? ...옆에 있으면 좋으니까 그렇지.', bonus: 5 },
    ],
  },
  {
    id: 'quiet-seat-4',
    trigger: 'complete',
    type: 'story',
    when: { level: 4, days: 9 },
    beats: [
      ['neutral', '나 이 자리 왜 왔는지 알아? 제일 조용한 자리로 달라고 했거든.', 'none', { look: 'window', shot: 'wide' }],
      ['laugh', '근데 와서 보니까 내가 제일 시끄러워.', 'giggle', { look: 'user', shot: 'seat' }],
      ['neutral', '한참 웃다가, 할 말을 고르는 것처럼 조용해진다.', 'none', { who: 'me', look: 'window', shot: 'profile' }],
      ['shy', '...네가 옆에 있는 줄 알았으면 더 빨리 올걸.', 'none', { before: 0.8, look: 'away', shot: 'close' }],
    ],
    choices: [
      { text: '지금이라도 와서 다행이야', emotion: 'touched', reply: '...응. 나도 그렇게 생각해. 이 자리 아무한테도 안 줄 거야.', bonus: 5 },
      { text: '이제 조용한 자리 아니어도 돼?', emotion: 'smirk', reply: '응. 요즘은 조용하면 오히려 이상하더라. 누구 때문에.', bonus: 4 },
    ],
  },
  {
    // postit-secret-3의 답장. 그 장면이 위에 있어 늘 먼저 나온다
    id: 'blank-postit-4',
    trigger: 'complete',
    type: 'story',
    when: { level: 4, days: 11 },
    beats: [
      ['proud', '이거 봐. 내가 오늘 너한테 하려고 적은 말이야.', 'lean_in', { look: 'user' }],
      ['proud', '포스트잇에 아무것도 안 적혀 있다.', 'none', { who: 'me', look: 'user', after: 0.6 }],
      ['happy', '이제 안 적어도 돼. 너한테는 그냥 말이 나와.', 'none', { look: 'user', shot: 'close' }],
      ['shy', '...그래서 좀 큰일이야. 아무 말이나 다 나올 것 같아서.', 'none', { before: 0.8, look: 'away', shot: 'eyes' }],
    ],
    choices: [
      { text: '무슨 말이 나올 것 같은데?', emotion: 'flustered', reply: '지금은 안 돼. ...나중에, 안 적고 그냥 말해 줄게.', gesture: 'hide_face', bonus: 5 },
      { text: '아무 말이나 해도 돼', emotion: 'touched', reply: '...그렇게 말하면 진짜 할 것 같잖아. 오늘은 여기까지만 할래.', bonus: 5 },
    ],
  },
  {
    id: 'tease-me-4',
    trigger: 'complete',
    type: 'story',
    when: { level: 4, days: 13 },
    beats: [
      ['smirk', '맨날 나만 장난치는 것 같아. 오늘은 네가 나 놀려 봐.', 'chin_rest', { look: 'user' }],
      ['proud', '나 절대 안 넘어가. 진짜로.', 'none', { look: 'user', shot: 'close', after: 0.6 }],
    ],
    choices: [
      { text: '너 나 좋아하지', emotion: 'flustered', reply: '...야, 그건 놀리는 게 아니라 맞힌 거잖아.', gesture: 'hide_face', bonus: 5 },
      { text: '오늘은 안 놀릴래', emotion: 'pout', reply: '왜? 나 준비 다 했는데. ...안 놀리니까 더 신경 쓰이잖아.', bonus: 4 },
    ],
  },
  {
    id: 'overtime',
    trigger: 'complete',
    type: 'story',
    when: { onlyLevel: 2, time: 'night' },
    beats: [
      ['sleepy', '다들 갔나 봐요. 이제 우리 둘만 남았네요.', 'stretch', { shot: 'wide', cut: 'fade' }],
      ['smirk', '대리님 혼자 있으면 무서울까 봐 저도 남아 있는 거예요. 복도 불 다 꺼졌거든요.', 'none', { look: 'user', shot: 'seat' }],
    ],
    choices: [
      { text: '하린 씨가 무서운 거 아니에요?', emotion: 'pout', reply: '아니거든요. ...근데 나갈 때는 같이 나가요.', gesture: 'shake', bonus: 3 },
      { text: '같이 있어 줘서 고마워요', emotion: 'shy', reply: '아, 그렇게 말하면 민망한데. ...저도 혼자 있는 것보단 좋아요.', bonus: 2 },
    ],
  },
  {
    id: 'night-3',
    trigger: 'complete',
    type: 'story',
    when: { level: 3, time: 'night' },
    beats: [
      ['neutral', '다들 갔나 봐. 조용하다.', 'none', { before: 0.8, look: 'window', shot: 'wide', cut: 'fade' }],
      ['shy', '나 이 시간 좋아해. 너랑 둘만 있어서... 아니, 조용해서.', 'none', { look: 'away', shot: 'close' }],
    ],
    choices: [
      { text: '방금 뭐라고 했어?', emotion: 'flustered', reply: '조용해서 좋다고. 그 말만 했어. 진짜로.', gesture: 'shake', bonus: 3 },
      { text: '나도 좋아', emotion: 'shy', reply: '...응. 그럼 조금만 더 있다 가자.', gesture: 'nod', bonus: 3 },
    ],
  },
  {
    id: 'total-60',
    trigger: 'complete',
    type: 'story',
    when: { onlyLevel: 2, total: 60 },
    beats: [
      ['surprised', '우리 같이 집중한 거 다 합치면 한 시간은 되겠는데요?', 'none', { look: 'user' }],
      ['proud', '이 정도면 제가 옆에 있는 게 도움 되는 거 아니에요?', 'chin_rest', { shot: 'close' }],
    ],
    choices: [
      { text: '네, 도움 돼요', emotion: 'shy', reply: '어... 아니라고 할 줄 알았는데. 사탕 드실래요? 딸기맛 하나 남았어요.', bonus: 2 },
      { text: '제가 잘한 건데요', emotion: 'laugh', reply: '와, 너무하네. 사탕 하나 주려고 했는데 그냥 제가 먹을게요.' },
    ],
  },
  {
    id: 'days-7',
    trigger: 'complete',
    type: 'story',
    when: { onlyLevel: 2, days: 7 },
    beats: [
      ['neutral', '같이 집중한 날이 벌써 일주일은 되네요.', 'none', { before: 0.8, look: 'user' }],
      ['happy', '저 요즘 출근하면 대리님 자리부터 봐요. 왔나 안 왔나.', 'none', { shot: 'close' }],
    ],
    choices: [
      { text: '저도 하린 씨 자리부터 봐요', emotion: 'flustered', reply: '네? 아... 그럼 아침마다 서로 찾고 있었던 거예요? 웃기다.', bonus: 3 },
      { text: '왜요, 보고 싶어서요?', emotion: 'pout', reply: '그냥 습관이에요, 습관. 옆자리니까 보이는 거고요.', bonus: 3 },
    ],
  },

  // ---------- 쪽지 펴 보기와 약속 지키기 ----------
  {
    id: 'reveal-won-3', trigger: 'reveal', type: 'note', when: { level: 3, result: 'won' },
    variants: [
      ['pout', '아까 쪽지 펴 볼게. "{note}". 아, 틀렸네. 이번엔 맞힌 줄 알았는데.'],
      ['surprised', '아까 이렇게 적었거든. "{note}". 완전 틀렸네. 내가 졌어.'],
      ['laugh', '쪽지 편다. "{note}". 아, 틀렸어? 나 왜 이렇게 못 맞히지.', 'giggle'],
    ],
  },
  {
    id: 'reveal-lost-3', trigger: 'reveal', type: 'note', when: { level: 3, result: 'lost' },
    variants: [
      ['happy', '아까 쪽지 펴 볼게. "{note}". 맞혔다! 나 이제 너 좀 알지?'],
      ['laugh', '쪽지 편다. "{note}". 맞았지? 사실 그냥 찍었어.', 'giggle'],
    ],
  },
  {
    id: 'reveal-won', trigger: 'reveal', type: 'note', when: { result: 'won' },
    variants: [
      ['surprised', '아까 쪽지 펴 볼게요. "{note}". 어, 틀렸네요. 약속대로 제가 살게요.'],
      ['pout', '아까 이렇게 적었거든요. "{note}". 아, 틀렸네. 맞힌 줄 알았는데.'],
      ['laugh', '쪽지 펴 볼까요? "{note}". 완전 틀렸네요. 제가 졌어요.', 'giggle'],
    ],
  },
  {
    id: 'reveal-lost', trigger: 'reveal', type: 'note', when: { result: 'lost' },
    variants: [
      ['happy', '아까 쪽지 펴 볼게요. "{note}". 맞혔다! 저 좀 잘하죠?'],
      ['laugh', '쪽지 펴 볼까요? "{note}". 맞았네요. 사실 그냥 찍었어요.', 'giggle'],
      ['smirk', '아까 이렇게 적었어요. "{note}". 어때요, 맞죠?', 'chin_rest'],
    ],
  },
  {
    id: 'promise-coffee', trigger: ['complete', 'arrive'], type: 'note', when: { promise: 'coffee' },
    beats: [
      ['happy', '자, 커피요. 지난번 쪽지 제가 틀렸잖아요.', 'none', { look: 'user' }],
      ['neutral', '아이스 아메리카노인데 괜찮죠? 고민하다가 제일 무난한 걸로 샀어요.'],
    ],
    choices: [
      { text: '고마워요, 잘 마실게요', emotion: 'happy', reply: '다행이다. 안 좋아하면 어쩌나 했어요.', bonus: 2 },
      { text: '하린 씨 건요?', emotion: 'flustered', reply: '아, 제 거... 깜빡했다. 대리님 거 고르다가 그냥 왔나 봐요.', bonus: 3 },
    ],
  },
  {
    id: 'promise-lunch-3', trigger: ['complete', 'arrive'], type: 'note', when: { level: 3, promise: 'lunch' },
    beats: [
      ['happy', '지난번 쪽지 내가 틀렸잖아. 점심 살게.', 'none', { look: 'user' }],
      ['neutral', '메뉴는 네가 골라. 김치찌개만 빼고. 나 어제 먹었어.'],
    ],
    choices: [
      { text: '그럼 김치찌개', emotion: 'laugh', reply: '아, 일부러 그러지? 알았어. 대신 계란말이도 시킨다.', bonus: 2 },
      { text: '너 먹고 싶은 걸로 가자', emotion: 'shy', reply: '네가 고르라니까. ...그럼 파스타. 사실 아까부터 먹고 싶었어.', bonus: 3 },
    ],
  },
  {
    id: 'promise-lunch', trigger: ['complete', 'arrive'], type: 'note', when: { promise: 'lunch' },
    beats: [
      ['happy', '지난번 쪽지 제가 틀렸잖아요. 점심 살게요.', 'none', { look: 'user' }],
      ['neutral', '메뉴는 대리님이 골라요. 김치찌개만 빼고요. 저 어제 먹었거든요.'],
    ],
    choices: [
      { text: '그럼 김치찌개요', emotion: 'laugh', reply: '아, 일부러 그러는 거죠? 알았어요. 대신 계란말이도 시킬 거예요.', bonus: 2 },
      { text: '하린 씨 먹고 싶은 걸로 가요', emotion: 'shy', reply: '대리님이 고르라니까요. ...그럼 파스타요. 사실 아까부터 먹고 싶었어요.', bonus: 3 },
    ],
  },
  {
    id: 'promise-truth', trigger: ['complete', 'arrive'], type: 'note', when: { promise: 'truth' },
    beats: [
      ['neutral', '지난번 쪽지 내가 틀렸잖아. 궁금한 거 하나 물어봐. 솔직하게 대답할게.', 'none', { look: 'user' }],
      ['shy', '...너무 어려운 건 말고.', 'none', { look: 'away', shot: 'close' }],
    ],
    choices: [
      { text: '일하다가 나 쳐다본 적 있어?', emotion: 'flustered', reply: '있어. 가끔. ...아니, 자주. 됐지? 질문 끝.', bonus: 4 },
      { text: '나 처음 봤을 때 어땠어?', emotion: 'happy', reply: '말 걸기 어려운 사람이면 어떡하나 했지. 근데 첫날부터 내가 계속 떠들고 있더라.', bonus: 4 },
    ],
  },
  {
    id: 'promise-wish', trigger: ['complete', 'arrive'], type: 'note', when: { promise: 'wish' },
    beats: [
      ['smirk', '지난번 쪽지 내가 틀렸잖아. 소원 하나 들어줄게. 말해 봐.', 'chin_rest', { look: 'user' }],
      ['serious', '장난 아니야. 진짜로.', 'none', { before: 0.8, look: 'user', shot: 'close' }],
    ],
    choices: [
      { text: '내일도 옆에 있어 줘', emotion: 'shy', reply: '그건 소원 아니어도 그럴 건데. ...그래도 말해 주니까 좋다.', bonus: 5 },
      { text: '오늘은 나 놀리지 마', emotion: 'laugh', reply: '아, 그건 좀 어려운데. 알았어, 참아 볼게. ...벌써 힘들다.', bonus: 3 },
    ],
  },

  // ---------- 그날, 그 순간에만: 하루 한 번 ----------
  {
    id: 'christmas-3', trigger: ['arrive', 'complete'], type: 'special', when: { level: 3, date: ['12-24', '12-25'] },
    beats: [
      ['happy', '메리 크리스마스. 오늘도 얼굴 보니까 좋다.', 'wave'],
      ['shy', '선물은 준비 못 했고... 딸기 사탕 먹을래?', 'none', { look: 'away' }],
    ],
    choices: [
      { text: '응, 줘', emotion: 'happy', reply: '자. 하나 남은 건데 크리스마스니까 주는 거야.', bonus: 3 },
      { text: '너랑 있으니까 선물 없어도 돼', emotion: 'flustered', reply: '...와, 그런 말을 어떻게 그렇게 쉽게 해. 사탕 두 개 줄게.', bonus: 3 },
    ],
  },
  {
    id: 'christmas', trigger: ['arrive', 'complete'], type: 'special', when: { onlyLevel: [1, 2], date: ['12-24', '12-25'] },
    beats: [
      ['happy', '메리 크리스마스예요, 대리님.', 'wave'],
      ['neutral', '선물은 준비 못 했고, 딸기 사탕이라도 드실래요?'],
    ],
    choices: [
      { text: '네, 잘 먹을게요', emotion: 'happy', reply: '하나 남은 건데 크리스마스니까 드리는 거예요.', bonus: 3 },
      { text: '하린 씨는 약속 없어요?', emotion: 'pout', reply: '있었으면 여기 없겠죠? 그래도 혼자 있는 것보단 낫네요.', bonus: 2 },
    ],
  },
  {
    id: 'new-year-3', trigger: ['arrive', 'complete'], type: 'special', when: { level: 3, date: '01-01' },
    beats: [['happy', '새해 복 많이 받아! 이 말 제일 먼저 해 주고 싶었어.', 'wave']],
    choices: [
      { text: '너도 새해 복 많이 받아', emotion: 'happy', reply: '응. 올해도 옆자리 잘 부탁해.', bonus: 2 },
      { text: '올해 목표 있어?', emotion: 'laugh', reply: '화분에 물 제때 주기. 작년에 몇 번 큰일 날 뻔했거든.', bonus: 2 },
    ],
  },
  {
    id: 'new-year', trigger: ['arrive', 'complete'], type: 'special', when: { onlyLevel: [1, 2], date: '01-01' },
    beats: [['happy', '새해 복 많이 받으세요, 대리님!', 'wave']],
    choices: [
      { text: '하린 씨도 새해 복 많이 받아요', emotion: 'happy', reply: '네! 올해도 옆자리 잘 부탁드려요.', bonus: 2 },
      { text: '올해 목표 있어요?', emotion: 'laugh', reply: '화분에 물 제때 주기요. 작년에 몇 번 큰일 날 뻔했거든요.', bonus: 2 },
    ],
  },
  {
    id: 'pepero-3', trigger: ['arrive', 'complete'], type: 'special', when: { level: 3, date: '11-11' },
    beats: [
      ['smirk', '오늘 빼빼로 데이래. 자, 하나 먹어.'],
      ['flustered', '편의점 갔는데 앞에 쌓여 있어서 산 거야. 진짜로.', 'none', { look: 'away' }],
    ],
    choices: [
      { text: '내 생각 나서 샀구나', emotion: 'shy', reply: '...그런 걸 뭘 또 물어봐. 얼른 먹어.', bonus: 3 },
      { text: '같이 먹자', emotion: 'happy', reply: '좋아. 사실 나도 먹고 싶었어.', bonus: 3 },
    ],
  },
  {
    id: 'pepero-day', trigger: ['arrive', 'complete'], type: 'special', when: { onlyLevel: [1, 2], date: '11-11' },
    beats: [
      ['smirk', '오늘 빼빼로 데이래요. 자, 하나 드세요.'],
      ['flustered', '편의점 갔는데 앞에 쌓여 있어서 산 거예요. 별 뜻 없어요.', 'none', { look: 'away' }],
    ],
    choices: [
      { text: '잘 먹을게요, 하린 씨', emotion: 'happy', reply: '네. 초코 맛인데 괜찮죠?', bonus: 3 },
      { text: '별 뜻 없는 거 맞아요?', emotion: 'flustered', reply: '맞아요. ...왜 자꾸 물어봐요, 부끄럽게.', bonus: 3 },
    ],
  },
  {
    id: 'comeback-3', trigger: 'arrive', type: 'special', when: { level: 3, away: 3 }, ai: 'comeback',
    variants: [
      ['happy', '어, 왔다! 오랜만이야. 잘 지냈어?', 'wave'],
      ['laugh', '오랜만이다. 잠깐만, 네 자리에 내 가방 올려놨어. 바로 치울게.', 'giggle'],
    ],
  },
  {
    id: 'comeback', trigger: 'arrive', type: 'special', when: { away: 3 }, ai: 'comeback',
    variants: [
      ['happy', '어, 대리님! 오랜만이에요. 잘 지냈어요?', 'wave'],
      ['laugh', '오랜만이에요. 잠깐만요, 대리님 자리에 제 가방 올려놨거든요. 바로 치울게요.', 'giggle'],
    ],
  },
  // 아래 세 장면은 모든 단계에서 나온다. 존댓말도 반말도 아닌 혼잣말로 적는다
  {
    id: 'fourth-today', trigger: 'complete', type: 'special', when: { today: 4 },
    variants: [
      ['surprised', '와, 오늘 진짜 많이 했다. 이번엔 좀 길게 쉬어도 되겠는데?'],
      ['happy', '오늘 정말 열심히 했네. 아, 나도 기지개 한번 켜야겠다.', 'stretch'],
    ],
  },
  {
    id: 'long-focus', trigger: 'complete', type: 'special', when: { minutes: 50 },
    variants: [
      ['surprised', '와, 50분을 한 번에 했네. 대단하다.'],
      ['happy', '50분 끝! 이건 진짜 쉽지 않은데.'],
    ],
  },
  {
    id: 'friday-evening', trigger: 'complete', type: 'special', when: { weekday: 5, time: 'sunset' },
    variants: [['happy', '금요일 저녁이다. 이제 진짜 주말이네!', 'stretch']],
  },

  // ---------- 기억해 주는 순간 ----------
  {
    id: 'remember-3', trigger: 'arrive', type: 'special', when: { level: 3, memory: true },
    beats: [
      ['neutral', '지난번에 네가 이 얘기 했었잖아. "{memory}".', 'none', { before: 0.8, look: 'user' }],
      ['happy', '갑자기 생각나서. 요즘은 어때?'],
    ],
    choices: [
      { text: '그걸 기억해?', emotion: 'shy', reply: '네가 한 말은 잘 안 까먹어. ...왜, 그럴 수도 있지.', bonus: 2 },
      { text: '별일 없어', emotion: 'happy', reply: '그럼 됐어. 그냥 궁금했어.', bonus: 1 },
    ],
  },
  {
    id: 'remember', trigger: 'arrive', type: 'special', when: { onlyLevel: [1, 2], memory: true },
    beats: [
      ['neutral', '지난번에 이 얘기 했었잖아요. "{memory}".', 'none', { before: 0.8, look: 'user' }],
      ['happy', '갑자기 생각나서요. 요즘은 어때요?'],
    ],
    choices: [
      { text: '그걸 기억해요?', emotion: 'flustered', reply: '포스트잇에 적어 놨거든요. ...아, 이건 말하지 말걸.', bonus: 2 },
      { text: '별일 없어요', emotion: 'happy', reply: '그럼 됐어요. 그냥 궁금했어요.', bonus: 1 },
    ],
  },
  {
    id: 'leftover-3', trigger: 'arrive', type: 'special', when: { level: 3, leftover: true },
    beats: [
      ['neutral', '이거 아직 목록에 남아 있더라. "{leftover}".', 'none', { look: 'tasks', before: 0.4 }],
      ['happy', '10분만 먼저 해 볼래?', 'none', { look: 'user' }],
    ],
    choices: [
      { text: '응, 10분만 해 볼게', emotion: 'happy', reply: '좋아. 그럼 바로 시작할게.', bonus: 1, act: { type: 'focus_start', minutes: 10 } },
      { text: '오늘은 다른 거 먼저', emotion: 'neutral', reply: '그래, 급한 것부터 해.' },
    ],
  },
  {
    id: 'leftover', trigger: 'arrive', type: 'special', when: { onlyLevel: [1, 2], leftover: true },
    beats: [
      ['neutral', '이거 아직 목록에 남아 있던데요. "{leftover}".', 'none', { look: 'tasks', before: 0.4 }],
      ['happy', '10분만 먼저 해 볼래요?', 'none', { look: 'user' }],
    ],
    choices: [
      { text: '네, 10분만 해 볼게요', emotion: 'happy', reply: '좋아요. 그럼 바로 시작할게요.', bonus: 1, act: { type: 'focus_start', minutes: 10 } },
      { text: '오늘은 다른 거 먼저요', emotion: 'neutral', reply: '네, 급한 것부터 해요.' },
    ],
  },

  // ---------- 쪽지 적기: 휴식이 끝났을 때만, 종류마다 하루 한 번 ----------
  {
    id: 'offer-first-3', trigger: 'breakEnd', type: 'special', when: { level: 3, offer: 'first' },
    beats: [['smirk', '네 할 일 중에 뭐부터 끝낼지 나 알 것 같아. 쪽지에 적어 볼까? 틀리면 부탁 하나 들어줄게.', 'chin_rest']],
    choices: [
      { text: '그래, 적어 봐', emotion: 'happy', reply: '적었다. 할 일 하나 끝내면 그때 같이 펴 보자.', note: { topic: 'first', pick: 'miss' } },
      { text: '오늘은 그냥 할래', emotion: 'neutral', reply: '응, 편하게 해.' },
    ],
  },
  {
    id: 'offer-first', trigger: 'breakEnd', type: 'special', when: { onlyLevel: [1, 2], offer: 'first' },
    beats: [['smirk', '할 일 중에 뭐부터 끝낼지 저 알 것 같아요. 쪽지에 적어 볼까요? 틀리면 제가 뭐 하나 살게요.', 'chin_rest']],
    choices: [
      { text: '네, 적어 봐요', emotion: 'happy', reply: '적었어요. 할 일 하나 끝내면 그때 같이 펴 봐요.', note: { topic: 'first', pick: 'miss' } },
      { text: '오늘은 그냥 할래요', emotion: 'neutral', reply: '네, 편하게 해요.' },
    ],
  },
  {
    id: 'offer-next-3', trigger: 'breakEnd', type: 'special', when: { level: 3, offer: 'next' },
    beats: [['smirk', '이번엔 몇 분 할지 내가 맞혀 볼까? 틀리면 부탁 하나 들어줄게.', 'chin_rest']],
    choices: [
      { text: '그래, 맞혀 봐', emotion: 'happy', reply: '쪽지에 적었다. 이제 몇 분 할지 골라. 끝나면 같이 펴 보자.', note: { topic: 'next', pick: 'miss' } },
      { text: '오늘은 그냥 할래', emotion: 'neutral', reply: '응, 그럼 다음에 하자.' },
    ],
  },
  {
    id: 'offer-next', trigger: 'breakEnd', type: 'special', when: { onlyLevel: [1, 2], offer: 'next' },
    beats: [['smirk', '이번엔 몇 분 할지 제가 맞혀 볼까요? 틀리면 제가 뭐 하나 살게요.', 'chin_rest']],
    choices: [
      { text: '네, 맞혀 봐요', emotion: 'happy', reply: '쪽지에 적었어요. 이제 몇 분 할지 골라요. 끝나면 같이 펴 봐요.', note: { topic: 'next', pick: 'miss' } },
      { text: '오늘은 그냥 할래요', emotion: 'neutral', reply: '네, 그럼 다음에 해요.' },
    ],
  },

  // ---------- 평소: 언제든 나오는 기본 반응 ----------
  // 3단계부터는 반말이다. 같은 순간이면 위에 적힌 쪽이 먼저 나온다
  {
    id: 'arrive-3', trigger: 'arrive', type: 'ambient', when: { level: 3 }, ai: 'arrive',
    variants: [
      ['happy', '왔어? 나도 방금 앉았어.', 'wave'],
      ['smirk', '어, 왔다. 안 그래도 심심했는데.'],
      ['neutral', '왔어? 오늘은 뭐부터 할 거야?'],
      ['laugh', '너 올 것 같아서 문 쪽 봤는데 진짜 왔네.'],
    ],
  },
  {
    id: 'start-3', trigger: 'start', type: 'ambient', when: { level: 3 },
    variants: [
      ['happy', '응, 파이팅. 끝나면 말 걸게.'],
      ['neutral', '그래, 나도 내 일 할게.'],
      ['smirk', '나 안 떠들게. 진짜로.'],
      ['serious', '좋아, 시작. 이따 봐.'],
    ],
  },
  {
    id: 'complete-3', trigger: 'complete', type: 'ambient', when: { level: 3 }, ai: 'complete',
    variants: [
      ['happy', '끝! 고생했어.'],
      ['smirk', '말 걸고 싶은 거 참느라 힘들었어. 나도 칭찬해 줘.'],
      ['laugh', '나 중간에 너 한 번 쳐다봤는데 몰랐지?'],
      ['shy', '고생했어. ...이제 나랑 놀아.'],
      ['neutral', '수고했어. 물 마시러 갈 건데 같이 갈래?'],
    ],
  },
  {
    id: 'quit-3', trigger: 'quit', type: 'ambient', when: { level: 3 }, ai: 'quit',
    variants: [
      ['neutral', '괜찮아. 안 되는 날도 있지 뭐.'],
      ['smirk', '잘됐다. 나도 쉬고 싶었어.'],
      ['happy', '그래, 좀 쉬자. 이따 10분만 해도 되고.'],
    ],
  },
  {
    id: 'break-end-3', trigger: 'breakEnd', type: 'ambient', when: { level: 3 },
    variants: [
      ['neutral', '쉬는 시간 끝났다. 한 번 더 할래?'],
      ['sleepy', '벌써 끝났어? 쉬는 시간은 왜 이렇게 짧지.'],
      ['pout', '아, 더 놀고 싶은데. 일해야겠지?'],
    ],
  },
  {
    id: 'silence-3', trigger: 'silence', type: 'ambient', when: { level: 3 }, ai: 'quiet',
    variants: [
      ['smirk', '무슨 생각 해? 내 생각?'],
      ['neutral', '이렇게 아무 말 안 하고 있어도 편하네.', 'none', { look: 'window' }],
      ['surprised', '아, 부장님 물 줘야 되는데. ...내 화분 이름 말이야.', 'none', { look: 'window' }],
    ],
  },
  {
    id: 'focus-touch-3', trigger: 'focusTouch', type: 'ambient', when: { level: 3 },
    variants: [
      ['serious', '쉿. 끝나고 놀자.'],
      ['shy', '지금은 안 돼. 이따가.'],
    ],
  },
  {
    id: 'back-3', trigger: 'back', type: 'ambient', when: { level: 3 },
    variants: [['neutral', '어, 왔어?'], ['smirk', '금방 왔네. 나 보고 싶었어?'], ['happy', '응, 나 여기 있어.']],
  },
  {
    id: 'back', trigger: 'back', type: 'ambient',
    variants: [['neutral', '어, 다시 왔네요.'], ['smirk', '금방 왔네요? 저 보고 싶었어요?'], ['happy', '네, 저 여기 있어요.']],
  },
  {
    id: 'arrive-morning', trigger: 'arrive', type: 'ambient', when: { time: 'morning' }, ai: 'arrive',
    variants: [
      ['sleepy', '좋은 아침이에요. 저 커피 마시기 전이라 아직 좀 멍해요.'],
      ['happy', '왔어요? 좋은 아침이에요, 대리님.', 'wave'],
    ],
  },
  {
    id: 'arrive-day', trigger: 'arrive', type: 'ambient', when: { time: 'day' }, ai: 'arrive',
    variants: [
      ['smirk', '어, 왔어요? 안 그래도 심심했는데.'],
      ['happy', '왔어요, 대리님? 오늘은 뭐부터 할 거예요?', 'wave'],
    ],
  },
  {
    id: 'arrive-sunset', trigger: 'arrive', type: 'ambient', when: { time: 'sunset' }, ai: 'arrive',
    variants: [
      ['neutral', '왔어요? 벌써 저녁이네요. 시간 진짜 빠르다.'],
      ['happy', '어, 대리님! 저도 아직 할 일 남았는데 잘됐다.', 'wave'],
    ],
  },
  {
    id: 'arrive-night', trigger: 'arrive', type: 'ambient', when: { time: 'night' }, ai: 'arrive',
    variants: [
      ['surprised', '어, 이 시간에 왔어요? 저만 있는 줄 알았는데.'],
      ['sleepy', '왔어요? 늦었으니까 오늘은 조금만 해요, 우리.'],
    ],
  },
  {
    id: 'start', trigger: 'start', type: 'ambient',
    variants: [
      ['happy', '네, 파이팅! 끝나면 말 걸게요.'],
      ['neutral', '좋아요. 저도 제 일 할게요.'],
      ['smirk', '저 조용히 있을게요. 진짜로요.'],
    ],
  },
  {
    id: 'complete', trigger: 'complete', type: 'ambient', ai: 'complete',
    variants: [
      ['happy', '끝! 고생했어요. 이제 좀 쉬어요.'],
      ['smirk', '저 중간에 한 번 쳐다봤는데 몰랐죠?'],
      ['laugh', '수고했어요. 저 말 안 걸고 잘 참았죠?'],
      ['neutral', '고생했어요. 저 물 뜨러 갈 건데 같이 갈래요?'],
    ],
  },
  {
    id: 'quit', trigger: 'quit', type: 'ambient', ai: 'quit',
    variants: [
      ['neutral', '괜찮아요. 안 되는 날도 있죠, 뭐.'],
      ['happy', '그래요, 좀 쉬어요. 이따 10분만 해도 되고요.'],
    ],
  },
  {
    id: 'break-end', trigger: 'breakEnd', type: 'ambient',
    variants: [
      ['neutral', '쉬는 시간 끝났어요. 한 번 더 할래요?'],
      ['sleepy', '벌써 끝났어요? 쉬는 시간은 왜 이렇게 짧죠.'],
    ],
  },
  {
    id: 'silence', trigger: 'silence', type: 'ambient', ai: 'quiet',
    variants: [
      ['surprised', '아, 부장님 물 줘야 되는데. ...제 화분 이름이에요.', 'none', { look: 'window' }],
      ['laugh', '쉴 때 말 많이 하려고 했는데 막상 할 말이 없네요.'],
      ['smirk', '무슨 생각 해요? 저는 뭐 먹을지 생각 중이었는데.'],
    ],
  },
  {
    id: 'focus-touch', trigger: 'focusTouch', type: 'ambient',
    variants: [
      ['serious', '쉿. 끝나고 얘기해요.'],
      ['smirk', '지금은 안 돼요. 이따가요.'],
    ],
  },

  // 손길: 같은 행동이라도 사이에 따라 반응이 달라진다
  { id: 'headpat-1', trigger: 'headpat', type: 'ambient', when: { onlyLevel: 1 }, variants: [['surprised', '어? 대리님, 지금 제 머리 만지신 거예요?'], ['pout', '아, 머리 망가져요. 아침에 얼마나 열심히 한 건데.']] },
  { id: 'headpat-2', trigger: 'headpat', type: 'ambient', when: { onlyLevel: 2 }, variants: [['pout', '저 지금 칭찬받은 거예요, 놀림받은 거예요?'], ['smirk', '대리님, 저 강아지 아니에요.']] },
  { id: 'headpat-3', trigger: 'headpat', type: 'ambient', when: { onlyLevel: 3 }, variants: [['flustered', '깜짝이야. 갑자기 그러면 놀라잖아.'], ['shy', '...뭐야, 갑자기.']] },
  { id: 'headpat-4', trigger: 'headpat', type: 'ambient', when: { onlyLevel: 4 }, variants: [['shy', '...조금만 더 해 줘. 아니야, 못 들은 걸로 해.'], ['happy', '뭐야, 나 잘했다고 해 주는 거야?']] },
  // 한마디 한 뒤에도 계속 쓰다듬으면: 덜 가까우면 말리고, 가까우면 받아 준다
  { id: 'headpat-more-1', trigger: 'headpatMore', type: 'ambient', when: { onlyLevel: 1 }, variants: [['flustered', '저, 대리님... 언제까지 하실 거예요?'], ['huffy', '이제 그만요! 머리 다 헝클어졌잖아요.']] },
  { id: 'headpat-more-2', trigger: 'headpatMore', type: 'ambient', when: { onlyLevel: 2 }, variants: [['shy', '...생각보다 나쁘진 않네요. 딱 오늘만이에요.'], ['flustered', '아직도요? 누가 보면 어쩌려고요.']] },
  { id: 'headpat-more-3', trigger: 'headpatMore', type: 'ambient', when: { onlyLevel: 3 }, variants: [['shy', '...계속할 거야? 나 이러다 졸겠다.'], ['smirk', '뭐야, 은근히 잘하네. 어디서 배웠어?']] },
  { id: 'headpat-more-4', trigger: 'headpatMore', type: 'ambient', when: { onlyLevel: 4 }, variants: [['sleepy', '이러다 나 잠들면 네가 책임져.'], ['touched', '...있잖아, 이거 좋다. 오늘 좀 힘들었거든.']] },
  { id: 'poke-1', trigger: 'poke', type: 'ambient', when: { onlyLevel: 1 }, variants: [['neutral', '네, 부르셨어요?'], ['smirk', '네? 그냥 찔러 본 거죠, 지금?']] },
  { id: 'poke-2', trigger: 'poke', type: 'ambient', when: { onlyLevel: 2 }, variants: [['smirk', '왜요, 심심해요?'], ['laugh', '아, 하지 마요. 저 간지럼 많이 타요.']] },
  { id: 'poke-3', trigger: 'poke', type: 'ambient', when: { onlyLevel: 3 }, variants: [['smirk', '왜, 심심해?'], ['laugh', '하지 마, 나 간지럼 많이 탄단 말이야.']] },
  { id: 'poke-4', trigger: 'poke', type: 'ambient', when: { onlyLevel: 4 }, variants: [['happy', '응, 왜?'], ['smirk', '또 찌른다. 그냥 부르면 되잖아.']] },
  // 볼 찌르기: 부끄러워하면서 발끈한다. 거듭 찌르면 cheekMad로 넘어간다
  { id: 'cheek-1', trigger: 'cheek', type: 'ambient', when: { onlyLevel: 1 }, variants: [['huffy', '앗, 지금 제 볼 찌르셨어요? 대리님 손가락 압수예요.'], ['flustered', '뭐, 뭐 하시는 거예요. 사람들 보잖아요.']] },
  { id: 'cheek-2', trigger: 'cheek', type: 'ambient', when: { onlyLevel: 2 }, variants: [['huffy', '아, 진짜! 말랑한지 궁금하면 본인 볼 만지세요.'], ['flustered', '안 빨개졌거든요? 찔러서 그런 거예요.']] },
  { id: 'cheek-3', trigger: 'cheek', type: 'ambient', when: { onlyLevel: 3 }, variants: [['huffy', '야! 너 방금 되게 자연스러웠다?'], ['flustered', '아니, 왜 찔러... 얼굴 뜨거워졌잖아.']] },
  { id: 'cheek-4', trigger: 'cheek', type: 'ambient', when: { onlyLevel: 4 }, variants: [['huffy', '또 찌르지. 너 나 빨개지는 거 보려고 그러지?'], ['shy', '...한 번만 봐준다. 진짜 한 번만.']] },
  { id: 'cheek-mad', trigger: 'cheekMad', type: 'ambient', when: { onlyLevel: [1, 2] }, variants: [['huffy', '그만요! 세 번 찔렀으면 커피 사셔야 돼요.', 'hide_face'], ['huffy', '대리님! 저 화났어요. 웃지 마세요!', 'shake']] },
  { id: 'cheek-mad-3', trigger: 'cheekMad', type: 'ambient', when: { onlyLevel: [3, 4] }, variants: [['huffy', '그만! 나 지금 화난 거야. 빨개진 거 아니고!', 'hide_face'], ['huffy', '너 이리 와. 네 볼도 똑같이 찌를 거야.', 'shake']] },
  // 몸에 손대려 할 때: 놀리거나 부끄러워하지 않고 거절한다
  { id: 'refuse', trigger: 'refuse', type: 'ambient', when: { onlyLevel: [1, 2] }, variants: [['firm', '잠깐만요. 그건 하지 마세요.', 'shake'], ['firm', '대리님, 이건 장난으로 안 넘어가요. 손 치우세요.', 'shake']] },
  { id: 'refuse-3', trigger: 'refuse', type: 'ambient', when: { onlyLevel: [3, 4] }, variants: [['firm', '하지 마. 이건 장난으로 안 받아.', 'shake'], ['firm', '싫어. 손 치워.', 'shake']] },
];

// ---------- AI 없이 채팅에 답하는 대사 ----------
export type ChatKind =
  | 'crisis' | 'askback' | 'care' | 'confused' | 'angry' | 'real' | 'who' | 'help' | 'start' | 'like' | 'praise' | 'cheer' | 'good' | 'thanks' | 'sorry'
  | 'selfdown' | 'hateme' | 'curse' | 'dislike' | 'noisy' | 'dull' | 'ugly' | 'fool' | 'stoptease' | 'quiet' | 'space' | 'turndown' | 'dry' | 'mum' | 'meh' | 'complain'
  | 'crush' | 'blush' | 'sulking' | 'joking' | 'funny' | 'rest' | 'longtime' | 'bye' | 'away' | 'greet' | 'sleepy' | 'lazy' | 'bored' | 'ate' | 'meal' | 'doing' | 'laugh' | 'yes' | 'no' | 'request' | 'herself' | 'question' | 'chat';

// 1, 2단계. 되묻지 않고 짧게 받는다. 다음 말도 알아들을 수 있다는 보장이 없기 때문이다
export const CHAT_FALLBACK: Record<ChatKind, Line[]> = {
  crisis: [
    ['serious', '대리님, 이건 장난 안 칠게요. 혼자 있지 말고 지금 가까운 사람이나 자살예방상담전화 109에 꼭 연락해요. 24시간 받아요.'],
  ],
  askback: [['happy', '저요? 저는 괜찮아요. 물어봐 줘서 고마워요.']],
  care: [
    ['serious', '그랬구나. 오늘은 장난 안 칠게요. 좀 쉬었다 해요.'],
    ['neutral', '아이고. 무리하지 마요. 저 옆에 있을게요.', 'nod'],
  ],
  confused: [['flustered', '아, 미안해요. 제가 잘못 알아들었나 봐요.'], ['shy', '제가 이상하게 말했죠? 미안해요.']],
  angry: [['serious', '지금 많이 짜증 났구나. 저 조용히 있을게요.'], ['neutral', '아이고. 그럴 땐 잠깐 쉬는 게 낫더라고요.']],
  real: [['neutral', '저는 이 앱에 있는 캐릭터예요. 진짜 사람은 아니에요.']],
  who: [['smirk', '서하린, 스물일곱, 입사 3년 차요. 면접 보는 것 같네.']],
  help: [['neutral', '할 일 적기, 음악 틀기, 타이머 시작은 제가 할 수 있어요. "25분 시작"처럼 말해 주세요.']],
  start: [['happy', '좋아요. 시작 버튼 누르면 저도 조용히 일할게요.']],
  like: [['flustered', '어... 갑자기 그러면 저 할 말이 없잖아요.'], ['shy', '네? 아니, 잠깐만요. 그런 말은 좀 천천히 해요.']],
  praise: [['shy', '아, 왜 그래요, 갑자기. ...고마워요.'], ['touched', '...방금 그 말, 포스트잇에 적어 놔도 돼요?'], ['flustered', '저요? 놀리는 거 아니죠? 그럼 고맙고요.']],
  cheer: [['happy', '잘하고 있어요. 이건 장난 아니고 진짜로요.'], ['happy', '괜찮을 거예요. 파이팅.']],
  good: [['happy', '오, 진짜요? 잘됐다!'], ['surprised', '와, 고생했어요.']],
  thanks: [['shy', '뭘요. 별것도 아닌데.'], ['happy', '저도 고마워요.']],
  sorry: [['happy', '에이, 괜찮아요.'], ['neutral', '아니에요, 신경 쓰지 마요.']],
  // 감정 반응. 시무룩해도 대사 안에서 스스로 풀린다. 사과를 바라거나 탓하지 않는다 (docs/direction-guide.md)
  selfdown: [['serious', '저는 그렇게 생각 안 해요. 장난 아니고 진짜로요.'], ['serious', '저는 대리님 옆자리라서 좋아요. 그것만 알아 둬요.']],
  hateme: [['surprised', '네? 아니요. 그럴 리가 없잖아요.'], ['serious', '아니에요. 그건 장난으로도 그렇다고 안 할래요.']],
  curse: [['serious', '그 말은 장난으로 못 받겠어요. 저 잠깐 조용히 있을게요.']],
  dislike: [['sulky', '아... 그래요? 저 딱 3초만 시무룩할게요. 하나, 둘, 셋. 됐다.', 'slump'], ['sulky', '어, 방금 건 좀 세네요. ...괜찮아요. 사탕 하나 먹으면 풀려요.']],
  noisy: [['sulky', '저 시끄러웠어요? 그럼 입 꾹 다물고 있을게요. ...1분은 할 수 있어요.'], ['flustered', '아, 제가 좀 신났나 봐요. 이제 조용히 할게요.', 'hide_face']],
  dull: [['sulky', '재미없었어요? 나름 준비한 건데. ...다음 건 진짜 웃겨요.'], ['pout', '인정할게요. 사실 저도 말하자마자 아차 했어요.']],
  ugly: [['pout', '이상하다. 아침에 거울 봤을 땐 괜찮았는데.'], ['proud', '그래요? 저는 제 얼굴 마음에 드는데.']],
  fool: [['pout', '저 바보 아니거든요. 쪽지는 좀 자주 틀리지만.'], ['proud', '저 입사 3년 차예요. 바보였으면 벌써 들켰죠.']],
  stoptease: [['neutral', '네, 알겠어요. 오늘은 안 놀릴게요.', 'nod'], ['shy', '제가 좀 심했나 봐요. 이제 안 할게요.']],
  quiet: [['neutral', '네, 조용히 있을게요.', 'nod'], ['neutral', '알겠어요. 저도 제 일 하고 있을게요.', 'nod']],
  space: [['neutral', '네, 그럴게요. 저 여기 있으니까 필요할 때 불러요.', 'nod']],
  turndown: [['smirk', '어, 저 방금 차인 거예요? 알았어요. 그래도 사탕은 나눠 줄게요.'], ['happy', '네, 알겠어요. 저는 지금처럼 옆자리면 좋아요.', 'nod']],
  dry: [['smirk', '네, 어쩌라는 건 아니고요. 그냥 말해 보고 싶었어요.'], ['pout', '너무 시큰둥한 거 아니에요? ...알았어요, 다른 얘기 할게요.']],
  mum: [['neutral', '네, 말 안 해도 돼요. 그냥 이러고 있어요, 우리.'], ['neutral', '괜찮아요. 저도 그냥 앉아 있을게요.', 'nod']],
  meh: [['curious', '별로예요? 그럼 그건 넘어가요.'], ['neutral', '음, 별로구나. 그럼 우리 딴 얘기 해요.']],
  complain: [['pout', '아, 그거 진짜 싫죠. 그 마음 알아요.', 'nod'], ['neutral', '그럴 만해요. 그거 좋아하는 사람이 몇이나 되겠어요.', 'nod']],
  crush: [['flustered', '네? 누가 그래요? ...아니, 그런 걸 왜 갑자기 물어봐요.'], ['shy', '그건 지금 대답 안 할래요. ...자, 일해요, 일.']],
  blush: [['flustered', '더워서 그래요, 더워서. 보지 마요.', 'hide_face'], ['shy', '저 원래 얼굴 잘 빨개져요. 진짜예요.']],
  sulking: [['proud', '저 안 삐졌어요. ...아까 조금 그랬는데, 벌써 다 풀렸어요.'], ['smirk', '누가요? 저 3초면 다 까먹는 사람이에요.']],
  joking: [['pout', '뭐예요, 진짜인 줄 알았잖아요. ...다행이다.'], ['laugh', '아, 장난이었구나. 저 방금 완전 속았어요.']],
  funny: [['proud', '그죠? 저 원래 웃긴 사람이에요. 다들 몰라서 그렇지.'], ['happy', '웃었으면 됐어요. 저 지금 되게 뿌듯해요.']],
  rest: [['happy', '그래요, 푹 쉬어요. 저도 좀 쉴게요.', 'nod'], ['neutral', '네, 쉬어요. 오늘은 그만해도 돼요.']],
  longtime: [['happy', '오랜만이에요. 잘 왔어요.', 'wave'], ['happy', '바쁠 땐 그럴 수 있죠. 얼굴 보니까 좋네요.']],
  bye: [['happy', '네, 들어가요. 오늘 고생했어요.', 'wave'], ['neutral', '조심히 가요. 다음에 봐요.', 'wave']],
  away: [['neutral', '네, 다녀와요.'], ['happy', '천천히 다녀와요.', 'wave']],
  greet: [['happy', '안녕하세요, 대리님.', 'wave'], ['happy', '네, 안녕하세요. 오늘도 잘 부탁드려요.', 'wave']],
  sleepy: [['sleepy', '저도요. 커피 마셔야 되나.'], ['neutral', '졸리면 잠깐 엎드려 있어도 돼요. 모른 척할게요.']],
  lazy: [['pout', '저도 하기 싫어요. 진짜 그런 날 있죠.'], ['neutral', '그럼 딱 10분만 해 봐요. 저도 할게요.']],
  bored: [['neutral', '저도 좀 심심하던 참이에요.'], ['smirk', '그죠? 오늘따라 시간 진짜 안 가네.']],
  ate: [['neutral', '저도 먹었어요. 이제 졸릴 일만 남았네요.']],
  meal: [['happy', '아, 저도 배고파요. 전 김치찌개 먹고 싶어요.'], ['smirk', '먹는 얘기 하니까 저도 배고프네요.']],
  doing: [['smirk', '저요? 일하는 척하고 있었어요.'], ['neutral', '그냥 앉아 있었어요. 딴생각하면서.']],
  laugh: [['laugh', '왜 웃어요. 저도 웃기잖아요.'], ['laugh', '하하, 웃는 거 보니까 좋네요.']],
  yes: [['happy', '네, 좋아요.'], ['neutral', '네, 알겠어요.']],
  no: [['neutral', '아, 네. 알겠어요.'], ['neutral', '아니구나. 알았어요.']],
  request: [['neutral', '음, 그건 제가 못 해요. 미안해요.']],
  herself: [['smirk', '저요? 음, 그건 비밀이에요.']],
  question: [['neutral', '음, 그건 저도 잘 모르겠어요.'], ['neutral', '글쎄요. 저도 모르겠네요.']],
  // 내용을 알아듣지 못했을 때. 아는 척하지 않고, 어떤 말 뒤에 와도 어긋나지 않게 받는다
  chat: [['neutral', '아, 그렇구나.'], ['neutral', '음, 그래요?'], ['happy', '아, 네. 듣고 있어요.']],
};

// 3단계부터. 위기 안내는 단계와 상관없이 하나만 쓴다
export const CHAT_CLOSE: Record<Exclude<ChatKind, 'crisis'>, Line[]> = {
  askback: [['happy', '나? 나는 괜찮아. 물어봐 줘서 고마워.']],
  care: [['serious', '그랬구나. 오늘은 장난 안 칠게. 좀 쉬었다 해.'], ['neutral', '아이고. 무리하지 마. 나 옆에 있을게.', 'nod']],
  confused: [['flustered', '아, 미안. 내가 잘못 알아들었나 봐.'], ['shy', '내가 이상하게 말했지? 미안.']],
  angry: [['serious', '지금 많이 짜증 났구나. 나 조용히 있을게.'], ['neutral', '아이고. 그럴 땐 잠깐 쉬는 게 낫더라.']],
  real: [['neutral', '난 이 앱에 있는 캐릭터야. 진짜 사람은 아니야.']],
  who: [['smirk', '서하린, 스물일곱. 다 알면서 왜 물어봐.']],
  help: [['neutral', '할 일 적기, 음악 틀기, 타이머 시작은 내가 할 수 있어. "25분 시작"처럼 말해 줘.']],
  start: [['happy', '좋아. 시작 버튼 누르면 나도 조용히 일할게.']],
  like: [['flustered', '어... 갑자기 그러면 나 할 말이 없잖아.'], ['shy', '...뭐야. 얼굴 빨개졌잖아.']],
  praise: [['shy', '아, 왜 그래, 갑자기. ...고마워.'], ['touched', '...방금 그 말, 포스트잇에 적어 놔도 돼?'], ['flustered', '나? 놀리는 거 아니지? 그럼 고맙고.']],
  cheer: [['happy', '잘하고 있어. 이건 장난 아니고 진짜로.'], ['happy', '괜찮을 거야. 파이팅.']],
  good: [['happy', '오, 진짜? 잘됐다!'], ['surprised', '와, 고생했어.']],
  thanks: [['shy', '뭘. 별것도 아닌데.'], ['happy', '나도 고마워.']],
  sorry: [['happy', '에이, 괜찮아.'], ['neutral', '아니야, 신경 쓰지 마.']],
  // 감정 반응. 시무룩해도 대사 안에서 스스로 풀린다. 사과를 바라거나 탓하지 않는다 (docs/direction-guide.md)
  selfdown: [['serious', '난 그렇게 생각 안 해. 장난 아니고 진짜로.'], ['serious', '난 네 옆자리라서 좋아. 그것만 알아 둬.']],
  hateme: [['surprised', '뭐? 아니. 그럴 리가 없잖아.'], ['serious', '아니야. 그건 장난으로도 그렇다고 안 할래.']],
  curse: [['serious', '그 말은 장난으로 못 받겠어. 나 잠깐 조용히 있을게.']],
  dislike: [['sulky', '어... 진짜? 나 딱 3초만 시무룩할게. 하나, 둘, 셋. 됐다.', 'slump'], ['sulky', '와, 방금 건 좀 셌다. ...괜찮아. 사탕 하나 먹으면 풀려.']],
  noisy: [['sulky', '나 시끄러웠어? 그럼 입 꾹 다물고 있을게. ...1분은 할 수 있어.'], ['flustered', '아, 너랑 있으니까 내가 좀 신났나 봐. 조용히 할게.', 'hide_face']],
  dull: [['sulky', '재미없었어? 나름 준비한 건데. ...다음 건 진짜 웃겨.'], ['pout', '인정. 사실 나도 말하자마자 아차 했어.']],
  ugly: [['pout', '이상하다. 아침에 거울 봤을 땐 괜찮았는데.'], ['proud', '그래? 나는 내 얼굴 마음에 드는데.']],
  fool: [['pout', '나 바보 아니거든. 쪽지는 좀 자주 틀리지만.'], ['proud', '나 입사 3년 차야. 바보였으면 벌써 들켰지.']],
  stoptease: [['neutral', '응, 알겠어. 오늘은 안 놀릴게.', 'nod'], ['shy', '내가 좀 심했나 봐. 이제 안 할게.']],
  quiet: [['neutral', '응, 조용히 있을게.', 'nod'], ['neutral', '알겠어. 나도 내 일 하고 있을게.', 'nod']],
  space: [['neutral', '응, 그럴게. 나 여기 있으니까 필요할 때 불러.', 'nod']],
  turndown: [['smirk', '어, 나 방금 차인 거야? 알았어. 그래도 사탕은 나눠 줄게.'], ['happy', '응, 알겠어. 나는 지금처럼 옆자리면 좋아.', 'nod']],
  dry: [['smirk', '응, 어쩌라는 건 아니고. 그냥 말해 보고 싶었어.'], ['pout', '너무 시큰둥한 거 아니야? ...알았어, 다른 얘기 할게.']],
  mum: [['neutral', '응, 말 안 해도 돼. 그냥 이러고 있자.'], ['neutral', '괜찮아. 나도 그냥 앉아 있을게.', 'nod']],
  meh: [['curious', '별로야? 그럼 그건 넘어가자.'], ['neutral', '음, 별로구나. 그럼 우리 딴 얘기 하자.']],
  complain: [['pout', '아, 그거 진짜 싫지. 그 마음 알아.', 'nod'], ['neutral', '그럴 만해. 그거 좋아하는 사람이 몇이나 되겠어.', 'nod']],
  crush: [['flustered', '누가 그래? ...그런 걸 그렇게 대놓고 물어보면 어떡해.', 'hide_face'], ['shy', '알면서 왜 물어봐. ...아니야, 모르면 됐어.']],
  blush: [['flustered', '더워서 그래, 더워서. 보지 마.', 'hide_face'], ['shy', '...네가 자꾸 보니까 그렇지.']],
  sulking: [['proud', '나 안 삐졌어. ...아까 조금 그랬는데, 벌써 다 풀렸어.'], ['smirk', '누가? 나 3초면 다 까먹는 사람이야.']],
  joking: [['pout', '뭐야, 진짜인 줄 알았잖아. ...다행이다.'], ['laugh', '아, 장난이었어? 나 방금 완전 속았어.']],
  funny: [['proud', '그치? 나 원래 웃긴 사람이야. 다들 몰라서 그렇지.'], ['happy', '웃었으면 됐어. 나 지금 되게 뿌듯해.']],
  rest: [['happy', '그래, 푹 쉬어. 나도 좀 쉴게.', 'nod'], ['neutral', '응, 쉬어. 오늘은 그만해도 돼.']],
  longtime: [['happy', '오랜만이야. 잘 왔어.', 'wave'], ['happy', '바쁠 땐 그럴 수 있지. 얼굴 보니까 좋다.']],
  bye: [['happy', '응, 들어가. 오늘 고생했어.', 'wave'], ['neutral', '조심히 가. 다음에 봐.', 'wave']],
  away: [['neutral', '응, 다녀와.'], ['happy', '천천히 다녀와.', 'wave']],
  greet: [['happy', '응, 안녕.', 'wave'], ['happy', '안녕. 보니까 좋네.', 'wave']],
  sleepy: [['sleepy', '나도. 커피 마셔야 되나.'], ['neutral', '졸리면 잠깐 엎드려 있어. 모른 척할게.']],
  lazy: [['pout', '나도 하기 싫어. 진짜 그런 날 있지.'], ['neutral', '그럼 딱 10분만 해 봐. 나도 할게.']],
  bored: [['neutral', '나도 좀 심심하던 참이야.'], ['smirk', '그치? 오늘따라 시간 진짜 안 가네.']],
  ate: [['neutral', '나도 먹었어. 이제 졸릴 일만 남았네.']],
  meal: [['happy', '아, 나도 배고파. 난 김치찌개 먹고 싶어.'], ['smirk', '먹는 얘기 하니까 나도 배고프네.']],
  doing: [['smirk', '나? 일하는 척하고 있었어.'], ['neutral', '그냥 앉아 있었어. 딴생각하면서.']],
  laugh: [['laugh', '왜 웃어. 나도 웃기잖아.'], ['laugh', '하하, 웃는 거 보니까 좋네.']],
  yes: [['happy', '응, 좋아.'], ['neutral', '응, 알겠어.']],
  no: [['neutral', '아, 응. 알겠어.'], ['neutral', '아니구나. 알았어.']],
  request: [['neutral', '음, 그건 내가 못 해. 미안.']],
  herself: [['smirk', '나? 음, 그건 비밀이야.']],
  question: [['neutral', '음, 그건 나도 잘 모르겠어.'], ['neutral', '글쎄. 나도 모르겠네.']],
  chat: [['neutral', '아, 그렇구나.'], ['neutral', '음, 그래?'], ['happy', '응, 듣고 있어.']],
};

// AI 없이도 힘든 말에는 농담하지 않는다
// '다 끝내고 싶어'는 할 일 얘기일 때가 많아, 앞에 대상이 없을 때만 위기로 본다
export const CRISIS = /(죽고|뛰어\s*내리고|사라지고|없어지고|죽어\s*버리고)\s*싶|자살(?!골)|자해|살기\s*싫|살고\s*싶지\s*않|^\s*(이제|그냥|전부|모두)?\s*다\s*끝내고\s*싶/;
const CARE = /힘들|힘드|피곤|지쳤|지친|우울|슬프|슬퍼|아파(?!트)|아프(?!리카)|불안|망했|울고|외로/;

export const isCrisis = (text: string) => CRISIS.test(text);
// 위에서부터 처음 맞는 것을 쓴다. 자신 있게 알아들을 수 있는 짧은 말만 적고, 애매하면 chat으로 보낸다
const END = '\\s*[.!~?ㅋㅎㅠㅜ^]*$';
// 하린을 향한 말인지 가린다. "너", "하린 씨"로 시작하고 문장이 거기서 끝날 때만 하린 이야기로 본다.
// 부정("너 싫은 거 아니야"), 물음("너 싫어?"), 다른 대상("일 싫어")은 걸리지 않는다
const STOP = '\\s*[.!~ㅋㅎㅠㅜ^]*$';
const YOU = '(?:하린아|하린이|서하린|하린|너|넌|널|네가|니가)(?:\\s*씨)?(?:\\s*(?:는|은|이|가|도|를|을))?';
const YOURS = `(?:${YOU}|네|니)`;
const VERY = '(?:(?:진짜|정말|너무|좀|완전|제일|그냥|되게|오늘|오늘따라|왜\\s*이렇게|참|겁나|은근히?|이제)\\s*)*';
const ME = '(?:(?:나|난|나는|저|전|저는)\\s+)?';
const toHarin = (what: string, end = STOP) => new RegExp(`^${ME}${YOU}\\s*${VERY}(?:${what})${end}`);
const DULL = '(?:하나도\\s*)?재미\\s*(?:가\\s*)?(?:하나도\\s*)?없[^\\s]*|노잼[^\\s]*|(?:하나도\\s*)?안\\s*(?:웃겨|웃기|웃긴|재밌|재미있)[^\\s]*|썰렁[^\\s]*';
const BAD = '별로(?:야|다|네|예요|네요|였어|였어요)?';
const WORK = '(?:일|공부|업무|회의|회사|출근|야근|보고서|발표|숙제|과제|시험|수업|강의|수학|영어|코딩|메일|자료|월요일)(?:\\s*(?:하는\\s*거|하는\\s*게|준비|정리))?(?:이|가|은|는|도|를|을)?';
export const KINDS: [ChatKind, RegExp][] = [
  ['askback', /^(하린|서하린|너|넌)(?!무)(?!.*(나|저|내가|제가)\s).*(괜찮|힘들|피곤|졸려|졸리|아파|배고).*\?$/],
  ['care', CARE],
  ['care', /(기분|컨디션|몸|속)(이|도|은)?\s*(좀|너무|진짜|별로)?\s*(별로|안\s*좋)|혼자\s*있기\s*싫/],
  ['selfdown', /(내가|나\s*자신이|내\s*자신이|제가)\s*(너무|진짜|정말)?\s*(싫(어|다)|밉다|미워)(요)?\s*[.!~ㅠㅜ]*$|(^|\s)(나|난|나는|내가|저|전|저는|제가)\s*(왜\s*이렇게|진짜|정말|너무)?\s*(바보|멍청|한심|쓸모\s*없|못났)/],
  ['hateme', /^(혹시\s*|설마\s*|너\s*|넌\s*|하린\s*씨(는)?\s*)*(나|날|저|절|내가|제가)\s*(싫|미워|미운|귀찮|별로)[^\s]*\s*\?$/],
  ['sulking', /^(혹시\s*|설마\s*|너\s*|넌\s*|하린\s*씨\s*|지금\s*|아직도?\s*|벌써\s*|왜\s*)*(삐졌|삐친|삐쳤|시무룩|화\s*났|기분\s*상했|서운해|서운했)[^\s]*\s*\?$/],
  ['confused', /뭐래|뭐라는|뭔\s*(소리|말)|무슨\s*(소리|말)|못\s*알아듣|(^|\s)(말|한국어)[이가]?\s*(좀|너무|진짜)?\s*이상|딴소리|엉뚱/],
  ['curse', new RegExp(`^(?:${YOU}\\s*${VERY}|야\\s*)?(?:병신|ㅂㅅ|또라이|미친\\s*(?:놈|년))[^\\s]*${STOP}|^${YOU}\\s*${VERY}(?:쓰레기|죽어|꺼져|개새끼)[^\\s]*${STOP}`)],
  ['angry', /짜증|열\s*받|빡치|빡쳐|(^|\s)화\s*(나|났)|씨발|시발|ㅅㅂ|개새끼|닥쳐|^꺼져[.!]*$/],
  ['real', /^(너|넌|하린\s*씨?|혹시|진짜|정말|실제|는|은|\s)*(AI|인공지능|로봇|챗봇|사람)\s*(이야|야|이에요|예요|인가요|맞아|맞아요|이니|니)\s*\?$/i],
  ['who', /^(너|넌|네|하린\s*씨?|는|은|\s)*(이름이?\s*뭐|누구(야|세요|예요|신)|몇\s*살)[^\s]*\s*\??$/],
  ['help', /뭐\s*(를\s*)?할\s*(수|줄)\s*(있|아)|사용법|^이거\s*어떻게\s*(써|쓰|사용)|^도와\s*(줘|주세요)/],
  // 말을 멈춰 달라거나 혼자 있고 싶다는 부탁. 서운해하지 않고 그대로 따른다. quiet도 같다
  ['stoptease', /(놀리지|장난\s*(치지|하지))\s*(좀\s*)?(마|말아)|그만\s*(좀\s*)?(놀려|놀리)|장난\s*(좀\s*)?그만/],
  ['space', /말\s*(좀\s*)?(걸지|시키지)\s*마|혼자\s*(좀\s*)?있고\s*싶|혼자\s*있을래|(얘기|이야기|대화|말)하기\s*싫|내버려\s*(둬|두)/],
  // 하린을 향한 부정적인 말. 짧게 시무룩했다가 스스로 풀린다
  ['dislike', toHarin(`싫어|싫다|싫어요|싫네|싫어졌어|미워|미워요|밉다|최악[^\\s]*|실망[^\\s]*|${BAD}`)],
  ['dislike', new RegExp(`^${YOURS}\\s*(?:말투|목소리|성격|생각)(?:이|가|는|은|도)?\\s*${VERY}(?:${BAD}|싫[^\\s]*)${STOP}`)],
  ['dislike', new RegExp(`^${VERY}(?:미워|미워요|밉다)${STOP}|^${YOU}(?:이?랑|하고)\\s*${VERY}(?:일하|공부하|있|놀|앉)기\\s*${VERY}싫`)],
  ['noisy', toHarin('시끄러[^\\s]*|시끄럽[^\\s]*|말\\s*(?:이\\s*)?(?:너무\\s*|진짜\\s*)?많[^\\s]*|귀찮[^\\s]*|성가[^\\s]*|때문에\\s*집중.*안\\s*(?:돼|되)[^\\s]*')],
  ['quiet', new RegExp(`^(?:좀|아|야|너무|진짜|이제|잠깐만?|\\s)*(?:(?:시끄러워|시끄럽다|시끄럽네|시끄러)요?|(?:${YOU}\\s*)?조용히\\s*(?:좀\\s*)?(?:하자|있어|있자|해)(?:요|\\s*줘|\\s*줘요|\\s*주세요)?)${STOP}`)],
  ['dull', toHarin(DULL)],
  ['dull', new RegExp(`^(?:${YOURS}\\s*|방금\\s*|그\\s*)?(?:농담|개그|장난|유머)(?:이|은|도|가)?\\s*${VERY}(?:${DULL}|${BAD})${STOP}|^(?:하나도\\s*|진짜\\s*)?안\\s*(?:웃겨|웃기다|웃긴데|웃기거든)요?${STOP}`)],
  ['ugly', toHarin('못\\s*생[^\\s]*|안\\s*(?:예뻐|예쁘|이뻐|이쁘|귀여|귀엽)[^\\s]*|늙[^\\s]*')],
  ['fool', new RegExp(`^(?:${YOU}\\s*${VERY})?(?:바보|멍청이|멍충이)(?:야|다|네|예요|네요|같아|\\s*같아)?${STOP}|^${YOU}\\s*${VERY}멍청[^\\s]*${STOP}`)],
  ['turndown', toHarin('안\\s*좋아(?:해|해요|합니다)|좋아하지\\s*않아요?|좋아하는\\s*거\\s*아니[^\\s]*')],
  ['turndown', /(친구|동료)(로만|로|사이로|사이로만)\s*(지내|있자|있어요|남)/],
  ['complain', new RegExp(`^(?:${ME}(?:오늘|이번|이|요즘|진짜)?\\s*)(?:[^\\s]+\\s+)?${WORK}\\s*${VERY}(?:${DULL}|${BAD}|싫(?!지)[^\\s]*|지겨워[^\\s]*|지겹[^\\s]*)${STOP}`)],
  ['dry', /^(그래서|그래서\s*뭐|그래서요|어쩌라고|어쩌라고요|어쩌라구|관심\s*없어|관심\s*없어요|안\s*궁금해|안\s*궁금해요|안\s*물어봤어|그러든가|그러든지|알\s*바\s*아니야)\s*[.!?~]*$/],
  ['mum', /^[.…\s]+$|^(몰라|몰라요|됐어|됐어요|흠|흠+|음|음+|그냥|그냥요|글쎄|글쎄요|별로\s*할\s*말\s*없어)\s*[.~…]*$/],
  ['meh', new RegExp(`(?:^|\\s)${VERY}별로(?:야|다|네|예요|네요|였어|였어요)${STOP}|^${VERY}(?:이거|그거|저거|이건|그건)?\\s*${VERY}(?:별로|${DULL})${STOP}`)],
  ['joking', /^(아니\s*|에이\s*|방금\s*(건|거)\s*)*(농담|장난|뻥)(이야|이에요|이었어|이었어요|이지|이죠|인데|임|이었는데)\s*[.!~ㅋㅎ]*$/],
  ['crush', /^(혹시\s*|설마\s*|너\s*|넌\s*|하린\s*씨(는)?\s*|하린이?\s*)*(나|날|나를|저|절|저를)\s*(진짜\s*|혹시\s*)?(좋아하|좋아해|보고\s*싶었)[^\s]*\s*\?$/],
  ['crush', toHarin('(?:나|날|저|절)\\s*좋아하(?:지|죠|네|네요|는구나|잖아)')],
  ['blush', /^(?!내|나|제|저)(.*\s)?(얼굴|볼)(이|은)?\s*(왜\s*|엄청\s*|진짜\s*)?(빨개|빨갛|빨간)|^(너\s*|하린\s*씨\s*|지금\s*)*(부끄러워|부끄러운|부끄럽|설렜|설레|당황했|떨려)[^\s]*\s*\?$/],
  ['start', new RegExp(`^(이제|그럼|우리|슬슬|다시|같이|\\s)*(시작|집중|공부|일)\\s*(을|를)?\\s*(하자|할까|해\\s*볼까|해야지|해야겠다)요?${END}`)],
  ['like', new RegExp(`^(나|난|저|전|나는|저는|\\s)*(하린\\s*씨?|너|널|네|나|날|저|절)?(를|을|가|도)?\\s*(많이|진짜|정말)?\\s*(좋아해|좋아하|사랑해|사랑하|보고\\s*싶었)[^\\s]*${END}`)],
  ['praise', new RegExp(`^(하린\\s*씨?|너|넌|네가)?(는|은|도|가)?\\s*(오늘|진짜|정말|너무|참|\\s)*(예쁘|이쁘|예뻐|이뻐|귀엽|귀여워|귀여운|멋지|멋져|멋있|최고|착하|착해|똑똑|센스\\s*있|다정)[^\\s]*${END}`)],
  ['funny', toHarin('웃겨[^\\s]*|웃기[^\\s]*|웃긴[^\\s]*|재밌[^\\s]*|재미있[^\\s]*')],
  ['cheer', /응원해|칭찬해|잘했지|할\s*수\s*있을까|잘할\s*수|잘\s*될까|괜찮을까/],
  ['good', /^(진짜\s*|되게\s*|오늘\s*)*(재밌|재미있)(다|어|어요|네|네요|었어|었어요)\s*[.!~ㅋㅎ]*$|합격|붙었어|성공했|칭찬\s*받|(다|드디어|방금|일|회의|보고서)\s*(끝났|끝냈|끝!|끝$)|(^|\s)(다|드디어)\s*했어/],
  ['thanks', /고마워|고마웠|고맙|감사해|감사합|감사했|땡큐|ㄱㅅ/],
  ['longtime', /^(진짜\s*|정말\s*|와\s*)*오랜만(이|입)|(그동안|한동안|며칠|한참|자주).*못\s*(왔|와서|들어왔)/],
  ['sorry', /미안|죄송/],
  ['away', /다녀올|다녀오|갔다\s*올|갔다\s*오/],
  ['bye', new RegExp(`(안녕히|잘\\s*가|잘\\s*자|내일\\s*봐|나중에\\s*봐|이만\\s*갈|퇴근할게|퇴근한다|먼저\\s*갈게|들어갈게|자러\\s*갈)[^\\s]*${END}`)],
  ['greet', new RegExp(`^(안녕|하이|헬로|ㅎㅇ|반가워|반갑|좋은\\s*아침|굿모닝)[^\\s]*(\\s*(하린\\s*(씨|아)?|서하린))?${END}`)],
  ['sleepy', /졸려|졸리|졸음|잠\s*와|잠\s*온/],
  ['rest', /쉬고\s*싶|^(오늘은?\s*|이제\s*|좀\s*|나\s*|그냥\s*)*(그만\s*(할래|할게|하자|할까|해야겠)|쉴래|쉴게|쉴까|쉬자|쉬어야겠|여기까지)[^\s]*(\s*(할게|할래|하자)[^\s]*)?\s*[.!~?ㅠㅜ]*$/],
  ['lazy', /(하기|일하기|공부하기|집중하기)\s*(너무\s*|진짜\s*)?싫|귀찮|집중(이|도)?\s*(잘\s*)?안\s*[돼되]|(집에\s*가|퇴근하|놀)고\s*싶/],
  ['bored', /심심|지루|놀자|놀아\s*줘/],
  ['ate', /(밥|점심|저녁|아침|식사)\s*(은|는|을|를|도)?\s*(잘|맛있게|벌써|다)?\s*(먹었|드셨|하셨)/],
  ['meal', /배고[파프픈]|뭐\s*먹|먹을까|먹고\s*싶/],
  ['doing', /(뭐|뭘)\s*(해(?!야)|하고\s*있|하는\s*중|하세요)[^\s]*\s*[?~.!]*$/],
  ['laugh', /^[ㅋㅎ\s]+$|^(하하|헤헤|히히)+[.!~]*$/],
  ['yes', new RegExp(`^(응|웅|네|넵|넹|예|어|그래|그래요|좋아|좋아요|ㅇㅇ|ㅇㅋ|오케이|알겠어|알겠어요|알았어|알았어요)${END}`)],
  ['no', new RegExp(`^(아니|아니요|아뇨|아니야|싫어|싫어요|ㄴㄴ)${END}`)],
  ['request', /(해|알려|말해|추천해|불러|보여|들려|찾아|읽어|써|만들어)\s*(줘|줘요|주세요|줄래|줄래요|줄\s*수\s*있)/],
  ['herself', /^(너|넌|하린\s*씨?)(는|은|도|의|가)?\s.*\?\s*$/],
  ['question', /\?\s*$|(뭐야|어때|어때요|인가요|나요|(을|할|일|볼|갈|될|올|살)까|까요)\s*[.~]*$/],
];

export function kindOf(text: string): ChatKind {
  if (isCrisis(text)) return 'crisis';
  const said = text.trim();
  // "하린 씨, 안녕하세요"처럼 부르는 말을 떼고도 본다
  const bare = said.replace(/^(서하린|하린)\s*(씨|아|님)?\s*[,!~]*\s+/, '');
  return KINDS.find(([, pattern]) => pattern.test(said) || pattern.test(bare))?.[0] ?? 'chat';
}

export function fallbackFor(text: string, level = 1): Line[] {
  const kind = kindOf(text);
  return kind !== 'crisis' && level >= 3 ? CHAT_CLOSE[kind] : CHAT_FALLBACK[kind];
}

// 부탁받은 일을 실제로 한 뒤에 하는 말. failed는 하지 못했을 때이고, 모든 단계에서 쓰므로 혼잣말로 적는다
export const COMMAND_LINES: Record<Command['type'], { polite: Line[]; close: Line[]; failed: Line[] }> = {
  todo_add: {
    polite: [['happy', '적어 뒀어요.'], ['neutral', '네, 할 일에 넣었어요.'], ['smirk', '적었어요. 이제 안 까먹겠죠?']],
    close: [['happy', '적어 뒀어.'], ['smirk', '적었어. 이제 안 까먹겠지?']],
    failed: [['neutral', '어, 그건 이미 적혀 있네.']],
  },
  todo_done: {
    polite: [['happy', '체크했어요. 하나 줄었네요.', 'none', { look: 'user' }], ['happy', '네, 끝난 걸로 해 뒀어요. 고생했어요.'], ['laugh', '체크! 이거 은근히 기분 좋네요.']],
    close: [['happy', '체크했어. 하나 줄었다.', 'none', { look: 'user' }], ['happy', '끝난 걸로 해 뒀어. 고생했어.']],
    failed: [['neutral', '음, 어떤 걸 말하는 건지 모르겠네. 목록에서 직접 체크해야겠다.']],
  },
  todo_move: {
    polite: [['neutral', '네, 날짜 바꿔 뒀어요.', 'nod'], ['smirk', '옮겼어요. 그날의 대리님이 고생하겠네요.']],
    close: [['neutral', '응, 날짜 바꿔 뒀어.', 'nod'], ['smirk', '옮겼어. 그날의 네가 고생하겠네.']],
    failed: [['curious', '음, 그건 목록에 없는 것 같은데.']],
  },
  // 남은 일을 읽어 줄 때는 tasksAloud가 말을 만든다. 여기 있는 것은 남은 일이 없을 때다
  todo_list: {
    polite: [['happy', '없어요. 다 했네요.'], ['smirk', '하나도 없는데요? 저 몰래 다 했어요?']],
    close: [['happy', '없어. 다 했네.'], ['smirk', '하나도 없는데? 나 몰래 다 했어?']],
    failed: [['neutral', '어, 목록이 안 열리네.']],
  },
  focus_start: { polite: [['serious', '네, 시작할게요.']], close: [['serious', '응, 시작할게.']], failed: [['neutral', '어, 지금은 시작이 안 되네.']] },
  music_play: {
    polite: [['happy', '틀었어요.'], ['smirk', '틀었어요. 이 노래 괜찮죠?']],
    close: [['happy', '틀었어.'], ['smirk', '틀었어. 이 노래 괜찮지?']],
    failed: [['neutral', '어, 소리가 안 나오네. 음악 켜기 버튼을 눌러야 되나 봐.']],
  },
  music_stop: {
    polite: [['neutral', '네, 껐어요.'], ['neutral', '껐어요. 갑자기 조용하네요.']],
    close: [['neutral', '응, 껐어.'], ['neutral', '껐어. 갑자기 조용하네.']],
    failed: [['surprised', '어, 지금 아무것도 안 나오는데?']],
  },
  music_next: {
    polite: [['neutral', '넘겼어요. 이건 어때요?'], ['neutral', '네, 다음 곡 틀었어요.']],
    close: [['neutral', '넘겼어. 이건 어때?']],
    failed: [['neutral', '어, 안 넘어가네. 플레이리스트를 한번 봐야겠다.']],
  },
};

// 공유 목록을 보고 남은 일을 읽어 준다. 셋이 넘으면 앞의 셋만 말한다
export function tasksAloud(names: string[], level = 1, later = false): Line[] {
  const close = level >= 3;
  if (!names.length && later) return [['neutral', close ? '그날은 적어 둔 게 없어.' : '그날은 적어 둔 게 없어요.']];
  if (!names.length) return [COMMAND_LINES.todo_list[close ? 'close' : 'polite'][0]];
  const short = names.slice(0, 3).map((n) => (n.length > 18 ? `${n.slice(0, 17)}…` : n)).join(', ');
  const rest = names.length - 3;
  if (names.length === 1) return [['smirk', close ? `하나 남았어. ${short}.` : `하나 남았어요. ${short}.`, 'none', { look: 'tasks' }]];
  return [['neutral', `${short}${rest > 0 ? ` 말고도 ${rest}개 더` : ''}${close ? ' 남았어.' : ' 남았어요.'}`, 'none', { look: 'tasks' }]];
}

// 대학교의 하린. 만 22살, 일본의 한 대학에 유학 온 4학년이고 같은 세미나를 듣는 동기다. 쓰는 법은 story.ts와 같다.
// 처음부터 반말이다. 이야기는 level과 days를 "이상"으로만 적어, 놓쳐도 적힌 순서대로 나온다.
// 첫날 "여기 지정석"이라고 한 거짓말이 free-seat에서 풀린다. 그래서 free-seat보다 앞에서는 자리 얘기를 하지 않는다.
import type { Line, Scene, When } from './director.ts';
import { CHAT_CLOSE, CHAT_FALLBACK, SCENES, type ChatKind } from './story.ts';

// 회사와 똑같이 말해도 되는 장면은 그대로 가져온다
const same = (id: string, when?: When): Scene => {
  const scene = SCENES.find((s) => s.id === id);
  if (!scene) throw new Error(`없는 씬: ${id}`);
  return { ...scene, when: when ?? (({ level: _, ...rest }) => rest)(scene.when ?? {}) };
};
const dates = (month: string, from: number, to: number) => Array.from({ length: to - from + 1 }, (_, i) => `${month}-${String(from + i).padStart(2, '0')}`);

export const CAMPUS_SCENES: Scene[] = [
  // ---------- 이야기 ----------
  {
    id: 'first-hello', trigger: 'arrive', type: 'story',
    beats: [
      ['neutral', '세미나실 창가 자리. 옆에 누가 가방을 내려놓는다.', 'none', { who: 'me', shot: 'wide', cut: 'light' }],
      ['happy', '안녕, 나 서하린. 너도 이 세미나지? 우리 둘 다 4학년이네.', 'wave', { shot: 'seat', look: 'user' }],
      ['neutral', '여기 지정석이래. 그래서 나 이제 계속 네 옆이야.', 'none', { look: 'user' }],
      ['smirk', '집중할 땐 조용히 할게. 대신 쉴 땐 말 걸어도 되지?', 'none', { look: 'user', shot: 'close' }],
    ],
    choices: [
      { text: '지정석이 있었어?', emotion: 'smirk', reply: '응, 있어. 방금 들었잖아. 할 일에서 시간 고르고 시작하면, 끝날 때까지 조용히 할게.' },
      { text: '응, 편하게 말 걸어', emotion: 'surprised', reply: '오, 진짜지? 그럼 이따 쉴 때 말 걸게. 할 일에서 시간 고르고 시작하면 돼.', bonus: 2 },
    ],
  },
  {
    id: 'first-finish', trigger: 'complete', type: 'story',
    beats: [
      ['happy', '끝났다! 고생했어.', 'none', { look: 'user' }],
      ['proud', '나 진짜 조용히 했지? 말 걸고 싶은 거 세 번 참았어.', 'none', { shot: 'close' }],
    ],
    choices: [
      { text: '무슨 말 하려고 했는데?', emotion: 'flustered', reply: '어... 막상 물어보니까 기억이 안 나네. 배고프다는 말이었나.', bonus: 2 },
      { text: '진짜 조용하더라', emotion: 'happy', reply: '그치? 나 한다면 하는 사람이야. 이제 쉬는 시간이니까 말 많이 할게.' },
    ],
  },
  {
    id: 'note-intro', trigger: 'breakEnd', type: 'story', when: { offer: 'next' },
    beats: [
      ['smirk', '다음엔 몇 분 할지 내가 맞혀 볼까? 공책 귀퉁이에 적어서 접어 둘게.', 'none', { look: 'user' }],
      ['neutral', '끝나면 같이 펴 보자. 내가 틀리면 뭐라도 하나 살게.', 'none', { shot: 'desk' }],
    ],
    choices: [
      { text: '좋아, 적어 봐', emotion: 'happy', reply: '잠깐만, 보지 마. ...됐다. 이제 몇 분 할지 골라 봐.', note: { topic: 'next', pick: 'miss' } },
      { text: '다음에 할래', emotion: 'neutral', reply: '응, 그럼 다음에 하자. 생각나면 또 물어볼게.' },
    ],
  },
  {
    id: 'plant-professor', trigger: 'complete', type: 'story', when: { days: 2 },
    beats: [
      ['serious', '큰일 났다. 나 교수님 물 드리는 거 깜빡했어.', 'none', { look: 'window' }],
      ['neutral', '하린이 창가 화분에 꾸벅 인사하고 물을 준다.', 'none', { who: 'me', shot: 'window' }],
      ['smirk', '왜, 우리 교수님이야. 화분 이름.', 'none', { look: 'user', shot: 'seat' }],
    ],
    choices: [
      { text: '왜 하필 교수님이야?', emotion: 'laugh', reply: '며칠만 안 찾아가면 바로 티가 나거든. 그래서 맨날 눈치 봐.', bonus: 2 },
      { text: '교수님, 제 논문도 잘 부탁드려요', emotion: 'surprised', reply: '방금 고개 끄덕이셨어. ...와, 너 이런 장난도 받아 주는구나.', bonus: 3 },
    ],
  },
  {
    id: 'vending-machine', trigger: 'complete', type: 'story', when: { level: 2, days: 2 },
    beats: [
      ['neutral', '자판기에서 뭐 좀 뽑아 올게. 네 것도 사 올까?', 'none', { look: 'user' }],
      ['neutral', '잠시 뒤, 하린이 똑같은 캔 두 개를 들고 왔다.', 'none', { who: 'me', shot: 'desk' }],
      ['flustered', '...버튼 잘못 눌렀어. 둘 다 단팥죽이야.', 'none', { before: 0.6, look: 'away', shot: 'close' }],
    ],
    choices: [
      { text: '나 단팥죽 좋아해', emotion: 'happy', reply: '진짜? 다행이다. 사실 난 못 먹거든. 내 것도 마실래?', bonus: 3 },
      { text: '일부러 그런 거지?', emotion: 'laugh', reply: '들켰네. 네 표정 보고 싶었어. 자, 진짜 네 건 이거야.', bonus: 2 },
    ],
  },
  {
    // 낙서는 last-page에서 다시 나온다
    id: 'margin-note', trigger: 'complete', type: 'story', when: { level: 2, days: 3 },
    beats: [
      ['neutral', '지난주 필기 보여 줄까? 나 글씨 예뻐.', 'none', { look: 'user' }],
      ['curious', '공책 귀퉁이에 작게 적혀 있다. "옆자리, 생각보다 성실함."', 'none', { who: 'me', shot: 'desk', cut: 'cut' }],
      ['flustered', '아, 거긴 보지 마. 필기만 봐, 필기만.', 'none', { before: 0.6, look: 'user', shot: 'close', cut: 'cut' }],
    ],
    choices: [
      { text: '나 관찰당하고 있었네', emotion: 'flustered', reply: '관찰은 무슨. 옆에 있으니까 그냥 보이는 거야. ...생각보다는 뺄게.', bonus: 3 },
      { text: '다른 낙서도 보여 줘', emotion: 'pout', reply: '안 돼. 뒤로 갈수록 이상한 거 많단 말이야.', bonus: 2 },
    ],
  },
  {
    id: 'thesis-title', trigger: 'complete', type: 'story', when: { level: 2, days: 4 },
    beats: [
      ['sleepy', '졸업 논문 제목을 아직도 못 정했어. 나 졸업할 수 있을까?', 'none', { look: 'window' }],
      ['smirk', '"옆자리 사람이 집중에 미치는 영향." 이건 어때?', 'none', { look: 'user', shot: 'close' }],
    ],
    choices: [
      { text: '그래서 결론이 뭔데?', emotion: 'smirk', reply: '아직 연구 중이야. 실험 대상이 협조를 잘 안 해 줘.', bonus: 2 },
      { text: '그거 내 얘기잖아', emotion: 'flustered', reply: '그냥 흔한 옆자리 얘기야. ...조사한 사람이 너 한 명이긴 한데.', bonus: 3 },
    ],
  },
  {
    // 첫날의 거짓말이 풀린다
    id: 'free-seat', trigger: 'complete', type: 'story', when: { level: 3, days: 5 },
    beats: [
      ['surprised', '문에 안내문이 붙었다. "좌석은 자유롭게 이용하세요."', 'none', { who: 'me', shot: 'wide', cut: 'fade' }],
      ['flustered', '...봤어? 저거.', 'none', { before: 0.8, look: 'away', shot: 'seat' }],
      ['shy', '맞아, 지정석 같은 거 없어. 그냥 내가 여기 앉고 싶어서 그랬어.', 'none', { look: 'user', shot: 'close' }],
    ],
    choices: [
      { text: '왜 여기였는데?', emotion: 'flustered', reply: '창가라서. 햇빛도 잘 들고, 그리고... 창가라서.', bonus: 4 },
      { text: '그럼 이제 진짜 지정석 하자', emotion: 'touched', reply: '...진짜? 그럼 나 이름표 붙인다. 나중에 딴말하기 없기.', bonus: 4 },
    ],
  },
  {
    id: 'two-seats', trigger: 'complete', type: 'story', when: { level: 3, days: 6 },
    beats: [
      ['neutral', '나 어제 도서관 갔는데, 습관처럼 자리를 두 개 맡았어.', 'none', { look: 'window' }],
      ['neutral', '아무렇지 않게 말하면서 펜 뚜껑만 열었다 닫는다.', 'none', { who: 'me', shot: 'desk' }],
      ['shy', '앉고 나서 알았어. 너 안 오는 날인 거.', 'none', { look: 'away', shot: 'close' }],
    ],
    choices: [
      { text: '다음엔 나도 불러', emotion: 'happy', reply: '진짜 부른다? 그럼 창가로 두 자리 맡아 둘게.', bonus: 4 },
      { text: '가방이라도 앉히지', emotion: 'laugh', reply: '앉혔어. 근데 걔는 말을 걸어도 대답을 안 하더라.', bonus: 3 },
    ],
  },
  {
    id: 'no-laugh', trigger: 'complete', type: 'story', when: { level: 3, days: 7 },
    beats: [
      ['smirk', '내기 하나 하자. 지금부터 나 웃기면 네가 이기는 거야.', 'none', { look: 'user' }],
      ['proud', '나 절대 안 웃어. 시작.', 'none', { look: 'user', shot: 'close', after: 0.6 }],
    ],
    choices: [
      { text: '(말없이 쳐다본다)', emotion: 'laugh', reply: '아, 그건 반칙이지! 그렇게 가만히 보면 어떡해.', bonus: 4 },
      { text: '서하린 교수님', emotion: 'laugh', reply: '푸흡. ...아니야, 방금 건 기침이야. 기침이라고.', bonus: 3 },
    ],
  },
  {
    id: 'vacation', trigger: 'complete', type: 'story', when: { level: 3, days: 8 },
    beats: [
      ['neutral', '너는 방학 때 한국 갈 거야? 난 이번엔 안 가려고.', 'none', { look: 'user' }],
      ['smirk', '논문도 써야 되고, 교수님 물도 드려야 되니까. 화분 말이야.', 'none', { look: 'window', shot: 'close' }],
    ],
    choices: [
      { text: '나도 안 갈 것 같아', emotion: 'happy', reply: '오, 진짜? 그럼 방학에도 여기서 보자. 자판기 음료수는 내가 살게.', bonus: 3 },
      { text: '가면 뭐 사다 줄까?', emotion: 'shy', reply: '과자. 매운 걸로. ...그리고 잘 갔다 왔다고 말해 주기.', bonus: 4 },
    ],
  },
  {
    id: 'last-semester', trigger: 'complete', type: 'story', when: { level: 4, days: 9 },
    beats: [
      ['neutral', '졸업하면 이 자리도 끝이네.', 'none', { before: 0.8, look: 'window', shot: 'wide', cut: 'fade' }],
      ['neutral', '농담할 때보다 목소리가 조금 작다.', 'none', { who: 'me', look: 'window', shot: 'profile' }],
      ['shy', '아쉽다고, 자리가. ...자리 얘기 맞아.', 'none', { look: 'away', shot: 'close' }],
    ],
    choices: [
      { text: '졸업해도 옆에 앉으면 되지', emotion: 'flustered', reply: '...넌 그런 말을 어떻게 그렇게 쉽게 해? 나 잠깐 창문 좀 볼게.', bonus: 5 },
      { text: '나도 아쉬워', emotion: 'touched', reply: '그치? 나만 그런 거 아니지? ...다행이다.', bonus: 5 },
    ],
  },
  {
    id: 'last-page', trigger: 'complete', type: 'story', when: { level: 4, days: 11 },
    beats: [
      ['proud', '공책 낙서, 마지막 장만 보여 줄게. 특별히.', 'none', { look: 'user' }],
      ['shy', '귀퉁이에 적혀 있다. "옆자리가 웃으면 나도 웃게 됨."', 'none', { who: 'me', shot: 'desk' }],
      ['shy', '...논문보다 이걸 더 열심히 썼어. 큰일이지?', 'none', { before: 0.8, look: 'away', shot: 'eyes' }],
    ],
    choices: [
      { text: '그걸로 졸업하자', emotion: 'laugh', reply: '그럼 발표할 때 너도 와야 돼. 증거 자료로.', bonus: 5 },
      { text: '나도 너 보면 웃는데', emotion: 'flustered', reply: '...그 말 적어 놔도 돼? 아니다, 안 적어도 기억할 것 같아.', bonus: 5 },
    ],
  },
  {
    id: 'held-back', trigger: 'complete', type: 'story', when: { level: 4, days: 13 },
    beats: [
      ['smirk', '나 거짓말한 거 하나 더 고백할게.', 'none', { look: 'user' }],
      ['neutral', '조용히 하는 거 쉽다고 했잖아. 그거 거짓말이야.', 'none', { look: 'user', shot: 'close' }],
      ['shy', '너 집중할 때마다 할 말이 생겨. 매번 참는 거야.', 'none', { before: 0.8, look: 'away' }],
    ],
    choices: [
      { text: '지금 하나만 말해 봐', emotion: 'shy', reply: '음... 내일도 여기서 보자. 이게 제일 많이 참은 말이야.', bonus: 5 },
      { text: '몇 개나 참았는데?', emotion: 'laugh', reply: '셀 수 있었으면 그걸로 논문 썼지.', bonus: 4 },
    ],
  },
  {
    id: 'first-period', trigger: 'arrive', type: 'story', when: { days: 2, time: 'morning' },
    beats: [
      ['sleepy', '나 아직 안 깼어. 지금 눈만 뜨고 있는 거야.', 'none', { look: 'user' }],
      ['shy', '...그래도 왔어. 칭찬해 줘.', 'none', { before: 0.8, look: 'user', shot: 'close' }],
    ],
    choices: [
      { text: '잘했어, 대단해', emotion: 'happy', reply: '오, 방금 잠 좀 깼다. 한 번만 더 해 줘.', bonus: 3 },
      { text: '커피부터 마셔', emotion: 'sleepy', reply: '응... 네 말 들을게. 자판기까지 갈 수 있을지 모르겠지만.', bonus: 2 },
    ],
  },
  {
    id: 'empty-floor', trigger: 'complete', type: 'story', when: { level: 2, time: 'night' },
    beats: [
      ['sleepy', '이 층에 우리만 남았나 봐. 복도 불 다 꺼졌어.', 'none', { shot: 'wide', cut: 'fade' }],
      ['smirk', '너 혼자 있으면 무서울까 봐 나도 남아 있는 거야.', 'none', { look: 'user', shot: 'seat' }],
    ],
    choices: [
      { text: '네가 무서운 거 아니야?', emotion: 'pout', reply: '아니거든. ...근데 나갈 땐 같이 나가자.', bonus: 3 },
      { text: '같이 있어 줘서 고마워', emotion: 'shy', reply: '갑자기 그렇게 말하면 민망하잖아. ...나도 혼자 있는 것보단 좋아.', bonus: 2 },
    ],
  },
  {
    id: 'total-60', trigger: 'complete', type: 'story', when: { level: 2, total: 60, days: 3 },
    beats: [['surprised', '우리 같이 공부한 거 다 합치면 한 시간은 되겠다.', 'none', { look: 'user' }], ['proud', '이 정도면 내가 옆에 있는 게 도움 되는 거 아니야?', 'none', { shot: 'close' }]],
    choices: [
      { text: '응, 도움 돼', emotion: 'shy', reply: '어... 아니라고 할 줄 알았는데. 사탕 먹을래? 딸기맛 하나 남았어.', bonus: 2 },
      { text: '내가 잘한 건데', emotion: 'laugh', reply: '와, 너무하네. 사탕 하나 주려고 했는데 그냥 내가 먹을게.' },
    ],
  },

  // ---------- 쪽지와 약속 ----------
  same('reveal-won-3', { result: 'won' }),
  same('reveal-lost-3', { result: 'lost' }),
  {
    id: 'promise-coffee', trigger: ['complete', 'arrive'], type: 'note', when: { promise: 'coffee' },
    beats: [['happy', '자, 음료수. 지난번 쪽지 내가 틀렸잖아.', 'none', { look: 'user' }], ['neutral', '자판기 앞에서 한참 고민하다가 제일 무난한 걸로 뽑았어.']],
    choices: [
      { text: '고마워, 잘 마실게', emotion: 'happy', reply: '다행이다. 안 좋아하면 어쩌나 했어.', bonus: 2 },
      { text: '네 건?', emotion: 'flustered', reply: '아, 내 거... 깜빡했다. 네 거 고르다가 그냥 왔나 봐.', bonus: 3 },
    ],
  },
  {
    id: 'promise-lunch', trigger: ['complete', 'arrive'], type: 'note', when: { promise: 'lunch' },
    beats: [['happy', '지난번 쪽지 내가 틀렸잖아. 오늘 학식은 내가 살게.', 'none', { look: 'user' }], ['neutral', '메뉴는 네가 골라. 카레만 빼고. 나 어제 먹었어.']],
    choices: [
      { text: '그럼 카레', emotion: 'laugh', reply: '아, 일부러 그러지? 알았어. 대신 난 돈가스 올려서 먹을 거야.', bonus: 2 },
      { text: '너 먹고 싶은 걸로 가자', emotion: 'shy', reply: '네가 고르라니까. ...그럼 우동. 사실 아까부터 먹고 싶었어.', bonus: 3 },
    ],
  },
  {
    id: 'promise-truth', trigger: ['complete', 'arrive'], type: 'note', when: { promise: 'truth' },
    beats: [['neutral', '지난번 쪽지 내가 틀렸잖아. 궁금한 거 하나 물어봐. 솔직하게 대답할게.', 'none', { look: 'user' }], ['shy', '...너무 어려운 건 말고.', 'none', { look: 'away', shot: 'close' }]],
    choices: [
      { text: '공부하다가 나 쳐다본 적 있어?', emotion: 'flustered', reply: '있어. 가끔. ...아니, 자주. 됐지? 질문 끝.', bonus: 4 },
      { text: '나 처음 봤을 때 어땠어?', emotion: 'happy', reply: '말 걸기 어려운 애면 어떡하나 했지. 근데 첫날부터 내가 계속 떠들고 있더라.', bonus: 4 },
    ],
  },
  same('promise-wish'),

  // ---------- 그날, 그 순간에만 ----------
  {
    id: 'sakura', trigger: ['arrive', 'complete'], type: 'special', repeat: 'once', when: { date: dates('04', 1, 10) },
    beats: [['happy', '벚꽃 피었더라. 정문 쪽이 제일 예뻐.', 'none', { look: 'window' }], ['smirk', '오늘 거 끝내면 보러 갈래? 멀리서 봐도 되고.', 'none', { look: 'user' }]],
    choices: [
      { text: '좋아, 같이 가자', emotion: 'happy', reply: '그럼 빨리 끝내자. 꽃은 안 기다려 주니까.', bonus: 3 },
      { text: '사진 찍어 줄게', emotion: 'flustered', reply: '나를? 꽃을 찍어야지. ...옆모습으로 부탁해.', bonus: 3 },
    ],
  },
  { id: 'rainy-season', trigger: ['arrive', 'complete'], type: 'special', repeat: 'once', when: { date: dates('06', 15, 30) }, variants: [['pout', '장마라더니 빨래가 이틀째 안 말라. 양말이 하나 남았어.']] },
  { id: 'cicada', trigger: ['arrive', 'complete'], type: 'special', repeat: 'once', when: { date: dates('08', 1, 20) }, variants: [['sleepy', '매미 진짜 크게 운다. 쟤네는 쉬는 시간도 없나 봐.', 'none', { look: 'window' }]] },
  {
    id: 'festival', trigger: ['arrive', 'complete'], type: 'special', repeat: 'once', when: { date: dates('11', 1, 5) },
    beats: [['happy', '지금 학교 축제 기간이래. 야키소바 냄새 여기까지 나.', 'none', { look: 'window' }], ['smirk', '한 번 집중하고 하나 사 먹자. 그럼 덜 찔리잖아.', 'none', { look: 'user' }]],
    choices: [
      { text: '반반 나눠 먹자', emotion: 'happy', reply: '좋아. 근데 반은 내가 나눌게. 네가 하면 나 조금 줄 것 같아.', bonus: 3 },
      { text: '집중 두 번 하고', emotion: 'laugh', reply: '와, 엄격하다. 알았어, 두 번. 대신 두 개 먹는다.', bonus: 2 },
    ],
  },
  same('christmas-3'),
  same('new-year-3'),
  {
    id: 'pocky', trigger: ['arrive', 'complete'], type: 'special', when: { date: '11-11' },
    beats: [['smirk', '오늘 빼빼로 데이잖아. 여기선 다른 이름이지만. 자, 하나 먹어.'], ['flustered', '편의점 갔는데 앞에 쌓여 있어서 산 거야. 진짜로.', 'none', { look: 'away' }]],
    choices: [
      { text: '내 생각 나서 샀구나', emotion: 'shy', reply: '...그런 걸 뭘 또 물어봐. 얼른 먹어.', bonus: 3 },
      { text: '같이 먹자', emotion: 'happy', reply: '좋아. 사실 나도 먹고 싶었어.', bonus: 3 },
    ],
  },
  same('comeback-3'),
  same('fourth-today'),
  same('long-focus'),
  same('friday-evening'),
  same('remember-3'),
  same('leftover-3'),
  same('offer-first-3'),
  same('offer-next-3'),

  // ---------- 평소 ----------
  {
    id: 'arrive-morning', trigger: 'arrive', type: 'ambient', when: { time: 'morning' }, ai: 'arrive',
    variants: [['sleepy', '좋은 아침. 나 1교시는 진짜 안 맞는 것 같아.'], ['happy', '왔어? 일찍 왔네.', 'wave']],
  },
  {
    id: 'arrive-night', trigger: 'arrive', type: 'ambient', when: { time: 'night' }, ai: 'arrive',
    variants: [['surprised', '어, 이 시간에 왔어? 나만 있는 줄 알았는데.'], ['sleepy', '왔어? 늦었으니까 오늘은 조금만 하자.']],
  },
  {
    id: 'arrive', trigger: 'arrive', type: 'ambient', ai: 'arrive',
    variants: [['happy', '왔어? 나도 방금 앉았어.', 'wave'], ['smirk', '어, 왔다. 안 그래도 심심했는데.'], ['neutral', '왔어? 오늘은 뭐부터 할 거야?']],
  },
  { id: 'start', trigger: 'start', type: 'ambient', variants: [['happy', '응, 파이팅. 끝나면 말 걸게.'], ['neutral', '그래, 나도 논문 좀 쓸게.'], ['smirk', '나 안 떠들게. 진짜로.'], ['serious', '좋아, 시작. 이따 봐.']] },
  {
    id: 'complete', trigger: 'complete', type: 'ambient', ai: 'complete',
    variants: [['happy', '끝! 고생했어.'], ['laugh', '나 중간에 너 한 번 쳐다봤는데 몰랐지?'], ['smirk', '너 집중하는 동안 나 두 줄 썼어. 많이 쓴 거야.'], ['neutral', '수고했어. 자판기 갈 건데 같이 갈래?']],
  },
  same('quit-3'),
  { id: 'break-end', trigger: 'breakEnd', type: 'ambient', variants: [['neutral', '쉬는 시간 끝났다. 한 번 더 할래?'], ['sleepy', '벌써 끝났어? 쉬는 시간은 왜 이렇게 짧지.'], ['pout', '아, 더 놀고 싶은데. 공부해야겠지?']] },
  {
    id: 'silence', trigger: 'silence', type: 'ambient', ai: 'quiet',
    variants: [['smirk', '무슨 생각 해? 난 저녁 뭐 먹을지 생각 중이었는데.'], ['neutral', '이렇게 아무 말 안 하고 있어도 편하네.', 'none', { look: 'window' }], ['surprised', '아, 교수님 물 줘야 되는데. ...내 화분 이름 말이야.', 'none', { look: 'window' }]],
  },
  same('focus-touch-3'),
  same('back-3'),
  { id: 'headpat-1', trigger: 'headpat', type: 'ambient', when: { onlyLevel: 1 }, variants: [['surprised', '어? 너 지금 내 머리 만졌어?'], ['pout', '아, 머리 망가져. 아침에 얼마나 열심히 한 건데.']] },
  { id: 'headpat-2', trigger: 'headpat', type: 'ambient', when: { onlyLevel: 2 }, variants: [['pout', '나 지금 칭찬받은 거야, 놀림받은 거야?'], ['smirk', '나 강아지 아니거든.']] },
  same('headpat-3'),
  same('headpat-4'),
  { id: 'headpat-more-1', trigger: 'headpatMore', type: 'ambient', when: { onlyLevel: 1 }, variants: [['flustered', '저기... 언제까지 할 거야?'], ['huffy', '그만! 머리 다 헝클어졌잖아.']] },
  { id: 'headpat-more-2', trigger: 'headpatMore', type: 'ambient', when: { onlyLevel: 2 }, variants: [['shy', '...생각보다 나쁘진 않네. 딱 오늘만이야.'], ['flustered', '아직도 해? 누가 보면 어쩌려고.']] },
  same('headpat-more-3'),
  same('headpat-more-4'),
  same('poke-3', { onlyLevel: [1, 2, 3] }),
  same('poke-4'),
  { id: 'cheek-1', trigger: 'cheek', type: 'ambient', when: { onlyLevel: [1, 2] }, variants: [['huffy', '앗, 지금 내 볼 찔렀어? 너 손가락 압수야.'], ['flustered', '뭐, 뭐 하는 거야. 사람들 보잖아.']] },
  same('cheek-3'),
  same('cheek-4'),
  same('cheek-mad-3', { onlyLevel: [1, 2, 3, 4] }),
  same('refuse-3', { onlyLevel: [1, 2, 3, 4] }),
];

// AI 없이 채팅에 답하는 대사. 다른 것만 적는다
export const CAMPUS_CHAT: Record<ChatKind, Line[]> = {
  ...CHAT_CLOSE,
  crisis: CHAT_FALLBACK.crisis.map(([emotion]): Line => [emotion, '이건 장난 안 칠게. 혼자 있지 말고 지금 가까운 사람이나 자살예방상담전화 109에 꼭 연락해. 24시간 받아.']),
  who: [['smirk', '서하린, 스물둘, 4학년. 다 알면서 왜 물어봐.']],
  start: [['happy', '좋아. 시작 버튼 누르면 나도 조용히 공부할게.']],
  praise: [['shy', '아, 왜 그래, 갑자기. ...고마워.'], ['touched', '...방금 그 말, 공책에 적어 놔도 돼?'], ['flustered', '나? 놀리는 거 아니지? 그럼 고맙고.']],
  like: [['flustered', '어... 갑자기 그러면 나 할 말이 없잖아.'], ['shy', '잠깐만. 그런 말은 좀 천천히 해.']],
  fool: [['pout', '나 바보 아니거든. 쪽지는 좀 자주 틀리지만.'], ['proud', '나 4학년까지 무사히 올라왔거든? 바보였으면 벌써 들켰지.']],
  quiet: [['neutral', '응, 조용히 있을게.', 'nod'], ['neutral', '알겠어. 나도 논문 쓰고 있을게.', 'nod']],
  bye: [['happy', '응, 들어가. 오늘 고생했어.', 'wave'], ['neutral', '조심히 가. 다음에 봐.', 'wave']],
  doing: [['smirk', '나? 공부하는 척하고 있었어.'], ['neutral', '논문 쓰고 있었어. 제목만 세 시간째야.']],
  meal: [['happy', '아, 나도 배고파. 오늘 학식 뭐였지?'], ['smirk', '먹는 얘기 하니까 나도 배고프네.']],
};

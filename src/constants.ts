// 화면과 흐름에서 쓰는 시간과 문구를 한곳에 모은다. 움직임의 길이는 style.css의 변수에 있다.
export const TIME = {
  backSoon: 30 * 60_000, // 이보다 빨리 돌아오면 새로 인사하지 않는다
  nudge: 45_000, // 휴식 중 이만큼 조용하면 하린이 먼저 말을 건다
  settle: 1400, // 이야기 하나가 끝나고 다음 이야기까지
  touchGap: 1500,
  teasing: 15_000, // 이 안에 볼을 거듭 찌르면 점점 발끈한다
  noTouch: 60_000, // 싫다고 한 뒤에는 이만큼 어떤 손길도 받지 않는다
  quitArmed: 4000, // '그만하기'를 한 번 더 눌러야 하는 시간
  typing: 4000, // 모니터에서 이만큼 손을 멈춰야 이야기가 시작된다
  awake: 2800, // 집중 중 마우스가 멈춘 뒤 버튼이 사라지기까지
  lookBack: 700, // 모니터에서 하린 쪽으로 고개를 돌리는 동안 이야기를 기다린다
};
export const NUDGES = 1; // 휴식마다
export const LENGTH = { minutes: ['집중 시간', 120], breakMinutes: ['휴식 시간', 30] } as const; // 이름, 가장 긴 시간(분)

export const VIEW_TODAY = { morning: '아침 햇살', day: '밝은 한낮', sunset: '노을', night: '불 켜진 밤 도시' };
export const STARTERS = {
  polite: ['지금 뭐 해요?', '오늘 뭐 남았어요?', '음악 틀어 줘요'],
  close: ['지금 뭐 해?', '오늘 뭐 남았어?', '음악 틀어 줘'],
};

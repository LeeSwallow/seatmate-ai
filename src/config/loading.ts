// 로딩 화면의 글과 시간. weight는 실제로 잰 시간의 비율이라, 막대가 한곳에 오래 멈추지 않는다.
export const STEPS = {
  records: { label: '기록', weight: 3 },
  engine: { label: '3D 엔진', weight: 8 },
  room: { label: '방과 소품', weight: 12 },
  character: { label: '하린', weight: 40 },
  motions: { label: '동작', weight: 4 },
  furniture: { label: '가구', weight: 3 },
  shaders: { label: '빛과 그림자', weight: 33 },
} as const;
export type StepId = keyof typeof STEPS;

export const LOADING = {
  slow: 12_000, // 이보다 오래 걸리면 안내를 바꾼다
  claim: 4000, // 다른 탭이 쓰고 있는지 기다려 보는 시간(밀리초)
};
export const MOVING = 'companion-moving'; // 장소를 옮기는 동안 새 장소의 이름을 적어 두는 자리

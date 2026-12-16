import type { Moment } from '../moments.ts';

// 앱 안에서 오가는 소식
export type AppEvents = {
  change: void; // 기록이나 상태가 바뀌었다. 화면을 다시 그린다
  cutIn: void; // 하던 말을 멈춰야 한다
  focusStart: void;
  focusQuit: void;
  focusDone: { minutes: number; taskId: string | null };
  breakEnd: void;
  levelUp: void;
  moments: Moment[]; // 새로 모은 순간
  checked: void; // 사용자가 할 일을 직접 체크했다
  back: void; // 모니터를 보다가 하린 쪽으로 돌아왔다
  answered: void; // 하린이 준비된 대답을 마쳤다
  crisis: void; // 도움받을 곳을 보여 줘야 한다
};

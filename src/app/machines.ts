// 앱의 흐름을 적은 표. 여기만 읽으면 무엇이 언제 바뀌는지 알 수 있다.
// 상태가 바뀔 때 할 일은 각 모듈이 onChange에서 한다. 그래서 디버그 패널로 옮겨도 똑같이 움직인다.
import { Machine, type Table } from '../core/machine.ts';
import { TIME } from '../constants.ts';

export type SessionState = 'idle' | 'focus' | 'quitting' | 'wrapup' | 'rest';
export type SessionEvent = 'START' | 'ARM' | 'QUIT' | 'DONE' | 'SETTLED' | 'END';
const SESSION: Table<SessionState, SessionEvent> = {
  idle: { label: '시작 전', on: { START: 'focus' } },
  focus: { label: '집중', on: { ARM: 'quitting', DONE: 'wrapup' } },
  quitting: { label: '종료 확인', on: { QUIT: 'idle', DONE: 'wrapup' }, after: { time: TIME.quitArmed / 1000, to: 'focus' } },
  wrapup: { label: '끝난 뒤 이야기', on: { START: 'focus', SETTLED: 'rest', END: 'idle' } }, // 휴식 시간은 이미 흐른다
  rest: { label: '휴식', on: { START: 'focus', END: 'idle' } },
};
export const sessionMachine = (initial: SessionState) => new Machine('session', '집중과 휴식', initial, SESSION);

export type ViewState = 'seat' | 'monitor' | 'bare';
const VIEW: Table<ViewState, 'LOOK' | 'BACK' | 'HIDE' | 'SHOW'> = {
  seat: { label: '옆자리', on: { LOOK: 'monitor', HIDE: 'bare' } },
  monitor: { label: '내 모니터', on: { BACK: 'seat' } },
  bare: { label: '전체 화면', on: { SHOW: 'seat' } },
};
export const viewMachine = () => new Machine('view', '보는 곳', 'seat', VIEW);

export type TalkState = 'quiet' | 'thinking' | 'speaking' | 'waiting' | 'choosing';
const TALK: Table<TalkState, 'THINK' | 'SPEAK' | 'SAID' | 'ASK' | 'PICK' | 'CLOSE'> = {
  quiet: { label: '조용함', on: { THINK: 'thinking', SPEAK: 'speaking', ASK: 'choosing' } },
  thinking: { label: '생각 중', on: { SPEAK: 'speaking', CLOSE: 'quiet' } },
  speaking: { label: '말하는 중', on: { SAID: 'waiting', SPEAK: 'speaking', THINK: 'thinking', CLOSE: 'quiet' } },
  waiting: { label: '넘기기 기다림', on: { SPEAK: 'speaking', THINK: 'thinking', ASK: 'choosing', CLOSE: 'quiet' } },
  choosing: { label: '대답 고르는 중', on: { PICK: 'waiting', SPEAK: 'speaking', THINK: 'thinking', CLOSE: 'quiet' } },
};
export const talkMachine = () => new Machine('talk', '대화창', 'quiet', TALK);

export type FlowState = 'free' | 'scene' | 'reply';
const FLOW: Table<FlowState, 'SCENE' | 'REPLY' | 'FREE'> = {
  free: { label: '말 걸 수 있음', on: { SCENE: 'scene', REPLY: 'reply' } },
  scene: { label: '이야기 중', on: { FREE: 'free', REPLY: 'reply', SCENE: 'scene' } },
  reply: { label: '대답 준비 중', on: { FREE: 'free', SCENE: 'scene', REPLY: 'reply' } },
};
export const flowMachine = () => new Machine('flow', '진행', 'free', FLOW);

export type MicState = 'off' | 'ready' | 'listening';
const MIC: Table<MicState, 'OPEN' | 'HEAR' | 'HEARD' | 'CLOSE'> = {
  off: { label: '꺼짐', on: { OPEN: 'ready' } },
  ready: { label: '하린의 말이 끝나길 기다림', on: { HEAR: 'listening', CLOSE: 'off' } },
  listening: { label: '듣는 중', on: { HEARD: 'ready', CLOSE: 'off' } },
};
export const micMachine = () => new Machine('mic', '음성 대화', 'off', MIC);

export type VoiceState = 'off' | 'loading' | 'ready' | 'speaking';
const VOICE: Table<VoiceState, 'OPEN' | 'READY' | 'SPEAK' | 'SAID' | 'CLOSE'> = {
  off: { label: '꺼짐', on: { OPEN: 'loading' } },
  loading: { label: '불러오는 중', on: { READY: 'ready', CLOSE: 'off' } },
  ready: { label: '말할 수 있음', on: { SPEAK: 'speaking', CLOSE: 'off' } },
  speaking: { label: '말하는 중', on: { SAID: 'ready', SPEAK: 'speaking', CLOSE: 'off' } },
};
export const voiceMachine = () => new Machine('voice', '하린 목소리', 'off', VOICE);

const CONTROLS: Table<'awake' | 'asleep', 'WAKE' | 'SLEEP'> = {
  awake: { label: '보임', after: { time: TIME.awake / 1000, to: 'asleep' } },
  asleep: { label: '숨음', on: { WAKE: 'awake' } },
};
export const controlsMachine = () => new Machine('controls', '집중 중 버튼', 'asleep', CONTROLS);

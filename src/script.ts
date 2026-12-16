// 곳마다 다른 대본을 고르는 창구. 회사는 story.ts, 대학교는 campus.ts에 있다.
import type { Place } from '../shared/place.ts';
import { CAMPUS_CHAT, CAMPUS_SCENES } from './campus.ts';
import type { Line, Scene } from './director.ts';
import { CHAT_FALLBACK, SCENES, fallbackFor, kindOf } from './story.ts';

export const scenesAt = (place: Place): Scene[] => (place === 'campus' ? CAMPUS_SCENES : SCENES);
export const crisisAt = (place: Place): Line[] => (place === 'campus' ? CAMPUS_CHAT.crisis : CHAT_FALLBACK.crisis);
// AI 없이 하는 대답
export const replyAt = (place: Place, text: string, level: number): Line[] => (place === 'campus' ? CAMPUS_CHAT[kindOf(text)] : fallbackFor(text, level));

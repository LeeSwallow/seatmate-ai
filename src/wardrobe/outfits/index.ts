// 하린의 옷장. 옷을 늘리려면 이 폴더에 파일을 만들고 아래에 한 줄 넣는다. 설정 화면에는 저절로 나타난다.
// 하린은 성인이다. 교복처럼 보이는 옷(리본이나 넥타이를 맨 재킷, 세일러, 주름치마)은 넣지 않는다.
import type { Look } from '../paint.ts';
import { campus } from './campus.ts';
import { office } from './office.ts';

export const OUTFITS = {
  cardigan: { label: '카디건', look: null }, // 모델이 처음 입고 있던 옷이라 그리지 않는다
  office: { label: '오피스룩', look: office },
  campus: { label: '대학생룩', look: campus },
} satisfies Record<string, { label: string; look: Look | null }>;
export type Outfit = keyof typeof OUTFITS;

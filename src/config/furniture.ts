// 받아 온 가구를 어디에 어떤 색으로 놓는가. 모델은 scripts/pack-furniture.py로 만든 public/furniture.glb에 있다.
// at은 방 기준 자리이고 turn은 돌린 각도다. 앞은 +z(방 안쪽)다.
import type { Place } from '../../shared/place.ts';

export type ModelName = 'dresser' | 'table' | 'shelf' | 'rug' | 'frame' | 'frameSmall' | 'picture';
export type Extra = 'plant' | 'books'; // 가구 위에 올리는 물건. 가구와 함께 나타난다
type Spot = { at: [x: number, y: number, z: number]; turn?: number; scale?: number | [x: number, y: number, z: number] };
export type Piece = Spot & ({ model: ModelName; body: string; top?: string; shade?: [width: number, depth: number] } | { extra: Extra });

const WHITE = '#f3f1ed';
const WOOD = '#dcc3a3';
const FRAME = '#c9a97f';
const EAST = -Math.PI / 2; // 오른쪽 벽에 등을 댄다
const WALL = 3.835; // 오른쪽 벽의 표면

const OFFICE: Piece[] = [
  { model: 'rug', at: [0.15, 0, 0.45], scale: [0.98, 0.2, 0.86], body: '#c3cbd8' },
  // 화분 왼쪽, 창 아래
  { model: 'dresser', at: [-2.32, 0, -1.29], scale: 0.72, body: WHITE, top: WOOD, shade: [0.9, 0.42] },
  { model: 'frame', at: [-2.12, 0.822, -1.3], turn: 0.2, body: FRAME },
  { extra: 'books', at: [-2.5, 0.822, -1.27], turn: 1.2 },
  // 창턱
  { model: 'frameSmall', at: [0.4, 0.965, -1.46], turn: 0.12, body: FRAME },
  // 오른쪽 벽
  { model: 'shelf', at: [WALL, 1.06, -0.2], turn: EAST, scale: 0.8, body: FRAME, top: WOOD },
  { extra: 'plant', at: [WALL - 0.1, 1.07, 0.05], scale: 0.8 },
  { model: 'picture', at: [WALL - 0.07, 1.064, -0.36], turn: EAST, body: FRAME },
  { model: 'table', at: [WALL - 0.25, 0, 2.95], turn: EAST, scale: 0.9, body: WHITE, top: WOOD, shade: [0.5, 0.62] },
  { extra: 'plant', at: [WALL - 0.25, 0.732, 2.85] },
];

// 비어 있는 곳에서는 파일을 받지 않는다. 세미나실의 물건은 stage/classroom.ts에서 만든다
export const FURNITURE: Record<Place, Piece[]> = { office: OFFICE, campus: [] };

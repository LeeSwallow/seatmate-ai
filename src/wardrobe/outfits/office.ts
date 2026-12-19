// 오피스룩: 회색 재킷, 하늘색 블라우스, 무릎까지 오는 치마
import { NONE, cloth, isCollar, isSleeve, line, mix, onBody, rgb, under, type Inner, type Look } from '../paint.ts';

const JACKET = rgb('#6d7690');
const SEAM = rgb('#4a5269');
const blouse: Inner = {
  neck: (p) => (p.front ? 1.25 + p.side * 0.9 : 1.335), // 얕은 V자 목선
  paint(p) {
    const edge = p.front ? line(blouse.neck(p) - p.y - 0.012, 0.0011) * 0.6 : 0;
    const middle = p.front ? Math.max(line(p.x - 0.011, 0.0008) * 0.5, [1.25, 1.195, 1.14, 1.085, 1.03].some((at) => Math.hypot(p.x, p.y - at) < 0.0042) ? 0.7 : 0) : 0;
    return cloth(mix(rgb('#b9d0ea'), rgb('#6f8fb8'), Math.max(edge, middle)), 1 - 0.04 * Math.max(0, Math.sin(p.x * 95 + p.y * 14)));
  },
};
export const office: Look = {
  top(p) {
    if (isCollar(p)) return NONE;
    if (isSleeve(p)) {
      if (p.side > 0.553) return NONE;
      const button = p.front ? 0 : [0.527, 0.538].some((at) => Math.hypot(p.side - at, p.z - 0.012) < 0.0035) ? 1 : 0;
      return cloth(mix(JACKET, SEAM, Math.max(line(p.side - 0.505, 0.0006) * 0.5, button)), p.light);
    }
    if (p.y < 0.795) return NONE;
    if (!p.front) return cloth(mix(JACKET, SEAM, line(p.x, 0.0008) * 0.7), p.light);
    const open = p.y > 1 ? (p.y - 1) * 0.27 : p.y < 0.88 ? (0.88 - p.y) * 0.45 : 0;
    if (p.side < open) return under(blouse, p, open - p.side);
    // 깃: 벌어진 선을 따라 접힌 천. 1.2 높이에 홈이 있다
    const width = p.y > 1 ? Math.min(0.046, (p.y - 1) * 0.3) * (Math.abs(p.y - 1.215) < 0.006 ? 0.45 : 1) : 0;
    const out = p.side - open;
    const collar = out < width ? 1 : 0;
    const buttons = [0.985, 0.915].some((at) => Math.hypot(p.x, p.y - at) < 0.0075) ? 1 : 0;
    const seam = Math.max(width ? line(out - width, 0.0012) : 0, p.y <= 1 && p.y >= 0.88 ? line(p.x - 0.014, 0.0011) : 0, line(out, 0.0012) * 0.8, p.y < 0.93 && p.side > 0.065 && p.side < 0.125 ? line(p.y - 0.905, 0.0014) : 0);
    return cloth(mix(mix(JACKET, [1, 1, 1], collar * 0.09), SEAM, Math.max(seam, buttons)), p.light);
  },
  bottom(p) {
    if (p.y < 0.46) return NONE;
    const base = rgb('#333849');
    return cloth(mix(base, rgb('#1f2330'), Math.max(line(p.y - 0.475, 0.001), p.y > 0.955 ? line(p.y - 0.96, 0.001) : 0)), 1);
  },
  body: (p) => onBody(blouse, p),
};

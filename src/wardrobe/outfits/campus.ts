// 대학생룩: 과잠, 줄무늬 티셔츠, 데님 치마
import { NONE, cloth, isCollar, isSleeve, knit, line, mix, onBody, rgb, stripes, under, clamp, type Inner, type Look } from '../paint.ts';

const VARSITY = rgb('#2f4a78');
const CREAM = rgb('#f6efe2');
const tee: Inner = {
  neck: (p) => (p.front ? 1.272 + p.side * p.side * 9 : 1.335), // 둥근 목선
  paint(p) {
    const rib = p.front && tee.neck(p) - p.y < 0.014;
    const stripe = rib ? 0 : line(((p.y % 0.034) + 0.034) % 0.034 - 0.017, 0.0055);
    return cloth(mix(rgb('#e3ebf5'), rib ? rgb('#4f79b5') : rgb('#5f88c2'), rib ? 1 : stripe), rib ? knit(p.x, 0.003) : 1);
  },
};
export const campus: Look = {
  top(p) {
    if (isCollar(p)) return NONE;
    if (isSleeve(p)) {
      if (p.side > 0.553) return NONE;
      if (p.side > 0.508) return cloth(mix(VARSITY, CREAM, stripes(p.side, [0.522, 0.536])), knit(Math.atan2(p.z, p.y - 1.3) * 0.05));
      return cloth(CREAM, p.light);
    }
    const open = p.front ? 0.03 + Math.max(0, p.y - 0.8) * 0.07 + Math.max(0, p.y - 1.24) * 0.5 : 0;
    if (p.y < 0.792) return NONE;
    if (p.front && p.side < open) return under(tee, p, open - p.side);
    if (p.y < 0.838) return cloth(mix(VARSITY, CREAM, stripes(p.y, [0.807, 0.822])), knit(p.x));
    // 목을 두르는 시보리
    const rib = p.front ? p.y > 1.24 && p.side - open < 0.018 : p.y > 1.345;
    if (rib) return cloth(mix(VARSITY, CREAM, p.front ? line(p.side - open - 0.009, 0.0028) : line(p.y - 1.356, 0.0028)), knit(p.y));
    const snap = p.front && [0.87, 0.94, 1.01, 1.08, 1.15, 1.22].some((at) => Math.hypot(p.side - open - 0.011, p.y - at) < 0.0058);
    const placket = p.front ? line(p.side - open - 0.022, 0.0008) * 0.35 : 0;
    // 가슴에 붙인 글자 패치: 하린의 H
    const [a, b] = [p.x - PATCH.x, p.y - PATCH.y];
    const letter = (grow: number) => p.front && ((Math.abs(Math.abs(a) - 0.0125) < 0.0055 + grow && Math.abs(b) < 0.0205 + grow) || (Math.abs(a) < 0.013 && Math.abs(b) < 0.0045 + grow));
    if (letter(0)) return cloth(CREAM, 0.95 + 0.05 * Math.sin((a + b) * 2600));
    if (letter(0.0024)) return cloth(rgb('#e0935f'));
    return cloth(mix(VARSITY, snap ? CREAM : rgb('#1b2c4c'), snap ? 1 : placket), p.light);
  },
  bottom(p) {
    if (p.y < 0.5) return NONE;
    const denim = mix(rgb('#7d9cc4'), rgb('#9db8d8'), clamp(0.5 + 0.5 * Math.sin(p.x * 21) * Math.sin(p.y * 13)));
    const weave = 0.965 + 0.035 * Math.sin((p.u + p.v) * 1900);
    const stitch = Math.max(line(p.y - 0.516, 0.0011), line(p.y - 0.522, 0.0008), line(p.y - 0.955, 0.001), p.front ? line(p.x, 0.0011) : 0);
    return cloth(mix(denim, rgb('#d8a56a'), stitch * 0.75), weave);
  },
  body: (p) => onBody(tee, p),
};
const PATCH = { x: -0.083, y: 1.165 };

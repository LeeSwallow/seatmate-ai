// 하린이 입는 옷. 색과 선을 몸의 높이(y)와 좌우(x)로 적는다. 단위는 미터이고, 팔을 벌리고 선 자세가 기준이다.
// 하린은 성인이다. 교복처럼 보이는 옷(리본이나 넥타이를 맨 재킷, 세일러, 주름치마)은 넣지 않는다.
export type Rgb = [number, number, number];
// 옷감의 한 점. front: 몸 앞쪽인지, light: 원래 그림의 명암(주름), side: 가운데에서 떨어진 거리
export type Spot = { x: number; y: number; z: number; side: number; front: boolean; u: number; v: number; light: number };
export type Paint = [...Rgb, number]; // 마지막은 천이 있으면 1, 없으면 0
// null이면 원래 그림을 그대로 둔다
export type Look = { top: (p: Spot) => Paint | null; bottom: (p: Spot) => Paint | null; body: (p: Spot) => Paint | null };

export const rgb = (hex: string): Rgb => [1, 3, 5].map((i) => parseInt(hex.slice(i, i + 2), 16) / 255) as Rgb;
const NONE: Paint = [0, 0, 0, 0];
const clamp = (v: number) => Math.min(1, Math.max(0, v));
// 두께가 half인 선. 가장자리를 부드럽게 흐린다
const line = (distance: number, half: number, soft = 0.0009) => clamp((half + soft - Math.abs(distance)) / soft);
const mix = (a: Rgb, b: Rgb, t: number): Rgb => [0, 1, 2].map((i) => a[i] + (b[i] - a[i]) * t) as Rgb;
const cloth = (color: Rgb, light = 1): Paint => [color[0] * light, color[1] * light, color[2] * light, 1];
const knit = (along: number, step = 0.0042) => 0.93 + 0.07 * Math.abs(Math.sin((along / step) * Math.PI)); // 골지

// 겉옷 그림에서 어느 조각인지
const isSleeve = ({ u, v }: Spot) => v < 0.5 && (u < 0.305 || u > 0.695);
const isCollar = ({ u, v }: Spot) => v < 0.425 && u > 0.23 && u < 0.77 && (v < 0.31 || (u > 0.325 && u < 0.675));

// 안에 입은 옷은 겉옷 그림의 벌어진 자리에 그린다. 피부 재질 위에만 그리면 살색으로 물들어 맨살처럼 보인다.
// 몸에도 같은 색을 칠해 두어, 움직일 때 틈이 벌어져도 천이 보이게 한다
type Inner = { neck: (p: Spot) => number; paint: (p: Spot) => Paint };
const under = ({ neck, paint }: Inner, p: Spot, gap: number): Paint => {
  if (p.y > neck(p)) return NONE;
  const [r, g, b] = paint(p);
  return cloth([r, g, b], 1 - 0.16 * clamp(1 - gap / 0.012)); // 겉옷이 드리운 그늘
};
const onBody = ({ neck, paint }: Inner, p: Spot): Paint | null => (p.side < 0.17 && p.y > 0.86 && (p.side > 0.07 || p.y < neck(p)) ? paint(p) : null);

// ---------- 오피스룩: 회색 재킷, 하늘색 블라우스, 무릎까지 오는 치마 ----------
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
const office: Look = {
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

// ---------- 대학생룩: 과잠, 줄무늬 티셔츠, 데님 치마 ----------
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
const stripes = (along: number, at: number[], half = 0.0032) => Math.max(...at.map((a) => line(along - a, half)));
const campus: Look = {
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

export const LOOKS_WORN = { cardigan: null, office, campus } as const; // null은 모델이 처음 입고 있던 카디건
export type Outfit = keyof typeof LOOKS_WORN;

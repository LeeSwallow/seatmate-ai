// 대사를 Supertonic이 읽을 수 있는 글로 다듬는다. 공식 예제(MIT, Supertone Inc.)의 규칙을 줄여 옮겼다.
const SWAP: [RegExp, string][] = [
  [/\p{Extended_Pictographic}|[\u{1F1E6}-\u{1F1FF}]|️|‍/gu, ''],
  [/[♥☆♡©\\]/g, ''],
  [/[–‑—]/g, '-'],
  [/[“”]/g, '"'],
  [/[‘’´`]/g, "'"],
  [/[_[\]|/#→←~]/g, ' '],
  [/\s+([,.!?;:'])/g, '$1'],
  [/\s+/g, ' '],
];

export function cleanText(text: string): string {
  let out = text.normalize('NFC');
  for (const [from, to] of SWAP) out = out.replace(from, to);
  out = out.trim();
  return /[가-힣a-z0-9]/i.test(out) && !/[.!?;:,'")}…]$/.test(out) ? `${out}.` : out;
}

// 'F2*0.5+F5*0.5'를 목소리와 비율로 나눈다
export const parseMix = (id: string) => id.split('+').map((part) => ({ voice: part.split('*')[0], weight: Number(part.split('*')[1] ?? 1) }));

// 목소리 값을 비율대로 더한 뒤 줄마다 길이를 1로 맞춘다. 원래 목소리들도 모두 그렇게 되어 있다
export function mixRows(parts: { values: Float32Array; weight: number }[], width: number): Float32Array {
  const out = new Float32Array(parts[0].values.length);
  for (const { values, weight } of parts) for (let i = 0; i < out.length; i++) out[i] += values[i] * weight;
  for (let row = 0; row < out.length; row += width) {
    const size = Math.hypot(...out.subarray(row, row + width)) || 1;
    for (let i = row; i < row + width; i++) out[i] /= size;
  }
  return out;
}

// 긴 대사는 문장 단위로 나눈다. 한 문장이 너무 길면 띄어쓰기에서 자른다
export function splitText(text: string, longest: number): string[] {
  const out: string[] = [];
  for (const piece of text.split(/(?<=[.!?…])\s+/).flatMap((s) => (s.length > longest ? s.split(/\s+/) : [s]))) {
    const last = out.at(-1);
    if (last !== undefined && last.length + piece.length < longest) out[out.length - 1] = `${last} ${piece}`;
    else if (piece) out.push(piece);
  }
  return out;
}

// 글자를 모델의 번호로 바꾼다. 한글은 자모로 풀어 넣고, 모델이 모르는 글자는 뺀다
export function toIds(text: string, lang: string, indexer: number[]): number[] {
  return Array.from(`<${lang}>${text.normalize('NFKD')}</${lang}>`, (c) => indexer[c.codePointAt(0)!] ?? -1).filter((id) => id >= 0);
}

// 말끝마다 소리를 살짝 눌렀다가 감아 올린다. 쉬는 곳을 찾아 그 앞의 0.4초에만 건다. size는 올리는 크기다
export function lilt(wave: Float32Array, rate: number, size: number): [number, number][] {
  const step = Math.round(rate * 0.02);
  const loud: boolean[] = [];
  for (let i = 0; i < wave.length; i += step) loud.push(Math.hypot(...wave.subarray(i, i + step)) / Math.sqrt(step) > 0.012);
  const ends: number[] = [];
  for (let i = 1; i < loud.length; i++) if (loud[i - 1] && !loud.slice(i, i + 7).some(Boolean)) ends.push(i * 0.02); // 0.14초 넘게 조용하면 말끝이다
  let last = 0;
  return ends.flatMap((end) => {
    if (end - last < 0.6) return []; // 짧은 대꾸까지 감으면 노래처럼 들린다
    last = end;
    return [[end - 0.42, 1], [end - 0.26, 1 - size * 0.5], [end - 0.04, 1 + size], [end + 0.06, 1]] as [number, number][];
  });
}

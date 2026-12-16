// 옷감 그림의 점 하나하나가 몸의 어디인지 계산한다. 그래야 목선, 옷깃, 줄무늬를 몸의 높이에 맞춰 그릴 수 있다.
export type Piece = { position: ArrayLike<number>; normal: ArrayLike<number>; uv: ArrayLike<number>; index: ArrayLike<number> };
export type Atlas = { size: number; at: Float32Array }; // 점마다 [x, y, z, 앞을 보는 정도]. 천이 없는 점은 NaN

export function createAtlas(pieces: Piece[], size: number, front = 1): Atlas {
  const at = new Float32Array(size * size * 4).fill(NaN);
  for (const { position: p, normal: n, uv, index } of pieces)
    for (let i = 0; i < index.length; i += 3) {
      const [a, b, c] = [index[i], index[i + 1], index[i + 2]];
      const [ax, ay, bx, by, cx, cy] = [uv[a * 2], uv[a * 2 + 1], uv[b * 2], uv[b * 2 + 1], uv[c * 2], uv[c * 2 + 1]].map((v) => v * size);
      const area = (bx - ax) * (cy - ay) - (by - ay) * (cx - ax);
      if (Math.abs(area) < 1e-9) continue;
      const [x0, x1] = [Math.max(0, Math.floor(Math.min(ax, bx, cx)) - 1), Math.min(size - 1, Math.ceil(Math.max(ax, bx, cx)) + 1)];
      const [y0, y1] = [Math.max(0, Math.floor(Math.min(ay, by, cy)) - 1), Math.min(size - 1, Math.ceil(Math.max(ay, by, cy)) + 1)];
      const slack = -1.5 / Math.sqrt(Math.abs(area)); // 이음매가 벌어지지 않게 가장자리를 조금 넘겨 칠한다
      for (let y = y0; y <= y1; y++)
        for (let x = x0; x <= x1; x++) {
          const [px, py] = [x + 0.5 - ax, y + 0.5 - ay];
          const v = (px * (cy - ay) - py * (cx - ax)) / area;
          const w = ((bx - ax) * py - (by - ay) * px) / area;
          const u = 1 - v - w;
          if (u < slack || v < slack || w < slack) continue;
          const o = (y * size + x) * 4;
          if (!Number.isNaN(at[o]) && Math.min(u, v, w) < 0) continue;
          for (let k = 0; k < 3; k++) at[o + k] = p[a * 3 + k] * u + p[b * 3 + k] * v + p[c * 3 + k] * w;
          at[o + 3] = (n[a * 3 + 2] * u + n[b * 3 + 2] * v + n[c * 3 + 2] * w) * front;
        }
    }
  return { size, at };
}

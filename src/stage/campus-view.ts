// 세미나실 창밖. 뒤에는 시계탑이 있는 낮은 강의동, 앞에는 계절 따라 색이 바뀌는 나무가 있다.
// 2048×512 그림 두 장(body: 낮에 보이는 모양, lights: 밤에 켜지는 창)에 그린다. 양옆이 이어지게 반복된다
const [WIDTH, HEIGHT] = [2048, 512];

// 나무의 [어두운 잎, 밝은 잎]
export function leaves(month = new Date().getMonth() + 1): [string, string] {
  if (month === 3 || month === 4) return ['#f3bccb', '#fbdce4']; // 벚꽃
  if (month === 10 || month === 11) return ['#d98a4a', '#eeb868']; // 단풍
  if (month === 12 || month <= 2) return ['#8f8a80', '#aaa598']; // 겨울 가지
  return ['#6f9f72', '#97bf8a'];
}

export function campusView(layer: number, body: CanvasRenderingContext2D, lights: CanvasRenderingContext2D) {
  let seed = 23 + layer * 41;
  const random = () => (seed = (seed * 16807) % 2147483647) / 2147483647;
  if (layer === 0) {
    const halls = [[0, 420, 258], [450, 560, 312], [1040, 380, 236], [1450, 560, 286]];
    for (const [x, w, h] of halls) {
      body.fillStyle = '#d9c3b0';
      body.fillRect(x, HEIGHT - h, w, h);
      body.fillStyle = '#b9a596';
      body.fillRect(x - 6, HEIGHT - h - 8, w + 12, 10);
      for (let wx = x + 18; wx < x + w - 20; wx += 30)
        for (let wy = HEIGHT - h + 18; wy < HEIGHT - 10; wy += 36) {
          body.fillStyle = '#8fa6bd';
          body.fillRect(wx, wy, 17, 20);
          if (random() > 0.5) continue;
          lights.fillStyle = '#ffdb98';
          lights.globalAlpha = 0.4 + random() * 0.5;
          lights.fillRect(wx, wy, 17, 20);
        }
    }
    // 시계탑
    const [x, top] = [700, HEIGHT - 430];
    body.fillStyle = '#e6d9cc';
    body.fillRect(x, top, 74, 430);
    body.fillStyle = '#8c6f68';
    body.beginPath();
    body.moveTo(x - 8, top);
    body.lineTo(x + 37, top - 52);
    body.lineTo(x + 82, top);
    body.fill();
    body.fillStyle = '#fffaf1';
    body.beginPath();
    body.arc(x + 37, top + 42, 23, 0, 7);
    body.fill();
    body.strokeStyle = '#5c5360';
    body.lineWidth = 3;
    body.beginPath();
    body.moveTo(x + 37, top + 27);
    body.lineTo(x + 37, top + 42);
    body.lineTo(x + 48, top + 48);
    body.stroke();
    lights.globalAlpha = 0.8;
    lights.fillStyle = '#ffedc4';
    lights.beginPath();
    lights.arc(x + 37, top + 42, 23, 0, 7);
    lights.fill();
    return;
  }
  const [dark, bright] = leaves();
  const winter = dark === '#8f8a80';
  for (let x = 40; x < WIDTH; x += 128 + random() * 60) {
    const h = 195 + random() * 70;
    body.fillStyle = body.strokeStyle = '#7a6252';
    body.fillRect(x - 5, HEIGHT - h, 10, h);
    const blobs = Array.from({ length: winter ? 0 : 13 }, () => [x + (random() - 0.5) * 118, HEIGHT - h - 8 + (random() - 0.5) * 74, 24 + random() * 20]);
    for (const [color, shrink, up] of [[dark, 1, 0], [bright, 0.66, 8]] as const)
      for (const [bx, by, r] of blobs) {
        body.fillStyle = color;
        body.beginPath();
        body.arc(bx, by - up, r * shrink, 0, 7);
        body.fill();
      }
    // 겨울에는 가지만 남는다
    if (winter) {
      const branch = (bx: number, by: number, angle: number, length: number, width: number) => {
        const [ex, ey] = [bx + Math.cos(angle) * length, by + Math.sin(angle) * length];
        body.lineWidth = width;
        body.beginPath();
        body.moveTo(bx, by);
        body.lineTo(ex, ey);
        body.stroke();
        if (length > 14) for (const turn of [-0.45, 0.4]) branch(ex, ey, angle + turn + (random() - 0.5) * 0.3, length * 0.7, width * 0.66);
      };
      branch(x, HEIGHT - h + 10, -Math.PI / 2, 46, 8);
    }
  }
  // 나무 밑의 낮은 울타리
  body.fillStyle = winter ? '#9a958a' : '#7fa67c';
  body.fillRect(0, HEIGHT - 44, WIDTH, 44);
}

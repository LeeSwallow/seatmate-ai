// 세미나실 창밖. 뒤에는 시계탑이 있는 낮은 강의동, 앞에는 계절 따라 색이 바뀌는 나무가 있다.
// 2048×512 그림 두 장(body: 낮에 보이는 모양, lights: 밤에 켜지는 창)에 그린다. 양옆이 이어지게 반복된다
const [WIDTH, HEIGHT] = [2048, 512];

// 나무의 [어두운 잎, 밝은 잎]
export function leaves(month = new Date().getMonth() + 1): [string, string] {
  if (month === 3 || month === 4) return ['#f3bccb', '#fbdce4']; // 벚꽃
  if (month === 10) return ['#d98a4a', '#eeb868']; // 단풍
  if (month >= 11) return ['#dda637', '#f6d165']; // 은행나무. 일본의 대학가는 12월까지 노랗다
  if (month <= 2) return ['#8f8a80', '#aaa598']; // 겨울 가지
  return ['#6f9f72', '#97bf8a'];
}

export function campusView(layer: number, body: CanvasRenderingContext2D, lights: CanvasRenderingContext2D) {
  let seed = 23 + layer * 41;
  const random = () => (seed = (seed * 16807) % 2147483647) / 2147483647;
  if (layer === 0) {
    const halls = [[-140, 560, 262], [450, 560, 300], [1040, 380, 236], [1450, 430, 286]];
    for (const [x, w, h] of halls) {
      body.fillStyle = '#c98268'; // 붉은 벽돌 강의동
      body.fillRect(x, HEIGHT - h, w, h);
      body.fillStyle = '#f2e6d8';
      body.fillRect(x - 6, HEIGHT - h - 8, w + 12, 10);
      for (let wx = x + 18; wx < x + w - 20; wx += 30)
        for (let wy = HEIGHT - h + 18; wy < HEIGHT - 10; wy += 36) {
          body.fillStyle = '#f5ebdf';
          body.fillRect(wx - 3, wy - 3, 23, 26);
          body.fillStyle = '#7f9bb8';
          body.fillRect(wx, wy, 17, 20);
          if (random() > 0.5) continue;
          lights.fillStyle = '#ffdb98';
          lights.globalAlpha = 0.4 + random() * 0.5;
          lights.fillRect(wx, wy, 17, 20);
        }
    }
    // 시계탑. 옆자리에서 하린과 모니터 사이로 보이는 자리에 둔다
    const [x, top, wide, round] = [4, HEIGHT - 420, 132, 41];
    const [middle, dial] = [x + wide / 2, top + 66];
    body.fillStyle = '#c98268';
    body.fillRect(x, top, wide, 420);
    body.fillStyle = '#f2e6d8';
    for (const [y, h] of [[top, 10], [top + 124, 10], [top + 250, 8]]) body.fillRect(x - 6, y, wide + 12, h);
    for (const side of [x, x + wide - 12]) body.fillRect(side, top, 12, 420);
    body.fillStyle = '#5f7f7c';
    body.beginPath();
    body.moveTo(x - 10, top);
    body.lineTo(middle, top - 84);
    body.lineTo(x + wide + 10, top);
    body.fill();
    body.fillStyle = '#7f9bb8';
    for (const wx of [middle - 30, middle + 8]) body.fillRect(wx, top + 156, 22, 62);
    body.fillStyle = '#fffaf1';
    body.beginPath();
    body.arc(middle, dial, round, 0, 7);
    body.fill();
    body.strokeStyle = '#4d4654';
    body.lineWidth = 6;
    body.stroke();
    body.beginPath();
    body.moveTo(middle, dial - 27);
    body.lineTo(middle, dial);
    body.lineTo(middle + 19, dial + 11);
    body.stroke();
    // 밤에는 문자판에 은은한 불이 들어오고 바늘이 비친다. 너무 밝으면 달처럼 보인다
    lights.globalAlpha = 0.17;
    lights.fillStyle = '#ffcf87';
    lights.beginPath();
    lights.arc(middle, dial, round - 3, 0, 7);
    lights.fill();
    lights.globalCompositeOperation = 'destination-out';
    lights.globalAlpha = 1;
    lights.lineWidth = 7;
    lights.beginPath();
    lights.moveTo(middle, dial - 27);
    lights.lineTo(middle, dial);
    lights.lineTo(middle + 19, dial + 11);
    lights.stroke();
    lights.globalCompositeOperation = 'source-over';
    lights.fillStyle = '#ffdb98';
    lights.globalAlpha = 0.5;
    for (const wx of [middle - 30, middle + 8]) lights.fillRect(wx, top + 156, 22, 62);
    return;
  }
  const [dark, bright] = leaves();
  const winter = dark === '#8f8a80';
  for (let x = 40; x < WIDTH; x += 128 + random() * 60) {
    const h = 250 + random() * 80;
    body.fillStyle = body.strokeStyle = '#7a6252';
    body.fillRect(x - 5, HEIGHT - h, 10, h);
    const blobs = Array.from({ length: winter ? 0 : 13 }, () => [x + (random() - 0.5) * 118, HEIGHT - h - 8 + (random() - 0.5) * 74, 27 + random() * 22]);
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

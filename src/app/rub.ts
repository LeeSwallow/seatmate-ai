// 문지르기. 방향을 바꿔 가며 쓸어 준 횟수를 센다. 한 방향으로 끌거나 손이 떨린 것은 세지 않는다.
const TURN = 0.3; // 한 번 쓰는 길이의 이만큼은 되돌아가야 방향을 돌린 것이다

export class Rub {
  strokes = 0;
  travel = 0; // 이번에 움직인 거리(픽셀)
  private run = [0, 0]; // 지금 쓸고 있는 방향으로 간 만큼
  private back = [0, 0]; // 그 반대로 되돌아간 만큼. 조금 흔들린 것인지 방향을 돌린 것인지 아직 모른다
  private min: number;

  // min: 이만큼은 가야 한 번 쓴 것으로 본다(픽셀)
  constructor(min: number) {
    this.min = min;
  }

  // 움직인 만큼 넣는다. 방향을 돌려 한 번을 다 쓸었으면 true
  move(dx: number, dy: number): boolean {
    const [x, y] = this.run;
    this.travel += Math.hypot(dx, dy);
    if (x * dx + y * dy >= 0) {
      this.run = [x + this.back[0] + dx, y + this.back[1] + dy];
      this.back = [0, 0];
      return false;
    }
    const back = [this.back[0] + dx, this.back[1] + dy];
    this.back = back;
    if (Math.hypot(...back) < this.min * TURN) return false;
    const stroked = Math.hypot(x, y) >= this.min;
    this.run = stroked ? back : [x + back[0], y + back[1]];
    this.back = [0, 0];
    if (stroked) this.strokes += 1;
    return stroked;
  }
}

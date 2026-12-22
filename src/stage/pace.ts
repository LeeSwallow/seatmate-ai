// 화면이 느려지면 그리는 일을 줄이고, 여유가 생기면 되돌린다. 자주 오르내리지 않게 되돌릴 때는 오래 지켜본다.
import { PACE } from '../config/film.ts';

export class Pace {
  level = 0; // 0이 가장 좋다
  private slow = 0;
  private easy = 0;
  private patience: number = PACE.up;

  get now() {
    return PACE.levels[this.level];
  }

  // gap: 앞 장면과의 간격(초). 단계가 바뀌면 true
  update(gap: number): boolean {
    if (gap > PACE.away) return false; // 다른 탭에 다녀온 것
    this.slow = gap > PACE.slow ? this.slow + gap : Math.max(0, this.slow - gap * 2);
    this.easy = gap < PACE.easy ? this.easy + gap : Math.max(0, this.easy - gap * 4);
    if (this.slow > PACE.down && this.level < PACE.levels.length - 1) {
      this.level += 1;
      this.patience = Math.min(this.patience * 2, PACE.up * 16); // 되돌렸다가 또 느려지면 더 오래 기다린다
    } else if (this.easy > this.patience && this.level > 0) this.level -= 1;
    else return false;
    this.slow = this.easy = 0;
    return true;
  }
}

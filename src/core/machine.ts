// 모든 동작이 함께 쓰는 유한 상태 머신.
// 표만 보면 흐름이 읽히게, 상태와 사건과 시간을 데이터로 적는다.
//   on:    사건이 오면 넘어갈 상태. 표에 없는 사건은 무시한다
//   after: 이 시간(초)이 지나면 저절로 넘어갈 상태
export type Span = number | [min: number, max: number] | (() => number);
export type Table<S extends string = string, E extends string = string> = Record<S, { label: string; on?: Partial<Record<E, S>>; after?: { time: Span; to: S } }>;
export type Change<S extends string = string> = { machine: string; from: S; to: S; by: string };

const pick = (span: Span) => (typeof span === 'function' ? span() : typeof span === 'number' ? span : span[0] + Math.random() * (span[1] - span[0]));

export class Machine<S extends string = string, E extends string = string> {
  readonly name: string;
  readonly label: string;
  readonly table: Table<S, E>;
  state: S;
  time = 0; // 이 상태에 머문 시간(초)
  frozen = false; // 디버그에서 멈춰 두면 시간과 사건에 반응하지 않는다
  private limit = Infinity;
  private listeners: ((change: Change<S>) => void)[] = [];

  constructor(name: string, label: string, initial: S, table: Table<S, E>) {
    this.name = name;
    this.label = label;
    this.table = table;
    this.state = initial;
    this.arm();
  }

  is(...states: S[]) {
    return states.includes(this.state);
  }

  can(event: E) {
    return this.table[this.state].on?.[event] !== undefined;
  }

  send(event: E): boolean {
    const to = this.table[this.state].on?.[event];
    if (to === undefined || this.frozen) return false;
    this.go(to, event);
    return true;
  }

  // 시간은 밖에서 넣어 준다. 그래야 테스트에서 같은 결과가 나오고, 화면이 멈추면 같이 멈춘다
  update(dt: number) {
    if (this.frozen) return;
    this.time += dt;
    const { after } = this.table[this.state];
    if (after && this.time >= this.limit) this.go(after.to, 'after');
  }

  // 머문 시간을 처음부터 다시 잰다
  renew() {
    this.arm();
  }

  // 표를 무시하고 옮긴다. 디버그 패널만 쓴다
  force(to: S) {
    this.go(to, 'debug');
  }

  onChange(listener: (change: Change<S>) => void) {
    this.listeners.push(listener);
    return this;
  }

  private go(to: S, by: string) {
    const from = this.state;
    this.state = to;
    this.arm();
    for (const listener of this.listeners) listener({ machine: this.name, from, to, by });
  }

  private arm() {
    this.time = 0;
    const { after } = this.table[this.state];
    this.limit = after ? pick(after.time) : Infinity;
  }
}

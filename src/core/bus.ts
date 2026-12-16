// 모듈끼리 서로를 부르지 않고 소식만 주고받는 통로.
// 보내는 쪽은 누가 듣는지 모르고, 듣는 쪽은 등록한 순서대로 불린다.
export class Bus<Events extends object> {
  private listeners: { [K in keyof Events]?: ((value: Events[K]) => void)[] } = {};

  on<K extends keyof Events>(name: K, listener: (value: Events[K]) => void): this {
    (this.listeners[name] ??= []).push(listener);
    return this;
  }

  emit<K extends keyof Events>(name: K, ...[value]: Events[K] extends void ? [] : [value: Events[K]]): void {
    for (const listener of this.listeners[name] ?? []) listener(value as Events[K]);
  }
}

// 불러오기 순서. 무엇을 하는지만 알고, 화면은 모른다. 같은 묶음의 일은 함께 시작하고, 묶음은 차례로 한다.
export type Report = (ratio: number, detail?: string) => void;
export type Step = {
  id: string;
  label: string;
  weight: number;
  run: (report: Report) => unknown;
  optional?: boolean; // 실패해도 나머지를 계속한다
};
export type Item = { id: string; label: string; state: 'waiting' | 'running' | 'done' | 'failed'; ratio: number; detail: string; time: number };
export type Progress = { items: Item[]; ratio: number; current: Item | null };

export class Loader {
  private listener: (progress: Progress) => void;
  private now: () => number;

  constructor(listener: (progress: Progress) => void, now = () => performance.now()) {
    this.listener = listener;
    this.now = now;
  }

  // 꼭 필요한 일이 실패하면 멈추고 그 오류를 던진다. 건너뛴 일의 오류는 돌려준다
  async run(groups: Step[][], rest: () => Promise<unknown> = async () => {}): Promise<{ items: Item[]; skipped: Map<string, unknown> }> {
    const steps = groups.flat();
    const items = new Map(steps.map((s) => [s.id, { id: s.id, label: s.label, state: 'waiting', ratio: 0, detail: '', time: 0 } as Item]));
    const total = steps.reduce((sum, s) => sum + s.weight, 0) || 1;
    const skipped = new Map<string, unknown>();
    const tell = () => {
      const list = [...items.values()];
      const ratio = steps.reduce((sum, s) => sum + s.weight * items.get(s.id)!.ratio, 0) / total;
      // 함께 하는 일이 있으면 가장 오래 걸리는 것을 보여 준다
      const running = steps.filter((s) => items.get(s.id)!.state === 'running').sort((a, b) => b.weight - a.weight)[0];
      this.listener({ items: list, ratio, current: running ? items.get(running.id)! : null });
    };
    const work = async (step: Step) => {
      const item = items.get(step.id)!;
      const begun = this.now();
      try {
        await step.run((ratio, detail = '') => {
          if (item.state !== 'running') return;
          item.ratio = Math.max(item.ratio, Math.min(1, ratio)); // 막대는 뒤로 가지 않는다
          item.detail = detail;
          tell();
        });
        item.state = 'done';
      } catch (error) {
        item.state = 'failed';
        if (!step.optional) throw error;
        skipped.set(step.id, error);
      } finally {
        item.ratio = 1;
        item.detail = '';
        item.time = this.now() - begun;
        tell();
      }
    };
    for (const group of groups) {
      for (const step of group) items.get(step.id)!.state = 'running';
      tell();
      await rest(); // 화면을 멈추는 일을 하기 전에 지금 무엇을 하는지 먼저 그린다
      await Promise.all(group.map(work));
    }
    return { items: [...items.values()], skipped };
  }
}

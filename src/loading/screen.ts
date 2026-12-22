// 로딩 화면. 처음 열 때, 장소를 옮길 때, 그래픽을 바꿀 때 같은 화면을 쓴다.
import { LOADING, MOVING } from '../config/loading.ts';
import { $, el } from '../dom.ts';
import { Loader, type Progress, type Step } from './loader.ts';

// 탭을 보고 있지 않으면 다음 장면이 그려지지 않으므로 시계로도 잰다
export const painted = () => new Promise<void>((done) => {
  const finish = () => setTimeout(done, 0);
  if (document.hidden) return finish();
  const late = setTimeout(done, 120);
  requestAnimationFrame(() => {
    clearTimeout(late);
    finish();
  });
});

const size = (bytes: number) => (bytes / 1_000_000).toFixed(1);

// 받은 양을 알려 주며 파일을 읽는다
export async function download(url: string, report: (ratio: number, detail?: string) => void): Promise<ArrayBuffer> {
  const res = await fetch(url);
  if (!res.ok) throw new Error(`${url}: ${res.status}`);
  const total = Number(res.headers.get('content-length')) || 0;
  if (!res.body || !total || res.headers.get('content-encoding')) return res.arrayBuffer();
  const bytes = new Uint8Array(total);
  let got = 0;
  for (const reader = res.body.getReader(); ; ) {
    const { done, value } = await reader.read();
    if (done) break;
    if (got + value.length > total) throw new Error(`${url}: 크기가 맞지 않습니다`);
    bytes.set(value, got);
    got += value.length;
    report((got / total) * 0.9, `${size(got)} / ${size(total)}MB`); // 나머지는 푸는 시간이다
  }
  return got === total ? bytes.buffer : bytes.slice(0, got).buffer;
}

class LoadingScreen {
  private loader = new Loader((p) => this.draw(p));
  times: Record<string, number> = {}; // 마지막으로 잰 시간(밀리초)

  // 새로고침으로 넘어온 장소의 이름을 이어서 보여 준다
  constructor() {
    const place = sessionStorage.getItem(MOVING);
    sessionStorage.removeItem(MOVING);
    if (place) $('loading-title').textContent = place;
  }

  get shown() {
    return !$('loading').classList.contains('done');
  }

  open(title: string) {
    $('loading-title').textContent = title;
    $('loading-text').textContent = '불러오는 중';
    $('loading-steps').replaceChildren();
    $('loading-retry').hidden = true;
    $('loading-bar').style.scale = '0 1';
    $('loading').classList.remove('done');
    return painted();
  }

  close() {
    $('loading').classList.add('done');
  }

  // 장면이 바뀔 때 부른다. 필요한 일만 넘기면 덮고, 불러오고, 걷는다
  async during(title: string, groups: Step[][]) {
    await this.open(title);
    try {
      return await this.run(groups);
    } finally {
      this.close();
    }
  }

  async run(groups: Step[][]) {
    const slow = setTimeout(() => ($('loading-slow').hidden = false), LOADING.slow);
    try {
      const result = await this.loader.run(groups, painted);
      for (const item of result.items) this.times[item.id] = Math.round(item.time);
      return result;
    } finally {
      clearTimeout(slow);
      $('loading-slow').hidden = true;
    }
  }

  fail(text: string, retry = true) {
    $('loading-text').textContent = text;
    $('loading-steps').replaceChildren();
    $('loading-retry').hidden = !retry;
    $('loading-retry').onclick = () => location.reload();
  }

  // 새 장소의 이름을 띄워 둔 채 앱을 다시 연다
  async move(title: string) {
    sessionStorage.setItem(MOVING, title);
    await this.open(title);
    location.reload();
  }

  // 화면을 막지 않고 뒤에서 불러오는 것. null이면 치운다
  aside(label: string, ratio: number | null) {
    const box = $('loading-aside');
    box.hidden = ratio === null;
    if (ratio !== null) box.textContent = ratio < 0.9 ? `${label} 불러오는 중 ${Math.round((ratio / 0.9) * 100)}%` : `${label} 준비 중`; // 다 받은 뒤 여는 시간은 잴 수 없다
  }

  private draw({ items, ratio, current }: Progress) {
    $('loading-bar').style.scale = `${ratio} 1`;
    $('loading-bar').parentElement!.setAttribute('aria-valuenow', String(Math.round(ratio * 100)));
    if (current) $('loading-text').textContent = `${current.label} 불러오는 중`;
    $('loading-detail').textContent = current?.detail ?? '';
    const list = $('loading-steps');
    if (list.childElementCount !== items.length) list.replaceChildren(...items.map((i) => el('li', { textContent: i.label })));
    items.forEach((item, i) => ((list.children[i] as HTMLElement).dataset.state = item.state));
  }
}

export const loading = new LoadingScreen();

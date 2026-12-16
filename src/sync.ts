// 기록 저장. 브라우저에 바로 쓰고, 잠시 뒤 서버 파일에 보낸다.
// 서버가 꺼져 있어도 앱은 계속되고, 다시 연결되면 밀린 기록을 보낸다.
import type { DataResponse, State, Track } from '../shared/data.ts';
import { mergeStates, parseSaved, restore } from './store.ts';

type Options = { key: string; remote: boolean; onStatus: (waiting: boolean) => void; onMerge: (state: State) => void };
type Meta = { rev: number; dirty: boolean };

export function createSync({ key, remote, onStatus, onMerge }: Options) {
  const metaKey = `${key}-sync`;
  let meta: Meta = { rev: 0, dirty: false, ...parseSaved(localStorage.getItem(metaKey)) };
  let state: State;
  let version = 0; // 보내는 사이에 또 바뀌었는지 확인한다
  let timer: ReturnType<typeof setTimeout> | undefined;
  let sending = false;
  let forget = false;

  function keep() {
    try {
      localStorage.setItem(key, JSON.stringify(state));
      localStorage.setItem(metaKey, JSON.stringify(meta));
    } catch (error) {
      console.error('[save]', error);
    }
  }

  async function push(): Promise<void> {
    clearTimeout(timer);
    if (!remote || sending || !meta.dirty) return;
    sending = true;
    const sent = version;
    let again = 0;
    try {
      const res = await fetch('/api/data', {
        method: 'PUT',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ rev: meta.rev, data: state, forget }),
        signal: AbortSignal.timeout(10_000),
      });
      const body = (await res.json()) as DataResponse;
      if (res.status === 409) {
        // 지우는 중이었다면 지운 내용을 되살리지 않는다
        if (body.data && !forget) {
          state = mergeStates(restore(body.data), state);
          onMerge(state);
        }
        meta.rev = body.rev;
        again = 50;
      } else if (!res.ok) throw new Error(String(res.status));
      else {
        meta = { rev: body.rev, dirty: version !== sent };
        if (!meta.dirty) forget = false;
        else again = 800;
        onStatus(false);
      }
    } catch {
      onStatus(true);
      again = 30_000;
    } finally {
      sending = false;
      keep();
      if (again) timer = setTimeout(push, again);
    }
  }

  addEventListener('online', () => void push());

  return {
    async load(): Promise<{ state: State; tracks: Track[] }> {
      const raw = localStorage.getItem(key);
      const local = parseSaved(raw);
      // 읽을 수 없는 기록도 지우지 않고 따로 남긴다
      if (raw && !local) localStorage.setItem(`${key}-broken-${Date.now()}`, raw);
      state = restore(local);
      if (!localStorage.getItem(metaKey)) meta.dirty = Boolean(local); // 서버 저장이 생기기 전의 기록
      let tracks: Track[] = [];
      if (remote) {
        try {
          const res = await fetch('/api/data', { signal: AbortSignal.timeout(6000) });
          if (!res.ok) throw new Error(String(res.status));
          const body = (await res.json()) as DataResponse;
          tracks = body.tracks;
          if (!body.data) meta = { rev: body.rev, dirty: Boolean(local) };
          else if (!local || (!meta.dirty && body.rev !== meta.rev)) [state, meta] = [restore(body.data), { rev: body.rev, dirty: false }];
          else if (meta.dirty && body.rev !== meta.rev) [state, meta] = [mergeStates(restore(body.data), state), { rev: body.rev, dirty: true }];
        } catch {
          onStatus(true);
          meta.dirty = true;
          timer = setTimeout(push, 30_000);
        }
      }
      if (!remote) tracks = await fetch('/api/data').then((r) => r.json()).then((b: DataResponse) => b.tracks).catch(() => []);
      keep();
      if (meta.dirty && !timer) void push();
      return { state, tracks };
    },
    save(next: State, { forget: erase = false } = {}) {
      state = next;
      version += 1;
      meta.dirty = true;
      forget ||= erase;
      keep();
      clearTimeout(timer);
      if (remote) timer = setTimeout(push, erase ? 0 : 800);
    },
  };
}

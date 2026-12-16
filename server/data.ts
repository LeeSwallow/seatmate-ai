// 할 일, 집중 기록, 기억을 파일 하나에 저장한다. 내용은 해석하지 않는다.
import { copyFile, mkdir, readFile, readdir, rename, writeFile } from 'node:fs/promises';
import { join } from 'node:path';
import type { DataResponse, State, Track } from '../shared/data.ts';

type Saved = { rev: number; data: State | null };
export class Conflict extends Error {
  current: Saved;
  constructor(current: Saved) {
    super('conflict');
    this.current = current;
  }
}

const AUDIO = /\.(mp3|m4a|ogg|wav|flac)$/i;

export function createStore(dir: string) {
  const file = join(dir, 'companion.json');
  const backup = `${file}.bak`;
  let queue: Promise<unknown> = Promise.resolve(); // 쓰기는 한 번에 하나씩
  // 앞 작업이 실패해도 다음 작업은 진행한다
  const inOrder = <T,>(work: () => Promise<T>): Promise<T> => {
    const next = queue.then(work, work);
    queue = next.catch(() => {});
    return next;
  };

  const parse = (text: string): Saved => {
    const saved = JSON.parse(text);
    if (!Number.isInteger(saved?.rev) || typeof saved.data !== 'object') throw new SyntaxError('형식이 다릅니다');
    return { rev: saved.rev, data: saved.data };
  };
  async function read(): Promise<Saved> {
    const text = await readFile(file, 'utf8').catch((error) => {
      if (error.code === 'ENOENT') return null;
      throw error;
    });
    if (text === null) return { rev: 0, data: null };
    try {
      return parse(text);
    } catch (error) {
      if (!(error instanceof SyntaxError)) throw error;
      // 깨진 파일은 지우지 않고 남겨 둔 채 직전 저장본으로 되돌린다
      await rename(file, join(dir, `companion.broken-${Date.now()}.json`));
      console.error('[data] 저장 파일이 깨져 직전 저장본을 씁니다');
      const saved = await readFile(backup, 'utf8').then(parse).catch(() => ({ rev: 0, data: null }));
      if (saved.data) await copyFile(backup, file);
      return saved;
    }
  }

  return {
    read: () => inOrder(read),
    // forget이면 직전 저장본에서도 내용을 지운다
    write: (rev: number, data: State, forget = false) =>
      inOrder(async () => {
        const current = await read();
        if (current.rev !== rev) throw new Conflict(current);
        await mkdir(dir, { recursive: true });
        const temp = `${file}.tmp`;
        await writeFile(temp, JSON.stringify({ rev: rev + 1, data }), { mode: 0o600 });
        if (current.data) await copyFile(file, backup);
        await rename(temp, file);
        if (forget) await copyFile(file, backup);
        return rev + 1;
      }),
    // 'data/music' 안의 파일. 이름이 '가수 - 제목'이면 나눠서 보여 준다
    async tracks(): Promise<Track[]> {
      const names = await readdir(join(dir, 'music')).catch(() => []);
      return names
        .map((name) => name.normalize('NFC'))
        .filter((name) => AUDIO.test(name) && !name.startsWith('.'))
        .toSorted((a, b) => a.localeCompare(b, 'ko'))
        .map((name) => {
          const [artist, ...title] = name.replace(AUDIO, '').split(' - ');
          return title.length ? { file: name, title: title.join(' - '), artist } : { file: name, title: artist, artist: '' };
        });
    },
    // 목록에 있는 이름만 파일 경로로 바꾼다. 다른 폴더로 나갈 수 없다
    async trackPath(name: string) {
      const names = await readdir(join(dir, 'music')).catch(() => []);
      const found = names.find((n) => AUDIO.test(n) && n.normalize('NFC') === name.normalize('NFC'));
      return found ? join(dir, 'music', found) : null;
    },
  };
}
export type Store = ReturnType<typeof createStore>;
export type { DataResponse };

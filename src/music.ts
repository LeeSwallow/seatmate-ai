// 플레이리스트. data/music 폴더의 파일을 차례로 들려준다.
import type { Track } from '../shared/data.ts';
import { connectMusic } from './sound.ts';

export function createMusic(onChange: () => void, onTrouble: (text: string) => void) {
  const player = new Audio();
  player.preload = 'none';
  let tracks: Track[] = [];
  let index = 0;
  let wanted = false; // 사용자가 듣기를 원하는 상태
  let failures = 0;

  const load = (i: number) => {
    index = (i + tracks.length) % tracks.length;
    player.src = `/api/music/${encodeURIComponent(tracks[index].file)}`;
    onChange();
  };
  async function play(): Promise<boolean> {
    if (!tracks.length) return false;
    if (!player.src) load(index);
    connectMusic(player);
    wanted = true;
    onChange();
    try {
      await player.play();
      failures = 0;
      return true;
    } catch (error) {
      // 곡을 바꾸느라 끊긴 것은 실패가 아니다
      if (error instanceof DOMException && error.name === 'AbortError') return true;
      wanted = false;
      onChange();
      return false;
    }
  }
  const next = (step = 1) => {
    if (!tracks.length) return Promise.resolve(false);
    load(index + step);
    return play();
  };
  player.onended = () => void next();
  player.onerror = () => {
    if (!wanted) return;
    failures += 1;
    if (failures < tracks.length) return void next();
    wanted = false;
    onTrouble('음악을 재생할 수 없습니다');
    onChange();
  };
  player.onpause = player.onplaying = onChange;

  return {
    setTracks(list: Track[], last: string | null) {
      tracks = list;
      index = Math.max(0, list.findIndex((t) => t.file === last));
      onChange();
    },
    play,
    next,
    pick: (i: number) => (load(i), play()),
    stop() {
      wanted = false;
      player.pause();
      onChange();
    },
    get tracks() {
      return tracks;
    },
    get current() {
      return tracks[index] ?? null;
    },
    get playing() {
      return wanted;
    },
  };
}

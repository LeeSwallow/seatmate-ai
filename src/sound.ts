import type { ThemeId } from '../shared/rules.ts';

// 소리는 세 갈래다: 음악, 빗소리 같은 배경음, 알림음. 하린이 말하는 동안 앞의 둘은 작아진다.
let audio: AudioContext | null = null;
let bed: GainNode; // 음악과 배경음이 지나는 곳
let musicGain: GainNode;
let ambience: { filter: BiquadFilterNode; gain: GainNode } | null = null;
let volume = 0.4;
let effects = 1; // 알림음과 빗소리의 크기

// 브라우저는 사용자가 한 번 누르기 전에는 소리를 낼 수 없다
export function unlockSound(): AudioContext {
  if (!audio) {
    audio = new AudioContext();
    bed = audio.createGain();
    musicGain = audio.createGain();
    musicGain.gain.value = volume ** 2;
    musicGain.connect(bed).connect(audio.destination);
  }
  if (audio.state === 'suspended') void audio.resume();
  return audio;
}

const connected = new WeakSet<HTMLMediaElement>();
export function connectMusic(player: HTMLMediaElement): void {
  const ctx = unlockSound();
  if (connected.has(player)) return;
  connected.add(player);
  ctx.createMediaElementSource(player).connect(musicGain);
}

// 귀는 작은 소리의 차이에 더 민감해서 제곱해야 고르게 커진다
export function setMusicVolume(value: number): void {
  volume = value;
  if (audio) musicGain.gain.setTargetAtTime(value ** 2, audio.currentTime, 0.05);
}

export const setEffectsVolume = (value: number) => (effects = value ** 2);

// 하린이 말할 때 음악을 25%로 낮추고, 말이 끝나면 천천히 되돌린다
export function duck(on: boolean): void {
  if (!audio) return;
  const now = audio.currentTime;
  bed.gain.cancelScheduledValues(now);
  if (on) bed.gain.setTargetAtTime(0.25, now, 0.05);
  else bed.gain.setTargetAtTime(1, now + 0.4, 0.27);
}

// 만든 목소리를 들려준다. 아직 소리를 낼 수 없으면 바로 끝난 것으로 친다
// curve: 때(초)와 빠르기. 말끝의 높이를 감아 올릴 때 쓴다
export function playVoice(wave: Float32Array<ArrayBuffer>, rate: number, volume: number, curve: [at: number, rate: number][] = []): { ended: Promise<void>; stop: () => void } {
  if (audio?.state !== 'running' || !wave.length) return { ended: Promise.resolve(), stop: () => {} };
  const buffer = audio.createBuffer(1, wave.length, rate);
  buffer.copyToChannel(wave, 0);
  const source = audio.createBufferSource();
  const gain = audio.createGain();
  source.buffer = buffer;
  const now = audio.currentTime;
  source.playbackRate.setValueAtTime(1, now);
  for (const [at, speed] of curve) source.playbackRate.linearRampToValueAtTime(speed, now + at);
  gain.gain.value = volume ** 2;
  source.connect(gain).connect(audio.destination);
  const ended = new Promise<void>((resolve) => (source.onended = () => resolve()));
  source.start();
  return { ended, stop: () => source.stop() };
}

export function chime(): void {
  if (!audio || !effects) return;
  for (const [i, freq] of [660, 880].entries()) {
    const osc = audio.createOscillator();
    const gain = audio.createGain();
    const at = audio.currentTime + i * 0.2;
    osc.frequency.value = freq;
    gain.gain.setValueAtTime(0.15 * effects, at);
    gain.gain.exponentialRampToValueAtTime(0.0001, at + 0.7);
    osc.connect(gain).connect(audio.destination);
    osc.start(at);
    osc.stop(at + 0.7);
  }
}

// 머리를 쓸어 줄 때 나는 사각거리는 소리. 편안해질수록(calm 0~1) 낮고 부드러워진다
let rustle: AudioBuffer | null = null;
export function pat(calm = 0): void {
  if (audio?.state !== 'running' || !effects) return;
  if (!rustle) {
    rustle = audio.createBuffer(1, Math.round(audio.sampleRate * 0.2), audio.sampleRate);
    const data = rustle.getChannelData(0);
    for (let i = 0; i < data.length; i++) data[i] = Math.random() * 2 - 1;
  }
  const source = Object.assign(audio.createBufferSource(), { buffer: rustle });
  const filter = Object.assign(audio.createBiquadFilter(), { type: 'bandpass' as const });
  const gain = audio.createGain();
  const now = audio.currentTime;
  filter.frequency.value = 2600 - calm * 1100;
  filter.Q.value = 0.7;
  gain.gain.setValueAtTime(0.0001, now);
  gain.gain.exponentialRampToValueAtTime(0.045 * effects, now + 0.05);
  gain.gain.exponentialRampToValueAtTime(0.0001, now + 0.19);
  source.connect(filter).connect(gain).connect(audio.destination);
  source.start(now);
  source.stop(now + 0.2);
}

function createNoise(ctx: AudioContext) {
  const buffer = ctx.createBuffer(1, ctx.sampleRate * 4, ctx.sampleRate);
  const data = buffer.getChannelData(0);
  for (let i = 0; i < data.length; i++) data[i] = Math.random() * 2 - 1;
  const noise = Object.assign(ctx.createBufferSource(), { buffer, loop: true });
  const filter = ctx.createBiquadFilter();
  const gain = ctx.createGain();
  gain.gain.value = 0;
  noise.connect(filter).connect(gain).connect(bed);
  noise.start();
  return { filter, gain };
}

// 빗소리와 눈 오는 밤의 바람 소리: [주파수, 크기]
const AMBIENCE: Partial<Record<ThemeId, [number, number]>> = { rain: [1400, 0.06], snow: [320, 0.07] };

export function playAmbience(theme: ThemeId, on: boolean): void {
  if (!audio) return;
  ambience ??= createNoise(audio);
  const [cut, loud] = AMBIENCE[theme] ?? [400, 0];
  ambience.filter.frequency.setTargetAtTime(cut, audio.currentTime, 0.3);
  ambience.gain.gain.setTargetAtTime(on ? loud * effects : 0, audio.currentTime, 0.5);
}

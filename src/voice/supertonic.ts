// Supertonic 3. 이 컴퓨터 안에서 목소리를 만든다. 대사는 밖으로 나가지 않는다.
import { SUPERTONIC } from '../config/voice.ts';
import { playVoice } from '../sound.ts';
import { lilt } from './text.ts';
import { type Request, type Speech, type VoiceEngine } from './engine.ts';
import type { Ask, Job, Tell } from './supertonic.worker.ts';

type Wave = { wave: Float32Array<ArrayBuffer>; rate: number } | null;
type Making = { id: number; wave: Promise<Wave>; resolve: (wave: Wave) => void; done: boolean };

// 예전에 고른 목소리가 목록에서 빠졌으면 첫 번째를 쓴다
const voiceOf = (id: string) => SUPERTONIC.voices.find((v) => v.id === id) ?? SUPERTONIC.voices[0];

export class SupertonicVoice implements VoiceEngine {
  private worker: Worker | null = null;
  private made = new Map<string, Making>(); // 만들었거나 만드는 중인 대사
  private count = 0;
  private turn = 0;
  private halt: (() => void) | null = null;

  voices = () => SUPERTONIC.voices;

  load(progress: (ratio: number) => void): Promise<void> {
    const worker = (this.worker = new Worker(new URL('./supertonic.worker.ts', import.meta.url), { type: 'module' }));
    const { base, lang, steps, longest, pause, voices } = SUPERTONIC;
    return new Promise((resolve, reject) => {
      worker.onerror = (ev) => reject(new Error(ev.message || 'worker'));
      worker.onmessage = ({ data }: MessageEvent<Tell>) => {
        if (data.type === 'progress') progress(data.ratio);
        else if (data.type === 'broken') reject(new Error(data.message));
        else if (data.type === 'ready') resolve();
        else this.receive(data);
      };
      this.ask({ type: 'load', base: new URL(base, location.href).href, lang, steps, longest, pause, warm: '안녕하세요.', voice: voices[0].style });
    });
  }

  prepare(request: Request) {
    this.make(request);
  }

  speak(request: Request): Speech {
    this.stop();
    const turn = this.turn;
    const making = this.make(request);
    // 지나간 대사는 만들지 않는다. 지금 할 말이 먼저다
    for (const [key, other] of this.made) if (!other.done && other !== making) this.drop(key, other);
    const started = Promise.withResolvers<void>();
    const ended = Promise.withResolvers<void>();
    const finish = () => {
      started.resolve();
      ended.resolve();
    };
    this.halt = finish;
    void making.wave.then((made) => {
      if (!made || turn !== this.turn) return finish();
      const { lift, sweet } = voiceOf(request.voice);
      const rate = made.rate * request.pitch * lift;
      const sound = playVoice(made.wave, rate, request.volume, sweet ? lilt(made.wave, rate, sweet) : []);
      this.halt = sound.stop;
      started.resolve();
      void sound.ended.then(finish);
    });
    return { started: started.promise, ended: ended.promise };
  }

  stop() {
    this.turn += 1;
    this.halt?.();
    this.halt = null;
  }

  dispose() {
    this.stop();
    for (const [key, making] of this.made) this.drop(key, making);
    this.worker?.terminate();
    this.worker = null;
  }

  private ask(message: Ask) {
    this.worker?.postMessage(message);
  }

  private make({ text, tone, voice, rate, pitch }: Request): Making {
    // 높은 소리는 빨리 틀어서 낸다. 그만큼 느리게 만들어 두면 말 빠르기는 그대로다
    const { style, lift } = voiceOf(voice);
    const job: Job = { text, voice: style, speed: (SUPERTONIC.speed * tone.speed * rate) / (pitch * lift), tag: tone.tag };
    const key = JSON.stringify(job);
    const known = this.made.get(key);
    if (known) return known;
    const { promise, resolve } = Promise.withResolvers<Wave>();
    const making: Making = { id: ++this.count, wave: promise, resolve, done: false };
    this.made.set(key, making);
    for (const [old, other] of this.made) {
      if (this.made.size <= SUPERTONIC.keep) break;
      if (other !== making) this.drop(old, other);
    }
    this.ask({ type: 'make', id: making.id, job });
    return making;
  }

  private receive({ id, wave, rate }: Extract<Tell, { type: 'made' }>) {
    for (const [key, making] of this.made) {
      if (making.id !== id) continue;
      making.done = true;
      making.resolve(wave && { wave, rate });
      if (!wave) this.made.delete(key); // 실패한 것은 다음에 다시 만든다
    }
  }

  private drop(key: string, making: Making) {
    this.made.delete(key);
    if (making.done) return;
    this.ask({ type: 'cancel', id: making.id });
    making.resolve(null);
  }
}

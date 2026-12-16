// 하린의 목소리. 어떤 방식으로 소리를 만드는지는 여기서만 안다.
// 고른 방식을 쓸 수 없으면 컴퓨터 목소리로 바꾸고, 그것도 없으면 글자만 보여 준다.
import type { Emotion } from '../../shared/rules.ts';
import { voiceMachine } from '../app/machines.ts';
import { PLAIN, TONE } from '../config/voice.ts';
import type { MachineManager } from '../core/manager.ts';
import type { EngineId } from '../prefs.ts';
import { SILENT, type Request, type Speech, type VoiceEngine, type VoiceOption } from './engine.ts';
import { OsVoice } from './os.ts';
import { SupertonicVoice } from './supertonic.ts';

export const ENGINES: Record<EngineId, () => VoiceEngine> = { supertonic: () => new SupertonicVoice(), os: () => new OsVoice() };
export type VoiceSettings = { on: boolean; engine: EngineId; voices: Partial<Record<EngineId, string>>; rate: number; pitch: number; volume: number };

export class Voice {
  readonly machine;
  progress = 0; // 불러온 정도(0~1)
  using: EngineId | null = null; // 지금 쓰는 방식. 고른 것과 다르면 대신 쓰는 중이다
  onChange: () => void = () => {};
  private engines: typeof ENGINES;
  private engine: VoiceEngine | null = null;
  private set: VoiceSettings = { on: false, engine: 'os', voices: {}, rate: 1, pitch: 1, volume: 1 };
  private opened: EngineId | null = null;
  private turn = 0;

  constructor(machines: MachineManager, engines = ENGINES) {
    this.engines = engines;
    this.machine = machines.add(voiceMachine());
    this.machine.onChange(({ from, to }) => {
      if (from === 'speaking' && to !== 'speaking') this.engine?.stop();
      this.onChange();
    });
  }

  get canSpeak() {
    return this.machine.is('ready', 'speaking');
  }

  get options(): VoiceOption[] {
    return this.engine?.voices() ?? [];
  }

  // 지금 쓰는 목소리. 고른 것이 사라졌으면 첫 번째를 쓴다
  get chosen(): string {
    const saved = this.using && this.set.voices[this.using];
    return (this.options.find((v) => v.id === saved) ?? this.options[0])?.id ?? '';
  }

  // 설정이 바뀔 때마다 부른다. 방식이 바뀌었을 때만 새로 불러온다
  configure(settings: VoiceSettings): void {
    this.set = settings;
    const want = settings.on ? settings.engine : null;
    if (want === this.opened) return this.onChange();
    this.opened = want;
    if (want) void this.open(want);
    else this.close();
  }

  // 실패한 방식을 다시 불러온다
  retry(): void {
    if (this.opened) void this.open(this.opened);
  }

  say(text: string, emotion: Emotion): Speech {
    if (!this.engine || !this.canSpeak) return SILENT;
    const turn = ++this.turn;
    const speech = this.engine.speak(this.request(text, emotion));
    this.machine.send('SPEAK');
    void speech.ended.then(() => turn === this.turn && this.machine.send('SAID'));
    return speech;
  }

  // 다음 대사를 미리 만들어 두면 기다리지 않고 이어서 말한다
  prepare(text: string, emotion: Emotion): void {
    if (this.engine && this.canSpeak) this.engine.prepare?.(this.request(text, emotion));
  }

  hush(): void {
    this.turn += 1;
    if (!this.machine.send('SAID')) this.engine?.stop();
  }

  private request(text: string, emotion: Emotion): Request {
    return { text, tone: TONE[emotion] ?? PLAIN, voice: this.chosen, rate: this.set.rate, pitch: this.set.pitch, volume: this.set.volume };
  }

  private async open(want: EngineId) {
    this.close();
    this.machine.send('OPEN');
    for (const id of want === 'os' ? (['os'] as const) : ([want, 'os'] as const)) {
      const engine = (this.engine = this.engines[id]());
      try {
        await engine.load((ratio) => {
          if (engine !== this.engine) return;
          this.progress = ratio;
          this.onChange();
        });
        if (engine !== this.engine) return; // 불러오는 동안 다른 것을 골랐다
        this.using = id;
        return void this.machine.send('READY');
      } catch (error) {
        engine.dispose?.();
        if (engine !== this.engine) return;
        console.warn(`[voice] ${id}`, error);
      }
    }
    this.engine = null;
    this.machine.send('CLOSE');
  }

  private close() {
    this.hush();
    this.engine?.dispose?.();
    this.engine = this.using = null;
    this.progress = 0;
    this.machine.send('CLOSE');
  }
}

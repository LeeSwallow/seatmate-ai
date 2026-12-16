// 컴퓨터에 설치된 한국어 음성. 내려받을 것이 없다.
import { SILENT, type Request, type Speech, type VoiceEngine, type VoiceOption } from './engine.ts';

const score = (v: SpeechSynthesisVoice) => (/premium|enhanced|프리미엄|고품질/i.test(v.name) ? 4 : 0) + (/yuna|유나|sunhi|선희/i.test(v.name) ? 2 : 0) + (v.localService ? 1 : 0);
const korean = () => speechSynthesis.getVoices().filter((v) => v.lang.replace('_', '-').startsWith('ko')).toSorted((a, b) => score(b) - score(a));

export class OsVoice implements VoiceEngine {
  private finish: (() => void) | null = null;

  voices(): VoiceOption[] {
    return korean().map((v) => ({ id: v.voiceURI, name: v.localService ? v.name : `${v.name} (인터넷 사용)` }));
  }

  // 목록은 늦게 도착할 수 있다
  async load() {
    if (!('speechSynthesis' in window)) throw new Error('unsupported');
    for (let i = 0; i < 15 && !korean().length; i++) await new Promise((r) => setTimeout(r, 200));
    if (!korean().length) throw new Error('no_korean_voice');
  }

  speak({ text, tone, voice, rate, pitch, volume }: Request): Speech {
    this.stop();
    const list = korean();
    const chosen = list.find((v) => v.voiceURI === voice) ?? list[0];
    if (!chosen) return SILENT;
    const u = new SpeechSynthesisUtterance(text.replace(/\.{2,}|…/g, ', '));
    Object.assign(u, { voice: chosen, lang: 'ko-KR', volume, pitch: tone.pitch * pitch, rate: tone.speed * rate });
    const started = Promise.withResolvers<void>();
    const ended = Promise.withResolvers<void>();
    // 브라우저가 끝났다는 신호를 빠뜨릴 때가 있다
    const limit = setTimeout(() => finish(), 3000 + (text.length * 300) / rate);
    const finish = () => {
      clearTimeout(limit);
      started.resolve();
      ended.resolve();
    };
    this.finish = finish;
    u.onstart = () => started.resolve();
    u.onend = u.onerror = finish;
    speechSynthesis.speak(u);
    return { started: started.promise, ended: ended.promise };
  }

  stop() {
    if ('speechSynthesis' in window) speechSynthesis.cancel();
    this.finish?.();
    this.finish = null;
  }
}

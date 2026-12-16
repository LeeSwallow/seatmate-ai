import type { MachineManager } from '../core/manager.ts';
import { $, toast } from '../dom.ts';
import { listen, stopListening } from '../voice/listen.ts';
import type { Voice } from '../voice/voice.ts';
import { micMachine } from './machines.ts';

// 음성 대화. 켜 두면 하린의 말이 끝날 때마다 다시 듣는다.
export class Mic {
  readonly machine;
  ready: () => boolean = () => true; // 지금 들어도 되는지
  onHeard: (text: string) => void = () => {};

  private voice: Voice;

  constructor(machines: MachineManager, voice: Voice) {
    this.voice = voice;
    this.machine = machines.add(micMachine());
    this.machine.onChange(({ to }) => {
      document.body.toggleAttribute('data-listening', to === 'listening');
      if (to === 'off') stopListening();
    });
  }

  get on() {
    return !this.machine.is('off');
  }

  close() {
    this.machine.send('CLOSE');
  }

  toggle() {
    if (this.on) return this.close();
    if (!localStorage.getItem('companion-mic-notice')) {
      localStorage.setItem('companion-mic-notice', '1');
      toast('음성이 브라우저 제공업체의 서버에서 처리될 수 있습니다', undefined, 'now');
    }
    this.machine.send('OPEN');
    void this.hear();
  }

  async hear() {
    if (!this.ready() || !this.machine.send('HEAR')) return;
    let text = '';
    this.voice.hush();
    try {
      text = await listen((partial) => ($('message').value = partial));
    } catch (error) {
      toast(error instanceof Error && error.message === 'not-allowed' ? '브라우저 설정에서 마이크를 허용하세요' : '음성 인식을 사용할 수 없습니다', undefined, 'now');
    }
    $('message').value = '';
    this.machine.send('HEARD');
    if (!text) this.close();
    else if (this.ready()) this.onHeard(text);
  }
}

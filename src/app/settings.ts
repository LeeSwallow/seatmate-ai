import { openedLevel, PLACES, type Place } from '../../shared/place.ts';
import { THEMES, timeOfDay, type ThemeId } from '../../shared/rules.ts';
import type { Bus } from '../core/bus.ts';
import type { Dialogue } from '../dialogue.ts';
import { STEPS } from '../config/loading.ts';
import { $, $$, toast } from '../dom.ts';
import { loading } from '../loading/screen.ts';
import { renderPlaces, renderSegments, renderThemes } from '../panels.ts';
import { prefs, setPref, type Prefs } from '../prefs.ts';
import type { Stage } from '../scene.ts';
import { visit } from '../store.ts';
import { chime, playAmbience, setEffectsVolume, setMusicVolume, unlockSound } from '../sound.ts';
import { PITCH, PREVIEW, RATE } from '../config/voice.ts';
import type { Voice } from '../voice/voice.ts';
import type { AppEvents } from './events.ts';
import type { Records } from './records.ts';

type Parts = { records: Records; scene: Stage; talk: Dialogue; voice: Voice; bus: Bus<AppEvents>; hour?: number };

// 창밖 분위기, 소리, 알림처럼 사용자가 고르는 것들
export class Settings {
  private p: Parts;
  private graphics = '';

  constructor(parts: Parts) {
    this.p = parts;
    const { records, bus } = parts;
    const { state } = records;
    if (!THEMES.some((t) => t.id === state.theme && t.level <= openedLevel(state))) state.theme = 'auto';
    parts.voice.onChange = () => this.renderVoice();
    this.applyPrefs();
    renderPlaces(state.place, (place) => this.go(place));
    renderSegments((name, value) => this.change(name, value as never));
    this.bind();
    bus.on('focusDone', ({ minutes }) => this.announce(`${minutes}분 집중 완료`, '휴식을 시작하세요.'));
    bus.on('breakEnd', () => this.announce('휴식 종료', '다음 집중을 시작하세요.'));
  }

  private get state() {
    return this.p.records.state;
  }

  setTheme(id: ThemeId) {
    this.state.theme = id;
    this.p.records.save();
    this.applyTheme();
    renderThemes(this.state, (next) => this.setTheme(next));
  }

  applyTheme(instant = false) {
    const now = new Date();
    const hour = this.p.hour ?? now.getHours() + now.getMinutes() / 60;
    this.p.scene.setTheme(this.state.theme, hour, instant);
    this.ambience();
    // 화면 색과 모니터 배경화면도 창밖을 따라간다
    document.body.dataset.theme = this.state.theme;
    document.body.dataset.light = { auto: timeOfDay(Math.floor(hour)), rain: 'day', sunset: 'sunset', snow: 'night' }[this.state.theme];
  }

  change<K extends keyof Prefs>(name: K, value: Prefs[K]) {
    setPref(name, value);
    // 그래픽을 바꾸면 셰이더를 다시 만드느라 화면이 멈추므로 덮어 두고 한다
    if (name === 'graphics') void loading.during('그래픽', [[{ id: 'shaders', ...STEPS.shaders, optional: true, run: (report) => (this.applyPrefs(), this.p.scene.prepare(report)) }]]);
    else this.applyPrefs();
    if (name === 'auto' && value) this.p.talk.press();
    this.p.bus.emit('change');
  }

  // 장소를 옮기면 방과 대본이 모두 바뀌므로 새로 연다. 옷도 그곳에 맞춰 갈아입는다
  private go(place: Place) {
    visit(this.state, place);
    this.p.records.save();
    setPref('outfit', place);
    void loading.move(PLACES.find((p) => p.id === place)!.name);
  }

  private applyPrefs() {
    this.p.scene.wear({ outfit: prefs.outfit, hair: prefs.hair });
    if (this.graphics !== prefs.graphics) this.p.scene.setRich((this.graphics = prefs.graphics) === 'rich');
    const { documentElement: root } = document;
    root.dataset.text = prefs.text;
    root.dataset.glass = prefs.glass;
    setEffectsVolume(prefs.effects);
    const { engine, voices, rate, pitch, voice: volume } = prefs;
    this.p.voice.configure({ on: this.state.voice, engine, voices, rate, pitch, volume });
  }

  // 목소리를 불러오는 동안에도, 다른 것으로 바뀐 뒤에도 지금 상태를 글로 알려 준다
  private renderVoice() {
    const { voice } = this.p;
    loading.aside('AI 음성', this.state.voice && voice.machine.is('loading') ? voice.progress : null);
    const { options, chosen, using } = voice;
    const select = $('voice-name');
    const ids = options.map((v) => v.id).join();
    if (select.dataset.ids !== ids) {
      select.dataset.ids = ids;
      select.replaceChildren(...options.map((v) => new Option(v.name, v.id)));
    }
    select.value = chosen;
    select.disabled = $('voice-try').disabled = !voice.canSpeak;
    const failed = this.state.voice && !voice.canSpeak && !voice.machine.is('loading');
    const instead = using !== null && using !== prefs.engine;
    $('voice-retry').hidden = !failed && !instead;
    $('voice-status').textContent = !this.state.voice
      ? '음성이 꺼져 있습니다.'
      : voice.machine.is('loading')
        ? `불러오는 중... ${Math.round(voice.progress * 100)}%`
        : failed
          ? '음성을 사용할 수 없습니다.'
          : instead
            ? '이 브라우저에서는 AI 음성이 지원되지 않아 시스템 음성을 사용합니다. 최신 Chrome 또는 Edge를 사용하세요.'
            : using === 'supertonic'
              ? '이 기기에서 생성되며 외부로 전송되지 않습니다.'
              : '기기에 설치된 음성을 사용합니다.';
  }

  // 바꾼 목소리를 바로 들려준다
  private preview() {
    const [emotion, text] = PREVIEW;
    this.p.voice.say(text, emotion);
  }

  private ambience() {
    playAmbience(this.state.theme, this.state.sound);
  }

  private announce(title: string, body: string) {
    if (this.state.notify && document.hidden && Notification.permission === 'granted') new Notification(title, { body, tag: 'companion' });
    if (this.state.sound) chime();
  }

  private bind() {
    const { records, bus } = this.p;
    // 터치는 손을 뗄 때(pointerup)부터 소리를 허용한다
    for (const type of ['pointerup', 'keydown']) {
      addEventListener(type, () => {
        unlockSound();
        setMusicVolume(this.state.volume);
        this.ambience();
      }, { once: true });
    }
    const volumes = $$<HTMLInputElement>('[data-volume]');
    for (const input of volumes) {
      const kind = input.dataset.volume as 'music' | 'effects' | 'voice';
      input.value = String(kind === 'music' ? this.state.volume : prefs[kind]);
      input.oninput = () => {
        const value = Number(input.value);
        if (kind === 'music') {
          this.state.volume = value;
          setMusicVolume(value);
          records.save();
        } else {
          setPref(kind, value);
          this.applyPrefs();
          this.ambience();
        }
        for (const same of volumes) if (same !== input && same.dataset.volume === kind) same.value = input.value;
      };
      // 놓았을 때 바뀐 크기를 들려준다
      if (kind === 'effects') input.onchange = () => this.state.sound && chime();
    }
    $('auto').onclick = () => this.change('auto', !prefs.auto);
    $('auto-switch').onchange = () => this.change('auto', $('auto-switch').checked);
    $('voice').onchange = () => {
      this.state.voice = $('voice').checked;
      this.applyPrefs();
      records.save();
    };
    const voiceName = $('voice-name');
    voiceName.onchange = () => {
      const { using } = this.p.voice;
      if (using) this.change('voices', { ...prefs.voices, [using]: voiceName.value });
      this.preview();
    };
    for (const [name, range] of [['rate', RATE], ['pitch', PITCH]] as const) {
      const input = $(`voice-${name}`);
      Object.assign(input, { min: String(range.min), max: String(range.max), step: String(range.step), value: String(prefs[name]) });
      input.onchange = () => {
        this.change(name, Number(input.value));
        this.preview();
      };
    }
    $('voice-try').onclick = () => this.preview();
    $('voice-retry').onclick = () => this.p.voice.retry();
    $('sound').onchange = () => {
      this.state.sound = $('sound').checked;
      this.ambience();
      records.save();
    };
    $('notify').onchange = async () => {
      let problem = '';
      if (!('Notification' in window)) problem = '알림을 지원하지 않는 브라우저입니다';
      else if ($('notify').checked && (await Notification.requestPermission()) !== 'granted') problem = '브라우저 설정에서 알림을 허용하세요';
      if (problem) toast(problem, undefined, 'now');
      this.state.notify = !problem && $('notify').checked;
      records.save();
      bus.emit('change');
    };
  }
}

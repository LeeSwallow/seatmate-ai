import assert from 'node:assert/strict';
import { createServer } from 'node:http';
import type { AddressInfo } from 'node:net';
import { test } from 'node:test';
import { createApi } from '../server/api.ts';
import { EMOTION_NAMES } from '../shared/rules.ts';
import { TONE } from '../src/config/voice.ts';
import { MachineManager } from '../src/core/manager.ts';
import type { Request, VoiceEngine } from '../src/voice/engine.ts';
import { cleanText, lilt, mixRows, parseMix, splitText, toIds } from '../src/voice/text.ts';
import { Voice, type VoiceSettings } from '../src/voice/voice.ts';

const settle = () => new Promise((r) => setTimeout(r, 5));

function fake(name: string, fail = false) {
  const log: string[] = [];
  const ends: (() => void)[] = [];
  const engine: VoiceEngine = {
    voices: () => [{ id: `${name}1`, name }, { id: `${name}2`, name }],
    load: async () => {
      log.push('load');
      if (fail) throw new Error('없음');
    },
    prepare: ({ text }: Request) => void log.push(`prepare ${text}`),
    speak: ({ text, voice }: Request) => {
      log.push(`speak ${voice} ${text}`);
      return { started: Promise.resolve(), ended: new Promise<void>((r) => ends.push(r)) };
    },
    stop: () => void log.push('stop'),
    dispose: () => void log.push('dispose'),
  };
  return { engine, log, ends };
}
const setup = (brokenAi = false, brokenOs = false) => {
  const ai = fake('ai', brokenAi);
  const os = fake('os', brokenOs);
  const voice = new Voice(new MachineManager(), { supertonic: () => ai.engine, os: () => os.engine });
  const set = (more: Partial<VoiceSettings> = {}) => voice.configure({ on: true, engine: 'supertonic', voices: {}, rate: 1, pitch: 1, volume: 1, ...more });
  return { ai, os, voice, set };
};

test('대사를 읽을 수 있게 다듬는다', () => {
  assert.equal(cleanText('좋아요 ♥ 😊'), '좋아요.');
  assert.equal(cleanText('“보고서”  끝냈어요 !'), '"보고서" 끝냈어요!');
  assert.equal(cleanText('...'), '...');
});

test('긴 대사는 문장에서 나누고 글자를 잃지 않는다', () => {
  const text = `${'가나다 '.repeat(50)}끝. 다음 문장이에요. 마지막!`;
  const parts = splitText(text, 60);
  assert.ok(parts.every((p) => p.length <= 60));
  assert.equal(parts.join(' ').replace(/\s/g, ''), text.replace(/\s/g, ''));
  assert.deepEqual(splitText('짧아요. 하나로!', 60), ['짧아요. 하나로!']);
});

test('한글을 자모 번호로 바꾸고 모르는 글자는 뺀다', () => {
  const indexer: number[] = [];
  for (const [i, c] of [...'<>/ko', 'ᄀ', 'ᅡ'].entries()) indexer[c.codePointAt(0)!] = i;
  assert.equal(toIds('가?', 'ko', indexer).length, '<ko></ko>'.length + 2);
});

test('목소리를 섞어도 크기는 원래와 같다', () => {
  assert.deepEqual(parseMix('F2*0.5+F5*0.5'), [{ voice: 'F2', weight: 0.5 }, { voice: 'F5', weight: 0.5 }]);
  assert.deepEqual(parseMix('F2'), [{ voice: 'F2', weight: 1 }]);
  const out = mixRows([{ values: Float32Array.of(1, 0, 0, 1), weight: 0.5 }, { values: Float32Array.of(0, 1, 0, 1), weight: 0.5 }], 2);
  assert.deepEqual([...out].map((x) => Number(x.toFixed(3))), [0.707, 0.707, 0, 1]);
});

test('말투는 있는 감정에만 정한다', () => {
  for (const name of Object.keys(TONE)) assert.ok((EMOTION_NAMES as readonly string[]).includes(name));
});

test('말하는 동안 상태가 바뀌고, 멈추면 돌아온다', async () => {
  const { ai, voice, set } = setup();
  assert.equal(voice.canSpeak, false);
  set();
  assert.equal(voice.machine.state, 'loading');
  await settle();
  assert.equal(voice.using, 'supertonic');
  voice.say('안녕', 'happy');
  assert.equal(voice.machine.state, 'speaking');
  ai.ends[0]();
  await settle();
  assert.equal(voice.machine.state, 'ready');
  voice.say('또', 'happy');
  voice.hush();
  assert.equal(voice.machine.state, 'ready');
  assert.equal(ai.log.at(-1), 'stop');
});

test('앞 대사가 늦게 끝나도 지금 하는 말을 끊지 않는다', async () => {
  const { ai, voice, set } = setup();
  set();
  await settle();
  voice.say('하나', 'happy');
  voice.say('둘', 'happy');
  ai.ends[0]();
  await settle();
  assert.equal(voice.machine.state, 'speaking');
});

test('쓸 수 없으면 컴퓨터 목소리로, 그것도 없으면 글자만', async () => {
  const one = setup(true);
  one.set();
  await settle();
  assert.equal(one.voice.using, 'os');
  assert.equal(one.voice.canSpeak, true);
  const two = setup(true, true);
  two.set();
  await settle();
  assert.equal(two.voice.machine.state, 'off');
  await two.voice.say('안녕', 'happy').ended;
});

test('방식을 바꾸면 앞의 것을 비우고, 목소리만 바꾸면 다시 불러오지 않는다', async () => {
  const { ai, os, voice, set } = setup();
  set();
  await settle();
  set({ voices: { supertonic: 'ai2' } });
  voice.say('안녕', 'happy');
  assert.equal(ai.log.filter((x) => x === 'load').length, 1);
  assert.ok(ai.log.includes('speak ai2 안녕'));
  set({ engine: 'os' });
  await settle();
  assert.ok(ai.log.includes('dispose'));
  assert.equal(voice.using, 'os');
  set({ on: false, engine: 'os' });
  assert.equal(voice.canSpeak, false);
  assert.ok(os.log.includes('dispose'));
});

test('불러오는 동안 끄면 켜지지 않는다', async () => {
  const { voice, set } = setup();
  set();
  set({ on: false });
  await settle();
  assert.equal(voice.machine.state, 'off');
});

test('서버는 정해진 모델 파일만 보낸다', async () => {
  const server = createServer(createApi({ chat: async () => {} }));
  await new Promise<void>((r) => server.listen(0, '127.0.0.1', r));
  const { port } = server.address() as AddressInfo;
  const status = async (path: string) => {
    const res = await fetch(`http://127.0.0.1:${port}/api/voice/${path}`);
    await res.body?.cancel();
    return res.status;
  };
  assert.equal(await status('onnx/%2e%2e%2f%2e%2e%2fpackage.json'), 404);
  assert.equal(await status('LICENSE'), 404);
  assert.equal(await status('onnx/none.onnx'), 404);
  server.close();
});

test('말끝만 감아 올리고, 때는 앞에서 뒤로만 간다', () => {
  const rate = 1000;
  const wave = Float32Array.from({ length: 3000 }, (_, i) => ((i > 1200 && i < 1500) || i > 2700 ? 0 : Math.sin(i) * 0.3)); // 말, 쉼, 말, 쉼
  const curve = lilt(wave, rate, 0.1);
  assert.equal(curve.length, 8);
  assert.ok(curve.every(([at], i) => i === 0 || at >= curve[i - 1][0]));
  assert.ok(Math.abs(curve[2][0] - 1.18) < 0.05);
  assert.equal(Math.max(...curve.map(([, r]) => r)), 1.1);
  assert.deepEqual(lilt(new Float32Array(3000), rate, 0.1), []);
});

// 하린이 소리 내어 말하는 정해진 문구를 미리 만들어 godot/modules/voice에 넣는다. 앱에는 음성 모델이 들어가지 않는다.
//   node scripts/voice-clips.ts [--voice sweet] [--only 이름의 앞부분] [--list] [--force]
// models/supertonic-3이 있어야 하고(README의 '음성'), 소리를 줄이는 데 ffmpeg를 쓴다. 이미 있는 것은 건너뛴다.
// 문구는 Godot 앱의 대본(godot/app/data/story_*.json)의 'ambient' 한마디에서 가져온다. AI가 지은 대화는 소리로 만들지 않는다.
import { spawnSync } from 'node:child_process';
import { existsSync, mkdtempSync, readFileSync, readdirSync, rmSync, writeFileSync } from 'node:fs';
import { availableParallelism, tmpdir } from 'node:os';
import { join } from 'node:path';
import * as ort from 'onnxruntime-web';
import { PLAIN, SUPERTONIC, TONE } from '../src/config/voice.ts';
import type { Line, Scene } from '../src/director.ts';
import { cleanText, lilt, mixRows, parseMix, splitText, toIds } from '../src/voice/text.ts';

const ROOT = join(import.meta.dirname, '..');
const MODEL = join(ROOT, 'models/supertonic-3');
const OUT = join(ROOT, 'godot/modules/voice');
const args = process.argv.slice(2);
const option = (name: string) => (args.includes(name) ? args[args.indexOf(name) + 1] : undefined);

export type Phrase = { id: string; place: 'campus' | 'office'; when: string; time?: string; level?: number[]; text: string; emotion: string; motion: string };

// 한 장면의 여러 한마디 가운데 하나를 고르는 'ambient'만 쓴다. 빈칸({note} 등)이 있으면 미리 만들 수 없다
export function phrasesOf(scenes: Scene[], place: Phrase['place']): Phrase[] {
  const count: Record<string, number> = {};
  return scenes.filter((s) => s.type === 'ambient').flatMap((scene) => {
    const when = [scene.trigger].flat()[0] as string;
    const need = (scene.when ?? {}) as { time?: string; onlyLevel?: number | number[] };
    return ((scene as { variants?: Line[] }).variants ?? []).filter(([, text]) => !/[{}]/.test(text)).map(([emotion, text, motion]) => {
      count[when] = (count[when] ?? 0) + 1;
      return {
        id: `${place}_${when}_${String(count[when]).padStart(2, '0')}`, place, when,
        ...(need.time && { time: need.time }), ...(need.onlyLevel !== undefined && { level: [need.onlyLevel].flat() }),
        text, emotion, motion: motion ?? 'none',
      };
    });
  });
}

type Saved = { data: unknown[]; dims: number[] };
type Net = Record<'duration_predictor' | 'text_encoder' | 'vector_estimator' | 'vocoder', ort.InferenceSession>;

// 같은 문구는 언제 만들어도 같은 소리가 나게 난수를 고정한다(mulberry32)
function randomOf(text: string): () => number {
  let seed = [...text].reduce((h, c) => Math.imul(h ^ c.codePointAt(0)!, 16777619) >>> 0, 2166136261);
  return () => {
    seed = (seed + 0x6d2b79f5) >>> 0;
    let t = Math.imul(seed ^ (seed >>> 15), seed | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

async function speaker(voice: string) {
  ort.env.logLevel = 'error';
  ort.env.wasm.numThreads = Math.max(2, Math.floor(availableParallelism() / 2));
  const read = (path: string) => JSON.parse(readFileSync(join(MODEL, path), 'utf8'));
  const config = read('onnx/tts.json') as { ae: { sample_rate: number; base_chunk_size: number }; ttl: { chunk_compress_factor: number; latent_dim: number } };
  const indexer = read('onnx/unicode_indexer.json') as number[];
  const net = {} as Net;
  for (const name of ['duration_predictor', 'text_encoder', 'vector_estimator', 'vocoder'] as const)
    net[name] = await ort.InferenceSession.create(readFileSync(join(MODEL, 'onnx', `${name}.onnx`)), { executionProviders: ['wasm'] });
  const run = async (name: keyof Net, feeds: Record<string, ort.Tensor>) => Object.values(await net[name].run(feeds))[0];
  const saved = parseMix(voice).map(({ voice: v, weight }) => ({ weight, file: read(`voice_styles/${v}.json`) as { style_ttl: Saved; style_dp: Saved } }));
  const mix = (name: 'style_ttl' | 'style_dp') => {
    const { dims } = saved[0].file[name];
    const values = saved.map(({ weight, file }) => ({ weight, values: Float32Array.from(file[name].data.flat(Infinity) as number[]) }));
    return new ort.Tensor('float32', saved.length > 1 ? mixRows(values, dims[2]) : values[0].values, dims);
  };
  const [ttl, dp] = [mix('style_ttl'), mix('style_dp')];
  const ones = (n: number) => new ort.Tensor('float32', new Float32Array(n).fill(1), [1, 1, n]);
  const one = (value: number) => new ort.Tensor('float32', [value], [1]);

  const sentence = async (text: string, speed: number, random: () => number): Promise<Float32Array> => {
    const ids = toIds(text, SUPERTONIC.lang, indexer);
    const text_ids = new ort.Tensor('int64', BigInt64Array.from(ids, BigInt), [1, ids.length]);
    const text_mask = ones(ids.length);
    const seconds = Number((await run('duration_predictor', { text_ids, style_dp: dp, text_mask })).data[0]) / speed;
    const text_emb = await run('text_encoder', { text_ids, style_ttl: ttl, text_mask });
    const samples = Math.floor(seconds * config.ae.sample_rate);
    const length = Math.ceil(samples / (config.ae.base_chunk_size * config.ttl.chunk_compress_factor));
    const depth = config.ttl.latent_dim * config.ttl.chunk_compress_factor;
    const gauss = () => Math.sqrt(-2 * Math.log(1 - random())) * Math.cos(2 * Math.PI * random());
    let latent: ort.Tensor = new ort.Tensor('float32', Float32Array.from({ length: depth * length }, gauss), [1, depth, length]);
    const latent_mask = ones(length);
    for (let step = 0; step < SUPERTONIC.steps; step++)
      latent = await run('vector_estimator', { noisy_latent: latent, text_emb, style_ttl: ttl, text_mask, latent_mask, current_step: one(step), total_step: one(SUPERTONIC.steps) });
    return (await run('vocoder', { latent })).data.slice(0, samples) as Float32Array;
  };
  return { rate: config.ae.sample_rate, sentence };
}

// 웹은 재생 속도로 높낮이를 바꾼다(lift와 lilt). 여기서는 같은 곡선으로 다시 뽑아 파일에 굳힌다
export function bend(wave: Float32Array, rate: number, lift: number, sweet: number): Float32Array {
  const points = sweet ? lilt(wave, rate * lift, sweet) : [];
  const speedAt = (t: number) => {
    const i = points.findIndex(([at]) => at > t);
    if (i < 0) return points.at(-1)?.[1] ?? 1;
    if (i === 0) return 1;
    const [[t0, v0], [t1, v1]] = [points[i - 1], points[i]];
    return v0 + ((v1 - v0) * (t - t0)) / (t1 - t0);
  };
  const out: number[] = [];
  for (let at = 0; at < wave.length - 1; at += lift * speedAt(out.length / rate)) {
    const i = Math.floor(at);
    out.push(wave[i] + (wave[i + 1] - wave[i]) * (at - i));
  }
  return Float32Array.from(out);
}

function wav(wave: Float32Array, rate: number): Buffer {
  const b = Buffer.alloc(44 + wave.length * 2);
  b.write('RIFF', 0); b.writeUInt32LE(36 + wave.length * 2, 4); b.write('WAVEfmt ', 8); b.writeUInt32LE(16, 16); b.writeUInt16LE(1, 20); b.writeUInt16LE(1, 22);
  b.writeUInt32LE(rate, 24); b.writeUInt32LE(rate * 2, 28); b.writeUInt16LE(2, 32); b.writeUInt16LE(16, 34); b.write('data', 36); b.writeUInt32LE(wave.length * 2, 40);
  wave.forEach((v, i) => b.writeInt16LE(Math.round(Math.max(-1, Math.min(1, v)) * 32767), 44 + i * 2));
  return b;
}

async function main(): Promise<void> {
  const scenes = (place: string) => (JSON.parse(readFileSync(join(ROOT, `godot/app/data/story_${place}.json`), 'utf8')) as { scenes: Scene[] }).scenes;
  const phrases = [...phrasesOf(scenes('campus'), 'campus'), ...phrasesOf(scenes('office'), 'office')];
  if (args.includes('--list')) return console.log(phrases.map((p) => `${p.id.padEnd(24)} ${p.emotion.padEnd(10)} ${p.text}`).join('\n'));
  const id = option('--voice') ?? SUPERTONIC.voices[0].id;
  const voice = SUPERTONIC.voices.find((v) => v.id === id);
  if (!voice) throw new Error(`없는 목소리: ${id}. 있는 것: ${SUPERTONIC.voices.map((v) => v.id).join(', ')}`);
  if (!existsSync(join(MODEL, 'onnx/vocoder.onnx'))) throw new Error(`음성 모델이 없다: ${MODEL}`);
  // 지금 소리를 만드는 곳은 대학교뿐이다. 회사는 글자로만 말한다
  const wanted = phrases.filter((p) => p.place === 'campus' && p.id.startsWith(option('--only') ?? ''));
  const work = mkdtempSync(join(tmpdir(), 'seatmate-voice-'));
  const todo = wanted.filter((p) => args.includes('--force') || !existsSync(join(OUT, 'clips', `${p.id}.ogg`)));
  const { rate, sentence } = todo.length ? await speaker(voice.style) : { rate: 0, sentence: null };
  for (const p of todo) {
    const tone = TONE[p.emotion as keyof typeof TONE] ?? PLAIN;
    const random = randomOf(p.id + p.text);
    const parts: Float32Array[] = [];
    for (const [i, piece] of splitText(cleanText(p.text), SUPERTONIC.longest).entries()) {
      if (i) parts.push(new Float32Array(Math.round(SUPERTONIC.pause * rate)));
      parts.push(await sentence!(tone.tag && !i ? `<${tone.tag}> ${piece}` : piece, (SUPERTONIC.speed * tone.speed) / voice.lift, random));
    }
    const whole = new Float32Array(parts.reduce((n, x) => n + x.length, 0));
    let at = 0;
    for (const part of parts) { whole.set(part, at); at += part.length; }
    const from = join(work, `${p.id}.wav`);
    writeFileSync(from, wav(bend(whole, rate, voice.lift, voice.sweet), rate));
    // 앞뒤의 빈 소리를 자르고 크기를 고르게 맞춘다. Godot은 Ogg Vorbis를 읽는다
    const r = spawnSync('ffmpeg', ['-v', 'error', '-y', '-i', from, '-af', 'silenceremove=start_periods=1:start_threshold=-50dB,areverse,silenceremove=start_periods=1:start_threshold=-50dB,areverse,loudnorm=I=-18:TP=-2:LRA=7,apad=pad_dur=0.08', '-ac', '2', '-ar', '44100', '-c:a', 'vorbis', '-strict', '-2', '-q:a', '3', join(OUT, 'clips', `${p.id}.ogg`)], { encoding: 'utf8' });
    if (r.status) throw new Error(`ffmpeg: ${r.stderr || r.error}`);
    console.log(`${p.id}  ${(whole.length / rate / voice.lift).toFixed(1)}초  ${p.text}`);
  }
  rmSync(work, { recursive: true, force: true });
  const made = new Set(readdirSync(join(OUT, 'clips')).filter((f) => f.endsWith('.ogg')).map((f) => f.slice(0, -4)));
  writeFileSync(join(OUT, 'data/phrases.json'), `${JSON.stringify({ note: 'scripts/voice-clips.ts가 만든다. 손으로 고치지 않는다', voice: { model: 'Supertonic 3', id: voice.id, style: voice.style }, phrases: phrases.map((p) => ({ ...p, clip: made.has(p.id) ? `${p.id}.ogg` : '' })) }, null, 1)}\n`);
  console.log(`문구 ${phrases.length}개, 소리 ${made.size}개`);
}

if (process.argv[1] === import.meta.filename) await main();

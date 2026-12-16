// Supertonic 3를 돌리는 곳. 화면이 멈추지 않게 워커에서 계산한다.
// 순서: 글자 → 말 길이(duration) → 글의 뜻(text encoder) → 잡음을 여러 번 다듬기(vector estimator) → 소리(vocoder)
import * as ort from 'onnxruntime-web/webgpu';
import wasm from 'onnxruntime-web/ort-wasm-simd-threaded.asyncify.wasm?url';
import { cleanText, mixRows, parseMix, splitText, toIds } from './text.ts';

export type Job = { text: string; voice: string; speed: number; tag?: string };
export type Ask =
  | { type: 'load'; base: string; lang: string; steps: number; longest: number; pause: number; warm: string; voice: string }
  | { type: 'make'; id: number; job: Job }
  | { type: 'cancel'; id: number };
export type Tell =
  | { type: 'progress'; ratio: number }
  | { type: 'ready' }
  | { type: 'broken'; message: string }
  | { type: 'made'; id: number; wave: Float32Array<ArrayBuffer> | null; rate: number };

const tell = (message: Tell, transfer: Transferable[] = []) => postMessage(message, { transfer });
ort.env.wasm.wasmPaths = { wasm };
ort.env.logLevel = 'error';

const FILES = ['duration_predictor', 'text_encoder', 'vector_estimator', 'vocoder'] as const;
type Config = { ae: { sample_rate: number; base_chunk_size: number }; ttl: { chunk_compress_factor: number; latent_dim: number } };
type Style = { ttl: ort.Tensor; dp: ort.Tensor };
let options: Extract<Ask, { type: 'load' }>;
let config: Config;
let indexer: number[];
let net: Record<(typeof FILES)[number], ort.InferenceSession>;
const styles = new Map<string, Promise<Style>>();

async function get(path: string): Promise<Response> {
  const res = await fetch(options.base + path);
  if (!res.ok) throw new Error(`${path} ${res.status}`);
  return res;
}

async function load() {
  // CPU로는 대사 하나에 5초가 넘게 걸려 대화에 쓸 수 없다
  if (!(await navigator.gpu?.requestAdapter())) throw new Error('no_webgpu');
  [config, indexer] = await Promise.all([get('onnx/tts.json').then((r) => r.json()), get('onnx/unicode_indexer.json').then((r) => r.json())]);
  const replies = await Promise.all(FILES.map((name) => get(`onnx/${name}.onnx`)));
  const total = replies.reduce((sum, r) => sum + Number(r.headers.get('content-length')), 0);
  let done = 0;
  const models = await Promise.all(
    replies.map(async (r) => {
      const bytes = new Uint8Array(Number(r.headers.get('content-length')));
      let at = 0;
      for await (const part of r.body!) {
        bytes.set(part, at);
        at += part.length;
        done += part.length;
        tell({ type: 'progress', ratio: (done / total) * 0.9 });
      }
      return bytes;
    }),
  );
  const made: ort.InferenceSession[] = [];
  for (const model of models) made.push(await ort.InferenceSession.create(model, { executionProviders: ['webgpu'], graphOptimizationLevel: 'all' }));
  net = Object.fromEntries(FILES.map((name, i) => [name, made[i]])) as typeof net;
  await make({ text: options.warm, voice: options.voice, speed: 1 }, () => false); // 첫 대사가 늦지 않게 한 번 돌려 둔다
  tell({ type: 'ready' });
}

type Saved = { data: unknown[]; dims: number[] };
async function readStyle(id: string): Promise<Style> {
  const parts = await Promise.all(
    parseMix(id).map(async ({ voice, weight }) => ({ weight, saved: (await (await get(`voice_styles/${voice}.json`)).json()) as { style_ttl: Saved; style_dp: Saved } })),
  );
  const mix = (name: 'style_ttl' | 'style_dp') => {
    const { dims } = parts[0].saved[name];
    const values = parts.map(({ weight, saved }) => ({ weight, values: Float32Array.from(saved[name].data.flat(Infinity) as number[]) }));
    return new ort.Tensor('float32', parts.length > 1 ? mixRows(values, dims[2]) : values[0].values, dims);
  };
  return { ttl: mix('style_ttl'), dp: mix('style_dp') };
}

const styleOf = (id: string) => {
  let style = styles.get(id);
  if (!style) {
    style = readStyle(id);
    style.catch(() => styles.delete(id));
    styles.set(id, style);
  }
  return style;
};

const ones = (n: number) => new ort.Tensor('float32', new Float32Array(n).fill(1), [1, 1, n]);
const one = (value: number) => new ort.Tensor('float32', [value], [1]);
const gauss = () => Math.sqrt(-2 * Math.log(1 - Math.random())) * Math.cos(2 * Math.PI * Math.random());
const run = async (name: keyof typeof net, feeds: Record<string, ort.Tensor>) => Object.values(await net[name].run(feeds))[0];

async function sentence(text: string, { ttl, dp }: Style, speed: number, stale: () => boolean): Promise<Float32Array | null> {
  const ids = toIds(text, options.lang, indexer);
  const text_ids = new ort.Tensor('int64', BigInt64Array.from(ids, BigInt), [1, ids.length]);
  const text_mask = ones(ids.length);
  const seconds = Number((await run('duration_predictor', { text_ids, style_dp: dp, text_mask })).data[0]) / speed;
  const text_emb = await run('text_encoder', { text_ids, style_ttl: ttl, text_mask });

  const { sample_rate, base_chunk_size } = config.ae;
  const { chunk_compress_factor, latent_dim } = config.ttl;
  const samples = Math.floor(seconds * sample_rate);
  const length = Math.ceil(samples / (base_chunk_size * chunk_compress_factor));
  const depth = latent_dim * chunk_compress_factor;
  let latent: ort.Tensor = new ort.Tensor('float32', Float32Array.from({ length: depth * length }, gauss), [1, depth, length]);
  const latent_mask = ones(length);
  for (let step = 0; step < options.steps; step++) {
    if (stale()) return null;
    latent = await run('vector_estimator', { noisy_latent: latent, text_emb, style_ttl: ttl, text_mask, latent_mask, current_step: one(step), total_step: one(options.steps) });
  }
  return (await run('vocoder', { latent })).data.slice(0, samples) as Float32Array;
}

async function make({ text, voice, speed, tag }: Job, stale: () => boolean): Promise<Float32Array<ArrayBuffer> | null> {
  const style = await styleOf(voice);
  const parts: Float32Array[] = [];
  const pieces = splitText(cleanText(text), options.longest);
  for (const [i, piece] of pieces.entries()) {
    const part = await sentence(tag && i === 0 ? `<${tag}> ${piece}` : piece, style, speed, stale);
    if (!part) return null;
    if (i) parts.push(new Float32Array(Math.round(options.pause * config.ae.sample_rate)));
    parts.push(part);
  }
  const wave = new Float32Array(parts.reduce((sum, p) => sum + p.length, 0));
  let at = 0;
  for (const part of parts) {
    wave.set(part, at);
    at += part.length;
  }
  return wave;
}

// 한 번에 하나씩 만든다. 취소된 것은 건너뛴다
let queue: Promise<unknown> = Promise.resolve();
const waiting = new Set<number>();
onmessage = ({ data }: MessageEvent<Ask>) => {
  if (data.type === 'load') {
    options = data;
    queue = load().catch((error) => tell({ type: 'broken', message: String(error) }));
  } else if (data.type === 'cancel') waiting.delete(data.id);
  else {
    const { id, job } = data;
    waiting.add(id);
    queue = queue.then(async () => {
      let wave: Float32Array<ArrayBuffer> | null = null;
      try {
        if (waiting.has(id)) wave = await make(job, () => !waiting.has(id));
      } catch (error) {
        console.error('[voice]', error);
      }
      waiting.delete(id);
      tell({ type: 'made', id, wave, rate: config?.ae.sample_rate ?? 0 }, wave ? [wave.buffer] : []);
    });
  }
};

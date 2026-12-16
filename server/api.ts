// /api/* 한 곳. 개발 서버(Vite)와 실제 서버가 같은 코드를 쓴다.
import { createReadStream } from 'node:fs';
import { stat } from 'node:fs/promises';
import type { IncomingMessage, ServerResponse } from 'node:http';
import { extname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { createCompanion } from './companion.ts';
import { Conflict, createStore, type Store } from './data.ts';
import { HttpError, checkOrigin, createChatHandler, readJson, send } from './handler.ts';

const DATA_DIR = fileURLToPath(new URL('../data', import.meta.url));
const VOICE_DIR = fileURLToPath(new URL('../models/supertonic-3', import.meta.url));
const VOICE_FILE = /^(onnx|voice_styles)\/\w+\.(onnx|json)$/; // 이 모양의 파일만 보낸다
const MAX_DATA = 8_000_000;
const AUDIO_TYPES: Record<string, string> = { '.mp3': 'audio/mpeg', '.m4a': 'audio/mp4', '.ogg': 'audio/ogg', '.wav': 'audio/wav', '.flac': 'audio/flac' };

type Handler = (req: IncomingMessage, res: ServerResponse) => Promise<unknown>;
type Options = { store?: Store; chat?: Handler };

export function createApi({ store = createStore(DATA_DIR), chat = createChatHandler({ companion: createCompanion() }) }: Options = {}): Handler {
  async function data(req: IncomingMessage, res: ServerResponse) {
    if (req.method === 'GET') {
      const [saved, tracks] = await Promise.all([store.read(), store.tracks()]);
      return send(res, 200, { ...saved, tracks });
    }
    checkOrigin(req, 'PUT');
    const body = (await readJson(req, MAX_DATA)) as { rev?: unknown; data?: { version?: unknown }; forget?: unknown } | null;
    if (!Number.isInteger(body?.rev) || body?.data?.version !== 1) throw new HttpError(400, 'bad_request');
    send(res, 200, { rev: await store.write(body.rev as number, body.data as never, body.forget === true) });
  }

  // 목소리 모델. 화면이 내려받아 브라우저 안에서 돌린다
  async function voice(req: IncomingMessage, res: ServerResponse, name: string) {
    if (req.method !== 'GET') throw new HttpError(405, 'bad_request');
    const path = VOICE_FILE.test(name) ? join(VOICE_DIR, name) : null;
    const info = path ? await stat(path).catch(() => null) : null;
    if (!path || !info?.isFile()) throw new HttpError(404, 'not_found');
    const type = name.endsWith('.json') ? 'application/json' : 'application/octet-stream';
    res.writeHead(200, { 'Content-Type': type, 'Content-Length': info.size, 'Cache-Control': 'no-cache', 'X-Content-Type-Options': 'nosniff' });
    const file = createReadStream(path);
    res.on('close', () => file.destroy());
    file.on('error', () => res.destroy()).pipe(res);
  }

  // 원하는 위치부터 재생하려면 파일 일부만 보낼 수 있어야 한다
  async function music(req: IncomingMessage, res: ServerResponse, name: string) {
    if (req.method !== 'GET' && req.method !== 'HEAD') throw new HttpError(405, 'bad_request');
    const path = await store.trackPath(name);
    const info = path ? await stat(path).catch(() => null) : null;
    if (!path || !info?.isFile()) throw new HttpError(404, 'not_found');
    const headers = { 'Content-Type': AUDIO_TYPES[extname(path).toLowerCase()], 'Accept-Ranges': 'bytes', 'Cache-Control': 'no-cache', 'X-Content-Type-Options': 'nosniff' };
    const range = /^bytes=(\d*)-(\d*)$/.exec(req.headers.range ?? '');
    let [start, end] = [0, info.size - 1];
    if (range && (range[1] || range[2])) {
      if (range[1]) [start, end] = [Number(range[1]), range[2] ? Math.min(Number(range[2]), end) : end];
      else start = Math.max(0, info.size - Number(range[2]));
      if (start > end) return void res.writeHead(416, { 'Content-Range': `bytes */${info.size}` }).end();
      res.writeHead(206, { ...headers, 'Content-Range': `bytes ${start}-${end}/${info.size}`, 'Content-Length': end - start + 1 });
    } else res.writeHead(200, { ...headers, 'Content-Length': info.size });
    if (req.method === 'HEAD' || !info.size) return void res.end();
    const file = createReadStream(path, { start, end });
    res.on('close', () => file.destroy());
    file.on('error', () => res.destroy()).pipe(res);
  }

  return async (req, res) => {
    try {
      const { pathname } = new URL(req.url ?? '/', 'http://localhost');
      if (pathname === '/api/chat') return await chat(req, res);
      if (pathname === '/api/data') return await data(req, res);
      if (pathname.startsWith('/api/music/')) return await music(req, res, decodeURIComponent(pathname.slice('/api/music/'.length)));
      if (pathname.startsWith('/api/voice/')) return await voice(req, res, pathname.slice('/api/voice/'.length));
      throw new HttpError(404, 'not_found');
    } catch (error) {
      if (error instanceof Conflict) return send(res, 409, error.current);
      if (error instanceof HttpError) return send(res, error.status, { error: error.code });
      if (error instanceof URIError) return send(res, 400, { error: 'bad_request' });
      console.error('[api]', error instanceof Error ? error.message : error);
      send(res, 500, { error: 'server_error' });
    }
  };
}

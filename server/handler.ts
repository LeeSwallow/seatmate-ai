import type { IncomingMessage, ServerResponse } from 'node:http';
import { classify, type Companion } from './companion.ts';
import { InvalidRequest } from './prompt.ts';

const MAX_BODY = 100_000;

export class HttpError extends Error {
  status: number;
  code: string;
  retryAfter?: number;
  constructor(status: number, code: string, retryAfter?: number) {
    super(code);
    this.status = status;
    this.code = code;
    this.retryAfter = retryAfter;
  }
}

export function send(res: ServerResponse, status: number, body: unknown, headers: Record<string, string> = {}) {
  if (res.writableEnded || res.destroyed) return;
  res.writeHead(status, { 'Content-Type': 'application/json; charset=utf-8', 'Cache-Control': 'no-store', ...headers });
  res.end(JSON.stringify(body));
}

export async function readJson(req: IncomingMessage, max = MAX_BODY): Promise<unknown> {
  const chunks: Buffer[] = [];
  let size = 0;
  for await (const chunk of req) {
    size += chunk.length;
    if (size > max) throw new HttpError(413, 'too_large');
    chunks.push(chunk);
  }
  try {
    return JSON.parse(Buffer.concat(chunks).toString('utf8'));
  } catch {
    throw new HttpError(400, 'bad_request');
  }
}

// 버그나 무한 반복으로 비용이 새는 것을 막는 한도
export function createLimiter({ perMinute = 20, perDay = 300, now = Date.now } = {}) {
  let recent: number[] = [];
  let day = '';
  let count = 0;
  return () => {
    const t = now();
    const today = new Date(t).toDateString();
    if (today !== day) [day, count] = [today, 0];
    recent = recent.filter((at) => t - at < 60_000);
    if (count >= perDay) throw new HttpError(429, 'daily_limit');
    if (recent.length >= perMinute) throw new HttpError(429, 'busy', Math.ceil((60_000 - (t - recent[0])) / 1000));
    recent.push(t);
    count += 1;
  };
}

// 다른 웹사이트가 이 주소로 요청을 보내 내 API 비용을 쓰지 못하게 한다
export function checkOrigin(req: IncomingMessage, method = 'POST') {
  if (req.method !== method) throw new HttpError(405, 'bad_request');
  if (!req.headers['content-type']?.startsWith('application/json')) throw new HttpError(415, 'bad_request');
  const { origin, host } = req.headers;
  if (!origin) return;
  if (!URL.canParse(origin) || new URL(origin).host !== host) throw new HttpError(403, 'forbidden');
}

type Options = { companion: Companion; limit?: () => void };

export function createChatHandler({ companion, limit = createLimiter({ perDay: Number(process.env.COMPANION_DAILY_LIMIT) || 300 }) }: Options) {
  return async function handleChat(req: IncomingMessage, res: ServerResponse): Promise<void> {
    const abort = new AbortController();
    // 사용자가 떠나거나 새 말을 걸면 진행 중인 AI 호출도 멈춘다
    res.on('close', () => {
      if (!res.writableEnded) abort.abort();
    });
    try {
      checkOrigin(req);
      const body = await readJson(req);
      limit();
      send(res, 200, await companion(body, { signal: abort.signal }));
    } catch (error) {
      if (error instanceof InvalidRequest) return send(res, 400, { error: 'bad_request' });
      const known = error instanceof HttpError ? error : classify(error);
      if (known.code === 'api_error') console.error('[chat]', error instanceof Error ? error.message : error);
      const retryAfter = known instanceof HttpError ? known.retryAfter : undefined;
      send(res, known.status, { error: known.code }, retryAfter ? { 'Retry-After': String(retryAfter) } : {});
    }
  };
}

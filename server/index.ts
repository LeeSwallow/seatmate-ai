// 빌드한 화면과 AI API를 함께 제공하는 서버: npm run build && npm start
import './env.ts';
import { createReadStream } from 'node:fs';
import { stat } from 'node:fs/promises';
import { createServer, type IncomingMessage, type ServerResponse } from 'node:http';
import { extname, join, normalize, sep } from 'node:path';
import { fileURLToPath } from 'node:url';
import { createApi } from './api.ts';

const ROOT = fileURLToPath(new URL('../dist', import.meta.url));
const PORT = Number(process.env.PORT) || 4173;
const TYPES: Record<string, string> = {
  '.html': 'text/html; charset=utf-8',
  '.js': 'text/javascript; charset=utf-8',
  '.css': 'text/css; charset=utf-8',
  '.vrm': 'model/gltf-binary',
  '.wasm': 'application/wasm',
};
const HOSTS = new Set([`localhost:${PORT}`, `127.0.0.1:${PORT}`]);

const api = createApi();

async function serveFile(req: IncomingMessage, res: ServerResponse) {
  const { pathname } = new URL(req.url ?? '/', 'http://localhost');
  const path = normalize(join(ROOT, pathname === '/' ? 'index.html' : decodeURIComponent(pathname)));
  if (!path.startsWith(ROOT + sep)) return res.writeHead(404).end();
  const info = await stat(path).catch(() => null);
  if (!info?.isFile()) return res.writeHead(404).end();

  const etag = `"${info.size}-${Math.floor(info.mtimeMs)}"`;
  const headers = {
    ETag: etag,
    'Content-Type': TYPES[extname(path)] ?? 'application/octet-stream',
    // 이름에 해시가 붙은 파일은 오래 보관하고, 캐릭터와 HTML은 매번 바뀌었는지만 확인한다
    'Cache-Control': pathname.startsWith('/assets/') ? 'public, max-age=31536000, immutable' : 'no-cache',
    'X-Content-Type-Options': 'nosniff',
    'Referrer-Policy': 'no-referrer',
    // VRM 안의 텍스처를 blob 주소로 읽는다
    'Content-Security-Policy': "default-src 'self'; script-src 'self' 'wasm-unsafe-eval'; img-src 'self' blob: data:; connect-src 'self' blob: data:; style-src 'self' 'unsafe-inline'; frame-ancestors 'none'",
  };
  if (req.headers['if-none-match'] === etag) return res.writeHead(304, headers).end();
  res.writeHead(200, { ...headers, 'Content-Length': info.size });
  if (req.method === 'HEAD') return res.end();
  createReadStream(path).on('error', () => res.destroy()).pipe(res);
}

const server = createServer((req, res) => {
  if (!HOSTS.has(req.headers.host ?? '')) return res.writeHead(403).end();
  if (req.url?.startsWith('/api/')) return void api(req, res);
  if (req.method !== 'GET' && req.method !== 'HEAD') return res.writeHead(405).end();
  serveFile(req, res).catch(() => (res.headersSent ? res.destroy() : res.writeHead(400).end()));
});

// 내 컴퓨터에서만 접속할 수 있다
server.listen(PORT, '127.0.0.1', () => console.log(`http://localhost:${PORT}`));

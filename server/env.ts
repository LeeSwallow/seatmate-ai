import { existsSync } from 'node:fs';
import { fileURLToPath } from 'node:url';

// .env의 API 키는 서버에서만 읽는다. 브라우저로는 전달되지 않는다.
const file = fileURLToPath(new URL('../.env', import.meta.url));
if (existsSync(file)) process.loadEnvFile(file);
if (!process.env.ANTHROPIC_API_KEY?.trim()) delete process.env.ANTHROPIC_API_KEY;

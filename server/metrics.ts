import { appendFile, mkdir } from 'node:fs/promises';
import { dirname } from 'node:path';
import { fileURLToPath } from 'node:url';

export type CallLog = {
  at: string;
  prompt: string;
  model: string;
  kind: string;
  ms: number;
  ok: boolean;
  error?: string;
  servedBy?: string;
  input?: number;
  output?: number;
  cacheRead?: number;
  cacheWrite?: number;
  cost?: number | null;
  emotion?: string;
  gesture?: string;
  length?: number;
  remembered?: boolean;
  actions?: string[];
  safety?: string;
};

export const LOG_FILE = fileURLToPath(new URL('../logs/ai-calls.jsonl', import.meta.url));

// 100만 토큰당 달러. 가격이 바뀌면 여기만 고친다. 표에 없는 모델은 비용을 계산하지 않는다.
const PRICES: Record<string, { input: number; output: number; cacheRead: number; cacheWrite: number }> = {
  'claude-opus-5-5': { input: 4, output: 20, cacheRead: 0.2, cacheWrite: 5 },
  'claude-sonnet-5-5': { input: 2, output: 10, cacheRead: 0.1, cacheWrite: 2.5 },
};

export function estimateCost({ servedBy = '', input = 0, output = 0, cacheRead = 0, cacheWrite = 0 }: Partial<CallLog>) {
  const p = PRICES[servedBy];
  if (!p) return null;
  return (input * p.input + output * p.output + cacheRead * p.cacheRead + cacheWrite * p.cacheWrite) / 1e6;
}

// 숫자만 남기고 대화 내용은 기록하지 않는다.
export async function recordCall(entry: CallLog) {
  try {
    await mkdir(dirname(LOG_FILE), { recursive: true });
    await appendFile(LOG_FILE, JSON.stringify(entry) + '\n');
  } catch (error) {
    console.error('[metrics]', (error as Error).message);
  }
}

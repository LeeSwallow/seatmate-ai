// AI 호출 기록 요약: npm run metrics
import { readFile } from 'node:fs/promises';
import { LOG_FILE, type CallLog } from '../server/metrics.ts';

const text = await readFile(LOG_FILE, 'utf8').catch(() => '');
const calls: CallLog[] = text.split('\n').filter(Boolean).map((l) => JSON.parse(l));
if (!calls.length) {
  console.log('아직 AI 호출 기록이 없습니다.');
  process.exit();
}

const percentile = (list: number[], p: number) => list.toSorted((a, b) => a - b)[Math.min(list.length - 1, Math.floor(list.length * p))];
const sum = (list: CallLog[], key: 'input' | 'cacheRead' | 'cacheWrite' | 'cost') => list.reduce((n, c) => n + (c[key] ?? 0), 0);
const count = (list: CallLog[], key: 'emotion' | 'error') => Object.entries(Object.groupBy(list, (c) => c[key] ?? '?')).map(([k, v]) => `${k} ${v?.length}`).join(', ');

console.table(
  Object.entries(Object.groupBy(calls, (c) => c.prompt)).map(([prompt, list = []]) => {
    const ok = list.filter((c) => c.ok);
    const tokensIn = sum(ok, 'input') + sum(ok, 'cacheRead') + sum(ok, 'cacheWrite');
    return {
      프롬프트: prompt,
      호출: list.length,
      '성공률(%)': Math.round((ok.length / list.length) * 100),
      '응답 중앙값(초)': ok.length ? percentile(ok.map((c) => c.ms), 0.5) / 1000 : null,
      '응답 95%(초)': ok.length ? percentile(ok.map((c) => c.ms), 0.95) / 1000 : null,
      '캐시 적중(%)': tokensIn ? Math.round((sum(ok, 'cacheRead') / tokensIn) * 100) : null,
      '추정 비용($)': Number(sum(list, 'cost').toFixed(4)),
    };
  }),
);
console.log('표정:', count(calls.filter((c) => c.ok), 'emotion') || '없음');
console.log('실패:', count(calls.filter((c) => !c.ok), 'error') || '없음');

// docs/requirements.md의 표에서 상태를 세어 맨 위 요약 표를 다시 쓴다.
// node scripts/requirements.ts         요약을 고친다
// node scripts/requirements.ts --check 요약이 표와 다르거나 끝나지 않은 줄이 있으면 1로 끝난다
import { readFileSync, writeFileSync } from 'node:fs'

const FILE = new URL('../docs/requirements.md', import.meta.url)
const STATES = ['완료', '부분', '진행', '대기', '사용자'] as const

const text = readFileSync(FILE, 'utf8')
const counts = new Map<string, number>(STATES.map((s) => [s, 0]))
const open: string[] = []

for (const line of text.split('\n')) {
  const cells = line.split('|').map((c) => c.trim())
  // 번호로 시작하는 줄만 요청이다: | 12 | ... |
  if (!/^\d+$/.test(cells[1] ?? '')) continue
  const state = cells.find((c) => (STATES as readonly string[]).includes(c))
  if (!state) throw new Error(`상태가 없는 줄: ${line}`)
  counts.set(state, counts.get(state)! + 1)
  if (state !== '완료') open.push(`#${cells[1]} ${state}`)
}

// 윈도우에서 꺼내면 줄 끝이 CRLF다. 그 줄바꿈을 그대로 따라야 요약 표를 찾고 다시 쓴다
const eol = text.includes('\r\n') ? '\r\n' : '\n'
const summary = ['| 상태 | 개수 |', '| --- | --- |', ...STATES.map((s) => `| ${s} | ${counts.get(s)} |`)].join(eol)
const next = text.replace(/\| 상태 \| 개수 \|\r?\n\| --- \| --- \|\r?\n(?:\|.*\|\r?\n)+/, summary + eol)

if (process.argv.includes('--check')) {
  const stale = next !== text
  console.log(STATES.map((s) => `${s} ${counts.get(s)}`).join(', '))
  if (stale) console.log('요약 표가 아래 표와 다르다: node scripts/requirements.ts')
  if (open.length) console.log(`끝나지 않은 요청 ${open.length}개: ${open.join(', ')}`)
  process.exit(stale || open.length ? 1 : 0)
}
writeFileSync(FILE, next)
console.log(STATES.map((s) => `${s} ${counts.get(s)}`).join(', '))

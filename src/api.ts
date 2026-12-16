import type { ChatRequest, ChatState, Reply, Turn } from '../shared/rules.ts';

export const AI_STATUS: Record<string, string> = {
  no_auth: 'AI가 연결되지 않아 기본 대사로 응답합니다. 설정 방법은 README를 참고하세요.',
  no_credit: 'API 크레딧이 부족하여 기본 대사로 응답합니다.',
  daily_limit: '일일 AI 대화 한도를 초과하여 기본 대사로 응답합니다.',
  busy: '요청이 많아 기본 대사로 응답했습니다. 잠시 후 다시 시도하세요.',
  slow: '응답 시간이 초과되어 기본 대사로 응답했습니다.',
  network: '네트워크 오류로 기본 대사로 응답했습니다.',
  default: '오류가 발생하여 기본 대사로 응답했습니다.',
};

let current: AbortController | null = null;

export function cancelChat() {
  current?.abort();
  current = null;
}

// 성공하면 Reply, 실패하면 { error }, 취소되면 null
export async function requestChat(history: Turn[], state: ChatState): Promise<Reply | { error: string } | null> {
  cancelChat();
  const controller = (current = new AbortController());
  try {
    const res = await fetch('/api/chat', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      signal: AbortSignal.any([controller.signal, AbortSignal.timeout(12_000)]),
      body: JSON.stringify({ history, state } satisfies ChatRequest),
    });
    const body = await res.json();
    return res.ok ? body : { error: body.error };
  } catch {
    return controller.signal.aborted ? null : { error: 'network' };
  } finally {
    if (current === controller) current = null;
  }
}

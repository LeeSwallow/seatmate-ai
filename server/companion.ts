import Anthropic from '@anthropic-ai/sdk';
import { cleanText, toCommand } from '../shared/commands.ts';
import { EMOTION_NAMES, GESTURE_NAMES, LIMITS, type Emotion, type Gesture, type Reply, type Safety } from '../shared/rules.ts';
import { FORMAT, PROMPT_VERSION, buildMessages, systemFor, tasksOf } from './prompt.ts';
import { estimateCost, recordCall, type CallLog } from './metrics.ts';

const TIMEOUT = 11_000; // 이보다 늦은 대답은 대화가 끊긴 느낌을 준다. 준비된 대사가 낫다
const MODEL = process.env.COMPANION_MODEL || 'claude-opus-5-5';

export type Companion = (body: unknown, options?: { signal?: AbortSignal }) => Promise<Reply>;
type Response = Anthropic.Beta.BetaMessage;

export class CompanionError extends Error {
  code: string;
  status: number;
  constructor(code: string, status: number) {
    super(code);
    this.code = code;
    this.status = status;
  }
}

export function classify(error: unknown): CompanionError {
  if (error instanceof CompanionError) return error;
  if (error instanceof Anthropic.APIUserAbortError) return new CompanionError('aborted', 499);
  if (error instanceof Anthropic.AuthenticationError || error instanceof Anthropic.PermissionDeniedError) return new CompanionError('no_auth', 401);
  if (error instanceof Anthropic.RateLimitError) return new CompanionError('busy', 429);
  if (error instanceof Anthropic.APIConnectionError) return new CompanionError('network', 504);
  if (error instanceof Anthropic.APIError) return new CompanionError(error.status === 402 || /credit balance/i.test(error.message) ? 'no_credit' : 'api_error', 502);
  // 인증 정보가 아예 없으면 SDK가 요청을 보내기 전에 일반 오류를 던진다
  if (error instanceof Error && /authentication method/i.test(error.message)) return new CompanionError('no_auth', 401);
  return new CompanionError('api_error', 502);
}

export function parseReply(response: Response, tasks: { id: string; text: string }[] = [], fromUser = true): Reply {
  if (response.stop_reason !== 'end_turn') throw new CompanionError(response.stop_reason === 'refusal' ? 'refusal' : 'no_reply', 502);
  // 대체 모델이 이어받았다면 그 이후의 글만 최종 답이다
  const start = response.content.findLastIndex((b) => b.type === 'fallback') + 1;
  const text = response.content.slice(start).filter((b) => b.type === 'text').map((b) => b.text).join('');
  let data: Record<string, unknown>;
  try {
    data = JSON.parse(text);
  } catch {
    throw new CompanionError('no_reply', 502);
  }
  const known = <T extends string>(names: readonly T[], value: unknown, fallback: T) => (names.includes(value as T) ? (value as T) : fallback);
  const list = (value: unknown) => (Array.isArray(value) ? value : []) as Record<string, unknown>[];
  const beats = list(data.beats)
    .map((b) => ({ text: cleanText(b?.text, LIMITS.text), emotion: known<Emotion>(EMOTION_NAMES, b?.emotion, 'neutral'), gesture: known<Gesture>(GESTURE_NAMES, b?.gesture, 'none') }))
    .filter((b) => b.text)
    .slice(0, LIMITS.beats);
  if (!beats.length) throw new CompanionError('no_reply', 502);
  const safety = known<Safety>(['ok', 'care', 'crisis'], data.safety, 'ok');
  // 힘든 순간에는 일을 시키지 않는다. 사건에 반응할 때는 묻지 않고 실행하지 않는다
  const actions = (safety === 'ok' ? list(data.actions) : []).flatMap((a) => {
    const command = toCommand(a?.type, a?.value, tasks);
    return command ? [{ command, asked: fromUser && a.asked === true }] : [];
  });
  return { safety, beats, actions: actions.slice(0, LIMITS.actions), memory: fromUser ? cleanText(data.memory, LIMITS.memory) : '' };
}

type Options = { client?: Anthropic; record?: (entry: CallLog) => unknown; timeout?: number };

export function createCompanion({ client, record = recordCall, timeout = TIMEOUT }: Options = {}): Companion {
  return async function reply(body, { signal } = {}) {
    const messages = buildMessages(body);
    const last = (body as { history: { role: string; event?: string }[] }).history.at(-1);
    const entry: CallLog = { at: new Date().toISOString(), prompt: PROMPT_VERSION, model: MODEL, kind: last?.event ?? 'chat', ms: 0, ok: false };
    const started = performance.now();
    const late = AbortSignal.timeout(timeout);
    try {
      client ??= new Anthropic();
      const response = await client.beta.messages.create(
        {
          model: MODEL,
          max_tokens: 4000,
          betas: ['server-side-fallback-2026-07-01'],
          fallbacks: 'default',
          system: [{ type: 'text', text: systemFor(body), cache_control: { type: 'ephemeral' } }],
          messages,
          output_config: { effort: 'low', format: FORMAT },
        },
        { signal: signal ? AbortSignal.any([signal, late]) : late, maxRetries: 1 },
      );
      const u = response.usage;
      Object.assign(entry, {
        servedBy: response.model,
        input: u.input_tokens,
        cacheRead: u.cache_read_input_tokens ?? 0,
        cacheWrite: u.cache_creation_input_tokens ?? 0,
        output: u.output_tokens,
      });
      entry.cost = estimateCost(entry);
      const result = parseReply(response, tasksOf((body as { state?: unknown }).state), last?.role === 'user');
      Object.assign(entry, { ok: true, emotion: result.beats[0].emotion, gesture: result.beats[0].gesture, length: result.beats.reduce((n, b) => n + b.text.length, 0), actions: result.actions.map((a) => a.command.type), safety: result.safety, remembered: Boolean(result.memory) });
      return result;
    } catch (error) {
      const known = late.aborted && !signal?.aborted ? new CompanionError('slow', 504) : classify(error);
      entry.error = known.code;
      throw known;
    } finally {
      entry.ms = Math.round(performance.now() - started);
      record(entry);
    }
  };
}

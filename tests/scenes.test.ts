import assert from 'node:assert/strict';
import { test } from 'node:test';
import { EMOTION_NAMES, GESTURE_NAMES, LEVELS, affectionFor, levelOf } from '../shared/rules.ts';
import { buildMessages } from '../server/prompt.ts';
import { CONDITIONS, RANK, REPEAT, TRIGGERS, canPlay, chooseScene, contextOf, type Context, type Line, type Trigger, type When } from '../src/director.ts';
import { recordFocus, restore } from '../src/store.ts';
import { CHAT_CLOSE, CHAT_FALLBACK, COMMAND_LINES, SCENES } from '../src/story.ts';

const at = (extra: Partial<Context> = {}): Context => ({ ...contextOf(restore(null), {}, new Date(2026, 5, 3, 14)), seen: {}, ...extra });
const pick = (trigger: Trigger, extra: Partial<Context>) => chooseScene(SCENES, trigger, at(extra))?.id;

test('모든 씬이 형식에 맞는다', () => {
  assert.equal(new Set(SCENES.map((s) => s.id)).size, SCENES.length);
  for (const s of SCENES) {
    for (const t of [s.trigger].flat()) assert.ok(TRIGGERS.includes(t), `${s.id}: ${t}`);
    assert.ok(RANK[s.type] && REPEAT[s.type], s.id);
    for (const key of Object.keys(s.when ?? {})) assert.ok(CONDITIONS[key as keyof When], `${s.id}: ${key}`);
    assert.ok(Boolean(s.beats) !== Boolean(s.variants), `${s.id}: beats와 variants 중 하나만`);
    assert.ok(!s.choices || s.choices.length === 2, `${s.id}: 선택지는 두 개`);
    if (s.ai) assert.doesNotThrow(() => buildMessages({ history: [{ role: 'event', event: s.ai, value: 1 }] }), s.id);
  }
});

test('모든 대사가 있는 표정과 몸짓을 쓰고 너무 길지 않다', () => {
  const lines: Line[] = [
    ...SCENES.flatMap((s) => [...(s.beats ?? s.variants ?? []), ...(s.choices ?? []).map((c): Line => [c.emotion, c.reply, c.gesture])]),
    ...Object.values(CHAT_FALLBACK).flat(),
    ...Object.values(CHAT_CLOSE).flat(),
    ...Object.values(COMMAND_LINES).flatMap((x) => [...x.polite, ...x.close, ...x.failed]),
  ];
  for (const [emotion, text, gesture = 'none'] of lines) {
    assert.ok(EMOTION_NAMES.includes(emotion), text);
    assert.ok(GESTURE_NAMES.includes(gesture), text);
    assert.ok(text.length > 0 && text.length <= 90, `${text.length}자: ${text}`);
  }
});

test('어떤 단계, 시간, 순간에도 나올 씬이 있다', () => {
  for (const trigger of TRIGGERS.filter((t) => t !== 'reveal')) // 쪽지는 결과가 있을 때만 펼친다
    for (let level = 1; level <= LEVELS.length; level++)
      for (const time of ['morning', 'day', 'sunset', 'night'] as const) {
        const seen = Object.fromEntries(SCENES.filter((s) => s.type !== 'ambient').map((s) => [s.id, at().day]));
        assert.ok(pick(trigger, { level, time, seen }), `${trigger} ${level}단계 ${time}`);
      }
});

test('감독은 쪽지 > 이야기 > 특별 > 평소 순으로 고른다', () => {
  const seen = { 'first-finish': 'x' };
  assert.equal(pick('complete', { promise: 'coffee', level: 2, seen }), 'promise-coffee');
  assert.equal(pick('complete', { level: 2, days: 2, minutes: 50, seen }), 'level-2');
  assert.equal(pick('complete', { level: 2, days: 1, minutes: 50, seen }), 'long-focus'); // 이야기는 날을 두고 나온다
  assert.equal(pick('complete', { minutes: 50, seen }), 'long-focus');
  assert.equal(pick('complete', { seen }), 'complete');
});

test('이야기는 한 번, 특별 씬은 하루 한 번만 나온다', () => {
  const day = at().day;
  const find = (id: string) => SCENES.find((s) => s.id === id)!;
  assert.equal(canPlay(find('first-hello'), at({ seen: { 'first-hello': '2020-01-01' } })), false);
  assert.equal(canPlay(find('long-focus'), at({ minutes: 50, seen: { 'long-focus': day } })), false);
  assert.equal(canPlay(find('long-focus'), at({ minutes: 50, seen: { 'long-focus': '2020-01-01' } })), true);
});

test('기념일과 오랜만에 온 날', () => {
  const seen = { 'first-hello': 'x' };
  assert.equal(pick('arrive', { date: '12-24', seen }), 'christmas');
  assert.equal(pick('arrive', { away: 5, seen }), 'comeback');
  assert.equal(pick('arrive', { seen }), 'arrive-day');
});

test('3단계부터 나오는 대사에는 존댓말이 섞이지 않는다', () => {
  const close = SCENES.filter((s) => s.id.endsWith('-3') || s.id.endsWith('-4'));
  assert.ok(close.length > 15);
  for (const s of close)
    for (const [, text] of [...(s.beats ?? s.variants ?? []), ...(s.choices ?? []).map((c): Line => [c.emotion, c.reply])]) assert.doesNotMatch(text, /(요|니다|세요|죠)[.?!,]/, `${s.id}: ${text}`);
});

test('3단계부터는 본 장면과 상관없이 존댓말 장면이 나오지 않는다', () => {
  const POLITE = /(요|니다|세요|죠)[.?!,]/;
  const ONCE = ['first-hello', 'first-finish', 'talk-casual', 'promise-coffee']; // 1단계에서 끝나거나 말을 놓는 장면
  const close = (id: string) => SCENES.some((s) => s.id === `${id}-3`);
  for (const s of SCENES) {
    // 매번 나오는 장면은 위에 적힌 반말 장면이 늘 먼저 나온다
    if (ONCE.includes(s.id) || s.type === 'ambient' || s.type === 'note' || (s.id === 'comeback' && close(s.id)) || Math.max(...[s.when?.onlyLevel ?? 3].flat()) < 3) continue;
    for (const [, text] of [...(s.beats ?? s.variants ?? []), ...(s.choices ?? []).map((c): Line => [c.emotion, c.reply])]) assert.doesNotMatch(text, POLITE, `${s.id}: ${text}`);
  }
  for (const lines of Object.values(CHAT_CLOSE)) for (const [, text] of lines) assert.doesNotMatch(text, POLITE, text);
});

test('쪽지는 하린이 틀리는 쪽에만 건다', () => {
  // 펼칠 때 대사가 승패만 보고 "틀렸다"고 말하므로, 맞는 쪽에 걸면 말이 거꾸로 된다
  for (const s of SCENES) for (const c of s.choices ?? []) if (c.note) assert.equal(c.note.pick, 'miss', s.id);
});

test('자리 표시는 아는 이름만 쓴다', () => {
  const allowed: Record<string, keyof When> = { note: 'result', leftover: 'leftover', memory: 'memory' };
  for (const s of SCENES)
    for (const [, text] of s.beats ?? s.variants ?? [])
      for (const [, key] of text.matchAll(/\{(\w+)\}/g)) assert.ok(s.when?.[allowed[key]], `${s.id}: {${key}}`);
});

test('예전 저장 값의 본 이벤트 목록을 이어받는다', () => {
  assert.ok(restore({ seen: ['first-hello'] }).seen['first-hello']);
});

test('속마음과 구도는 정한 만큼만 쓴다', () => {
  for (const s of SCENES) {
    const lines: Line[] = s.beats ?? s.variants ?? [];
    const mine = lines.filter(([, , , cue]) => cue?.who === 'me');
    assert.ok(mine.length <= 2, `${s.id}: 속마음은 두 번까지`);
    for (const [, text] of mine) {
      assert.ok(text.length <= 60, `${text.length}자: ${text}`);
      // 화자는 보고 들은 것만 말한다. 감정은 사용자가 정한다
      assert.doesNotMatch(text, /설렌|설렜|심장|가슴이|좋아한다|사랑|두근|기쁘|행복|질투/, `${s.id}: ${text}`);
    }
    if (s.beats) assert.notEqual(lines.at(-1)?.[3]?.who, 'me', `${s.id}: 마지막은 하린의 말`); // 선택지가 무엇에 대한 대답인지 알 수 있게
    assert.ok(lines.filter(([, , , cue]) => cue?.shot === 'eyes').length <= 1, `${s.id}: eyes는 한 번까지`);
    assert.ok(lines.filter(([, , , cue]) => cue?.cut === 'fade' || cue?.cut === 'light').length <= 1, `${s.id}: 화면을 덮는 전환은 한 번까지`);
    if (s.type === 'ambient') assert.ok(lines.every(([, , , cue]) => !cue?.shot && !cue?.cut && !cue?.who), `${s.id}: 평소 대사에는 연출을 쓰지 않는다`);
  }
});

// 하루에 두세 번 집중하는 사람에게 이야기가 어떻게 나오는지 실제 감독으로 돌려 본다
function diary(perDay: number, minutes: number, days: number, hour = 14) {
  let state = restore(null);
  const told: string[][] = [];
  const play = (trigger: Trigger, now: Date, extra: Partial<Context> = {}) => {
    const scene = chooseScene(SCENES, trigger, contextOf(state, extra, now));
    if (!scene) return;
    state.seen[scene.id] = contextOf(state, {}, now).day;
    if (scene.type === 'story') told.at(-1)!.push(scene.id);
    if (scene.choices) state.affection += Math.max(...scene.choices.map((c) => c.bonus ?? 1));
  };
  for (let d = 0; d < days; d++) {
    told.push([]);
    const now = new Date(2026, 2, 2 + d, hour);
    play('arrive', now);
    for (let n = 0; n < perDay; n++) {
      recordFocus(state, minutes, null, now);
      state.affection += affectionFor(minutes);
      play('complete', now, { minutes });
      play('breakEnd', now);
    }
  }
  return { told, level: levelOf(state.affection) };
}

test('꾸준히 하면 두 주 동안 거의 매일 새 이야기가 하나씩 나온다', () => {
  for (const [perDay, minutes] of [[2, 25], [3, 25], [2, 50]]) {
    const { told } = diary(perDay, minutes, 14);
    const fresh = told.filter((ids) => ids.length).length;
    assert.ok(fresh >= 10, `하루 ${perDay}번 ${minutes}분: ${fresh}일 ${JSON.stringify(told)}`);
  }
});

test('비밀은 순서대로 풀린다', () => {
  const order = diary(3, 25, 20).told.flat();
  const at = (id: string) => order.indexOf(id);
  assert.ok(at('talk-casual') < at('postit-secret-3') && at('postit-secret-3') < at('blank-postit-4') && at('blank-postit-4') < at('tease-me-4'), order.join(' '));
  assert.ok(at('tease-me-4') >= 0);
});

test('볼을 찌르면 발끈하고, 몸에 손대려 하면 웃거나 붉어지지 않고 거절한다', () => {
  for (let level = 1; level <= LEVELS.length; level++) {
    const of = (trigger: Trigger) => SCENES.filter((s) => s.trigger === trigger && [s.when?.onlyLevel ?? level].flat().includes(level)).flatMap((s) => s.variants ?? []);
    assert.ok(of('cheekMad').length && of('cheekMad').every(([emotion]) => emotion === 'huffy'));
    assert.ok(of('refuse').length && of('refuse').every(([emotion]) => emotion === 'firm'));
  }
});

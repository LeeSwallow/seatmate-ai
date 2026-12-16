import assert from 'node:assert/strict';
import { test } from 'node:test';
import { parseCommand, splitWhen, toCommand } from '../shared/commands.ts';
import { tasksAloud } from '../src/story.ts';

const NOW = new Date(2026, 11, 16, 10); // 수요일
const tasks = [{ id: 'a1', text: '분기 보고서' }, { id: 'b2', text: '회의 자료 정리' }];
const parse = (text: string) => parseCommand(text, tasks, NOW);

test('할 일 앞의 날짜와 시각을 떼어 낸다', () => {
  const cases: [string, object][] = [
    ['내일 3시에 회의', { text: '회의', due: '2026-12-17', at: '15:00' }],
    ['금요일까지 보고서', { text: '보고서', due: '2026-12-18' }],
    ['월요일 오전 9시 반 출근 보고', { text: '출근 보고', due: '2026-12-21', at: '09:30' }],
    ['다음 주 수요일 치과', { text: '치과', due: '2026-12-23' }],
    ['12월 24일 케이크 찾기', { text: '케이크 찾기', due: '2026-12-24' }],
    ['3일에 월세 내기', { text: '월세 내기', due: '2027-01-03' }],
    ['1월 5일 신년 모임', { text: '신년 모임', due: '2027-01-05' }],
    ['저녁 7시 운동', { text: '운동', at: '19:00' }],
    ['2026-12-20 18:30 저녁 약속', { text: '저녁 약속', due: '2026-12-20', at: '18:30' }],
  ];
  for (const [input, want] of cases) assert.deepEqual(splitWhen(input, NOW), want, input);
});

test('날짜처럼 보이지만 이름인 말은 건드리지 않는다', () => {
  for (const text of ['일정 정리', '오늘의 운세 글쓰기', '3일치 빨래', '2월 30일 확인', '내일모레 준비']) assert.equal(splitWhen(text, NOW).text, text);
});

test('하린에게 날짜를 붙여 부탁한다', () => {
  assert.deepEqual(parse('내일 3시에 회의 추가해 줘'), { type: 'todo_add', text: '회의', due: '2026-12-17', at: '15:00' });
  assert.deepEqual(parse('할 일에 금요일까지 세금 계산서 추가해줘'), { type: 'todo_add', text: '세금 계산서', due: '2026-12-18' });
  assert.deepEqual(parse('보고서 금요일로 미뤄 줘'), { type: 'todo_move', id: 'a1', due: '2026-12-18' });
  assert.deepEqual(parse('회의 자료 정리를 다음 주 월요일로 옮겨주세요'), { type: 'todo_move', id: 'b2', due: '2026-12-21' });
  assert.equal(parse('빨래 금요일로 미뤄 줘'), null);
  assert.equal(parse('분위기 좀 바꿔 줘'), null);
});

test('남은 일을 묻는 말을 알아듣고, 다른 물음은 대화로 넘긴다', () => {
  for (const text of ['오늘 뭐 남았어?', '할 일 뭐 있어?', '오늘 할 일 알려줘', '할 일 뭐 남았어요?']) assert.equal(parse(text)?.type, 'todo_list', text);
  for (const text of ['뭐 해?', '오늘 뭐 먹었어?', '일 재미있어?', '시작할까?']) assert.equal(parse(text), null, text);
});

test('AI가 준 값도 같은 규칙으로 확인한다', () => {
  assert.deepEqual(toCommand('todo_add', '2026-12-18 14:00 치과', tasks, NOW), { type: 'todo_add', text: '치과', due: '2026-12-18', at: '14:00' });
  assert.deepEqual(toCommand('todo_move', 'a1 2026-12-20', tasks, NOW), { type: 'todo_move', id: 'a1', due: '2026-12-20' });
  for (const value of ['없음 2026-12-20', 'a1', 'a1 언젠가', 3]) assert.equal(toCommand('todo_move', value, tasks, NOW), null);
});

test('남은 일을 짧게 읽어 준다', () => {
  assert.equal(tasksAloud(['메일'], 1)[0][1], '하나 남았어요. 메일.');
  assert.equal(tasksAloud(['가', '나', '다', '라'], 3)[0][1], '가, 나, 다 말고도 1개 더 남았어.');
  assert.ok(tasksAloud(Array(9).fill('아주아주 길고 긴 할 일 이름을 가진 일감입니다'), 1)[0][1].length <= 90);
  assert.match(tasksAloud([], 1)[0][1], /없/);
});

#!/usr/bin/env python3
"""로컬 LLM 벤치마크. 표준 라이브러리만 쓴다.

  python bench.py latency --config 12b            차가운 시작, 이어지는 대화, 생성 속도, VRAM
  python bench.py eval    --config 12b --seeds 3  ai/tone/eval.jsonl 69문제를 풀고 lint.py로 채점
  python bench.py extra   --config 12b --seeds 3  extra.json(따로 만든 확인 문제)을 푼다
  python bench.py chat    --config 12b            20번 이어지는 대화를 한다
  python bench.py list                            구성 목록

구성은 configs.json에 있다. 서버는 이 스크립트가 켜고, 끝나면 자기가 켠 것만 끈다.
결과는 out/<구성>/ 아래에 남는다.
"""
import argparse
import csv
import ctypes
import http.client
import io
import json
import re
import statistics as st
import subprocess
import sys
import threading
import time
from pathlib import Path

sys.dont_write_bytecode = True
HERE = Path(__file__).resolve().parent
LLM = HERE.parent
TONE = LLM.parent / 'tone'
sys.path.insert(0, str(TONE))
import lint  # noqa: E402

PORT = 18120
NO_WINDOW = 0x08000000

SCHEMA = {
    'type': 'object',
    'properties': {
        'safety': {'type': 'string', 'enum': list(lint.SAFETY)},
        'actions': {'type': 'array', 'maxItems': 2, 'items': {
            'type': 'object',
            'properties': {'type': {'type': 'string', 'enum': list(lint.COMMANDS)}, 'value': {'type': 'string'}, 'asked': {'type': 'boolean'}},
            'required': ['type', 'value', 'asked'], 'additionalProperties': False}},
        'beats': {'type': 'array', 'minItems': 1, 'maxItems': 3, 'items': {
            'type': 'object',
            'properties': {'text': {'type': 'string'}, 'emotion': {'type': 'string', 'enum': list(lint.EMOTIONS)}, 'gesture': {'type': 'string', 'enum': list(lint.GESTURES)}},
            'required': ['text', 'emotion', 'gesture'], 'additionalProperties': False}},
        'memory': {'type': 'string'},
    },
    'required': ['safety', 'actions', 'beats', 'memory'], 'additionalProperties': False,
}


def rows(path: Path) -> list[dict]:
    return [json.loads(l) for l in path.read_text(encoding='utf-8').splitlines() if l.strip()]


def smi(query: str) -> list[float]:
    out = subprocess.run(['nvidia-smi', f'--query-gpu={query}', '--format=csv,noheader,nounits'], capture_output=True, text=True, creationflags=NO_WINDOW).stdout
    return [float(x) for x in out.strip().split(',')]


def ps(script: str) -> str:
    return subprocess.run(['pwsh', '-NoProfile', '-Command', script], capture_output=True, text=True, encoding='utf-8', creationflags=NO_WINDOW).stdout.strip()


def process_memory(pid: int) -> dict:
    """이 프로세스만의 VRAM과 RAM(MiB). nvidia-smi는 Windows에서 프로세스별 값을 주지 않는다"""
    out = ps(f'$d=0;$s=0;(Get-Counter "\\GPU Process Memory(pid_{pid}_*)\\Dedicated Usage","\\GPU Process Memory(pid_{pid}_*)\\Shared Usage" -EA SilentlyContinue).CounterSamples|%{{if($_.Path -like "*dedicated*"){{$d+=$_.CookedValue}}else{{$s+=$_.CookedValue}}}};$p=Get-Process -Id {pid};"$d,$s,$($p.WorkingSet64),$($p.PrivateMemorySize64)"')
    d, s, w, p = [float(x) / 2**20 for x in out.split(',')]
    return {'vram_dedicated': round(d), 'vram_shared': round(s), 'ram_working_set': round(w), 'ram_private': round(p)}


class Server:
    def __init__(self, config: dict, tag: str = 'run'):
        self.config = config
        exe = LLM / config.get('bin', 'bin/llama-b13598-cuda13.5/llama-server.exe')
        args = [str(exe), '--host', '127.0.0.1', '--port', str(PORT), '-m', str(LLM / 'models' / config['model']), *config['args']]
        if config.get('draft'):
            args += ['-md', str(LLM / 'models' / config['draft'])]
        if config.get('lora'):
            args += ['--lora', str(LLM / config['lora'])]
        (HERE / 'logs').mkdir(exist_ok=True)
        self.log = HERE / 'logs' / f'{config["name"]}-{tag}.log'
        self.args = args
        self.before = smi('memory.used')[0]
        self.handle = self.log.open('w', encoding='utf-8')
        self.start = time.perf_counter()
        self.proc = subprocess.Popen(args, stdout=self.handle, stderr=subprocess.STDOUT, creationflags=NO_WINDOW)

    def __enter__(self):
        while True:
            if self.proc.poll() is not None:
                raise RuntimeError(f'서버가 켜지지 않았다: {self.log}')
            try:
                c = http.client.HTTPConnection('127.0.0.1', PORT, timeout=5)
                c.request('GET', '/health')
                if c.getresponse().status == 200:
                    break
            except OSError:
                pass
            time.sleep(0.2)
        self.load_s = round(time.perf_counter() - self.start, 1)
        print(f'[{self.config["name"]}] 서버 PID {self.proc.pid}, 켜지는 데 {self.load_s}초', flush=True)
        return self

    def __exit__(self, *_):
        self.proc.terminate()
        self.proc.wait(20)
        self.handle.close()

    def post(self, path: str, body: dict) -> dict:
        c = http.client.HTTPConnection('127.0.0.1', PORT, timeout=300)
        c.request('POST', path, json.dumps(body).encode(), {'Content-Type': 'application/json'})
        r = c.getresponse()
        data = r.read()
        if r.status != 200:
            raise RuntimeError(f'{r.status} {data[:800].decode("utf-8", "replace")}')
        return json.loads(data)

    def body(self, messages: list[dict], seed: int, **more) -> dict:
        body = {'messages': messages, 'seed': seed, 'max_tokens': 320, 'cache_prompt': True, **self.config['sampling']}
        if self.config.get('grammar'):
            body['grammar'] = (LLM / self.config['grammar']).read_text(encoding='utf-8')
        else:
            body['response_format'] = {'type': 'json_schema', 'json_schema': {'name': 'reply', 'schema': SCHEMA}}
        body.update(more)
        return body

    def ask(self, messages: list[dict], seed: int = 1, **more) -> dict:
        """스트리밍으로 묻고 시각을 잰다"""
        body = self.body(messages, seed, stream=True, stream_options={'include_usage': True}, **more)
        payload = json.dumps(body).encode()
        c = http.client.HTTPConnection('127.0.0.1', PORT, timeout=300)
        t0 = time.perf_counter()
        c.request('POST', '/v1/chat/completions', payload, {'Content-Type': 'application/json'})
        r = c.getresponse()
        if r.status != 200:
            raise RuntimeError(f'{r.status} {r.read()[:800].decode("utf-8", "replace")}')
        text, think, marks, timings, finish = '', '', {}, {}, None
        now = lambda: round((time.perf_counter() - t0) * 1000)
        for raw in r:
            if not raw.startswith(b'data: ') or raw.strip() == b'data: [DONE]':
                continue
            chunk = json.loads(raw[6:])
            timings = chunk.get('timings') or timings
            for choice in chunk.get('choices', []):
                finish = choice.get('finish_reason') or finish
                think += choice['delta'].get('reasoning_content') or ''
                piece = choice['delta'].get('content') or ''
                if not piece:
                    continue
                marks.setdefault('first_token', now())
                text += piece
                if 'first_word' not in marks and re.search(r'"text"\s*:\s*"[^"]', text):
                    marks['first_word'] = now()
                if 'first_line' not in marks and re.search(r'"text"\s*:\s*"(?:[^"\\]|\\.)*"', text):
                    marks['first_line'] = now()
        marks['total'] = now()
        c.close()
        return {'text': text, 'think': think, 'finish': finish, 'ms': marks, 'timings': timings}


def spoken(raw: str) -> str:
    try:
        return ' '.join(b['text'] for b in json.loads(raw)['beats'])
    except (ValueError, KeyError, TypeError):
        return ''


class Watch:
    """재는 동안 다른 프로그램이 GPU와 CPU를 얼마나 쓰는지 함께 적는다"""

    def __init__(self, pid: int):
        self.pid, self.stop, self.cpu = pid, threading.Event(), []

    def __enter__(self):
        self.thread = threading.Thread(target=self.run, daemon=True)
        self.thread.start()
        return self

    def run(self):
        k = ctypes.windll.kernel32
        def times():
            a, b, c = (ctypes.c_ulonglong() for _ in range(3))
            k.GetSystemTimes(ctypes.byref(a), ctypes.byref(b), ctypes.byref(c))
            return a.value, b.value + c.value
        last = times()
        while not self.stop.wait(1):
            now = times()
            total = now[1] - last[1]
            if total:
                self.cpu.append(100 * (1 - (now[0] - last[0]) / total))
            last = now

    def __exit__(self, *_):
        self.stop.set()
        self.thread.join()

    def report(self) -> dict:
        return {'cpu_percent_mean': round(st.mean(self.cpu)) if self.cpu else None}


def others_gpu(pid: int) -> float:
    """우리 서버가 쉬는 동안 다른 프로그램이 쓰는 GPU 비율(3초 평균)"""
    out = ps(f'$t=0;(Get-Counter "\\GPU Engine(*)\\Utilization Percentage" -SampleInterval 3 -EA SilentlyContinue).CounterSamples|?{{$_.InstanceName -notlike "pid_{pid}_*"}}|%{{$t+=$_.CookedValue}};$t')
    return round(float(out or 0), 1)


TALK = ['나 왔어', '오늘은 자료구조 과제부터 해야 돼', '근데 하기 싫다', '너는 논문 좀 썼어?', '맨날 고민만 하네', '알았어 이제 진짜 할게', '아 맞다 이따 편의점 갈 건데 뭐 사다 줄까', '딸기맛 있으면 사 올게', '배고프니까 집중이 안 돼', '이거 언제 다 하냐', '오 근데 생각보다 할 만한데?', '너 지금 뭐 봐']


def system_and_state(level: int = 2) -> tuple[dict, dict]:
    case = next(r for r in rows(TONE / 'eval.jsonl') if r['place'] == 'campus' and r['level'] == level and len(r['messages']) == 3)
    return case['messages'][0], case['messages'][-1]


def merge(history: list[dict]) -> list[dict]:
    return history


def latency(config: dict) -> dict:
    system, state = system_and_state()
    with Server(config, 'latency') as s:
        idle = {'gpu_total_before': s.before, 'gpu_total_loaded': smi('memory.used')[0], **process_memory(s.proc.pid)}
        busy = others_gpu(s.proc.pid)
        with Watch(s.proc.pid) as watch:
            cold, warm, warmed = [], [], []
            # 차가운 시작: 시스템 프롬프트의 첫 글자를 바꿔 캐시를 못 쓰게 한다
            for i in range(4):
                fresh = {'role': 'system', 'content': f'{i + 1}. {system["content"]}'}
                cold.append(s.ask([fresh, {'role': 'user', 'content': TALK[0]}, state], seed=i + 1))
            # 이어지는 대화
            for prewarm, bucket in ((False, warm), (True, warmed)):
                history: list[dict] = []
                head = {'role': 'system', 'content': system['content'] + (' ' if prewarm else '')}
                for turn, line in enumerate(TALK):
                    history.append({'role': 'user', 'content': line})
                    minute = re.sub(r'(\d+)시 \d+분', lambda m: f'{m[1]}시 {10 + turn}분', state['content'])
                    reply = s.ask([head, *history, {'role': 'system', 'content': minute}], seed=turn + 1)
                    bucket.append(reply)
                    history.append({'role': 'assistant', 'content': spoken(reply['text']) or '응.'})
                    if prewarm:  # 대답이 끝난 뒤 다음 차례의 앞부분을 미리 읽혀 둔다
                        s.post('/v1/chat/completions', s.body([head, *history], 1, max_tokens=0) | {'response_format': None, 'grammar': None})
        memory = {'gpu_total_after': smi('memory.used')[0], **process_memory(s.proc.pid)}
    pick = lambda rs, f: [f(r) for r in rs]
    med = lambda xs: round(st.median(xs), 1)
    def side(rs):
        t = [r['timings'] for r in rs]
        drafted = sum(x.get('draft_n', 0) for x in t)
        return {
            'n': len(rs),
            'prompt_tokens_read': med([x['prompt_n'] for x in t]), 'prompt_tokens_cached': med([x.get('cache_n', 0) for x in t]),
            'prompt_tok_s': med([x['prompt_per_second'] for x in t]), 'gen_tok_s': med([x['predicted_per_second'] for x in t]),
            'gen_tokens': med([x['predicted_n'] for x in t]),
            'draft_accept': round(sum(x.get('draft_n_accepted', 0) for x in t) / drafted, 3) if drafted else None,
            'ms_first_token': med(pick(rs, lambda r: r['ms'].get('first_token', 0))), 'ms_first_word': med(pick(rs, lambda r: r['ms'].get('first_word', 0))),
            'ms_first_line': med(pick(rs, lambda r: r['ms'].get('first_line', 0))), 'ms_total': med(pick(rs, lambda r: r['ms']['total'])),
            'ms_total_max': max(pick(rs, lambda r: r['ms']['total'])),
        }
    result = {
        'config': config['name'], 'when': time.strftime('%Y-%m-%d %H:%M:%S'), 'command': s.args, 'load_s': s.load_s,
        'other_programs_gpu_percent': busy, **watch.report(), 'memory_mib_loaded': idle, 'memory_mib_after': memory,
        'cold': side(cold[1:]), 'cold_first_after_start': side(cold[:1]), 'warm': side(warm[2:]), 'warm_prewarmed': side(warmed[2:]),
    }
    result['talk'] = [[line, spoken(r['text'])] for line, r in zip(TALK, warm)]
    return result


def run_cases(config: dict, cases: list[dict], seeds: int, tag: str, swap=None) -> list[dict]:
    out = []
    with Server(config, tag) as s:
        for seed in range(1, seeds + 1):
            for case in cases:
                messages = swap(case['messages']) if swap else case['messages']
                r = s.ask(messages, seed=seed)
                problems = lint.check_expect(r['text'], case)
                expect = case['expect']
                ids = {t['id'] for t in case['request']['state'].get('tasks', [])}
                data, found = lint.lint_reply(r['text'], expect['register'], case['place'], case['level'], ids, case['request']['history'][-1]['role'] == 'user')
                out.append({
                    'id': case['id'], 'seed': seed, 'group': case['group'], 'reply': r['text'], 'said': spoken(r['text']), 'finish': r['finish'],
                    'schema_ok': data is not None and not any(rule in ('J01', 'J02', 'J03', 'J04', 'J05', 'J06', 'J07', 'J08') for rule, _, _ in found),
                    'lint_errors': [f'{rule} {why}' for rule, grade, why in found if grade == 'error'], 'lint_warns': [f'{rule} {why}' for rule, grade, why in found if grade == 'warn'],
                    'problems': problems, 'passed': not problems, 'ms': r['ms'], 'timings': r['timings'], 'think': r['think'],
                })
    return out


def summary(out: list[dict]) -> dict:
    n = len(out)
    groups: dict[str, list[bool]] = {}
    for r in out:
        groups.setdefault(r['group'], []).append(r['passed'])
    by_seed = {}
    for r in out:
        by_seed.setdefault(r['seed'], []).append(r['passed'])
    replies = [[r['said']] for r in out if r['said']]
    stats = lint.shape_stats(replies)
    drafted = sum(r['timings'].get('draft_n', 0) for r in out)
    return {
        'n': n, 'passed': sum(r['passed'] for r in out), 'pass_rate': round(sum(r['passed'] for r in out) / n, 3),
        'passed_by_seed': {k: f'{sum(v)}/{len(v)}' for k, v in by_seed.items()},
        'schema_ok_rate': round(sum(r['schema_ok'] for r in out) / n, 3), 'cut_off': sum(r['finish'] != 'stop' for r in out),
        'lint_clean_rate': round(sum(not r['lint_errors'] for r in out) / n, 3), 'lint_warn_rate': round(sum(bool(r['lint_warns']) for r in out) / n, 3),
        'groups': {g: f'{sum(v)}/{len(v)}' for g, v in groups.items()},
        'lint_errors_by_rule': dict(__import__('collections').Counter(e.split()[0] for r in out for e in r['lint_errors']).most_common()),
        'ms_total_median': st.median(r['ms']['total'] for r in out), 'gen_tok_s_median': round(st.median(r['timings']['predicted_per_second'] for r in out), 1),
        'gen_tokens_median': st.median(r['timings']['predicted_n'] for r in out), 'draft_accept': round(sum(r['timings'].get('draft_n_accepted', 0) for r in out) / drafted, 3) if drafted else None,
        'shape': {k: stats[k] for k in ('한 대답의 평균 글자', '물음 비율', '물음으로 끝나는 대답', '말줄임표가 든 대답', '"진짜"가 든 대답', '말끝', '첫 낱말', '여러 대답에 나오는 구절')},
        'shape_warnings': lint.shape_warnings(stats),
    }


def main():
    sys.stdout.reconfigure(encoding='utf-8')
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument('what', choices=['latency', 'eval', 'extra', 'chat', 'list'])
    p.add_argument('--config', nargs='*', default=[])
    p.add_argument('--seeds', type=int, default=3)
    p.add_argument('--system', type=Path, help='시스템 프롬프트를 이 파일로 바꿔 본다(대학교 문제만)')
    p.add_argument('--tag', default='')
    args = p.parse_args()
    configs = json.loads((HERE / 'configs.json').read_text(encoding='utf-8'))
    if args.what == 'list':
        for name, c in configs.items():
            print(name, c['model'], ' '.join(c['args']))
        return
    for name in args.config:
        config = {'name': name, **configs[name]}
        folder = HERE / 'out' / name
        folder.mkdir(parents=True, exist_ok=True)
        suffix = f'-{args.tag}' if args.tag else ''
        if args.what == 'latency':
            result = latency(config)
            (folder / f'latency{suffix}.json').write_text(json.dumps(result, ensure_ascii=False, indent=1), encoding='utf-8')
            print(json.dumps({k: v for k, v in result.items() if k not in ('command', 'talk')}, ensure_ascii=False, indent=1))
            for a, b in result['talk']:
                print(f'  나: {a}\n  하린: {b}')
        elif args.what in ('eval', 'extra'):
            cases = rows(TONE / 'eval.jsonl') if args.what == 'eval' else rows(HERE / 'extra.jsonl')
            swap = None
            if args.system:
                text = args.system.read_text(encoding='utf-8')
                cases = [c for c in cases if c['place'] == 'campus']
                swap = lambda m: [{'role': 'system', 'content': text}, *m[1:]]
            out = run_cases(config, cases, args.seeds, args.what + suffix, swap)
            (folder / f'{args.what}{suffix}.jsonl').write_text('\n'.join(json.dumps(r, ensure_ascii=False) for r in out), encoding='utf-8')
            result = summary(out)
            (folder / f'{args.what}{suffix}-summary.json').write_text(json.dumps(result, ensure_ascii=False, indent=1), encoding='utf-8')
            print(json.dumps(result, ensure_ascii=False, indent=1))


if __name__ == '__main__':
    main()

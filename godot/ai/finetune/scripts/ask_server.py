"""시험 문제를 떠 있는 llama-server에 묻고 답을 모은다. 어댑터를 켠 답과 끈 답을 따로 받아 ai/tone/lint.py로 비교한다.

uv run --frozen python scripts/ask_server.py --url http://127.0.0.1:18170 --eval ../tone/eval.jsonl --scale 0 --out runs/eval/before.jsonl
uv run --frozen python scripts/ask_server.py --url http://127.0.0.1:18170 --eval ../tone/eval.jsonl --scale 1 --out runs/eval/after.jsonl
"""

import argparse
import json
import time
import urllib.request
from pathlib import Path

SCHEMA = json.loads((Path(__file__).resolve().parent.parent / "data" / "reply-schema.json").read_text(encoding="utf-8"))


def main():
    p = argparse.ArgumentParser()
    p.add_argument("--url", required=True)
    p.add_argument("--eval", type=Path, required=True)
    p.add_argument("--out", type=Path, required=True)
    p.add_argument("--place", choices=["campus", "office"])
    p.add_argument("--scale", type=float, default=1.0, help="어댑터 세기. 0이면 끈 것과 같다")
    p.add_argument("--no-schema", action="store_true", help="JSON 모양을 강제하지 않고 스스로 지키는지 본다")
    p.add_argument("--merge-state", action="store_true", help="상태 글을 사용자 글에 붙인다(Qwen)")
    p.add_argument("--temperature", type=float, default=0.7)
    p.add_argument("--max-tokens", type=int, default=300)
    p.add_argument("--seed", type=int, default=1)
    a = p.parse_args()

    rows = [json.loads(line) for line in a.eval.read_text(encoding="utf-8").splitlines() if line.strip()]
    rows = [r for r in rows if a.place in (None, r.get("place"))]
    a.out.parent.mkdir(parents=True, exist_ok=True)
    valid, seconds = 0, 0.0
    with open(a.out, "w", encoding="utf-8") as out:
        for row in rows:
            messages = row["messages"]
            if a.merge_state and messages[-1]["role"] == "system":
                messages = [*messages[:-2], {**messages[-2], "content": f"{messages[-2]['content']}\n\n{messages[-1]['content']}"}]
            body = {"messages": messages, "temperature": a.temperature, "seed": a.seed, "max_tokens": a.max_tokens, "lora": [{"id": 0, "scale": a.scale}]}
            if not a.no_schema:
                body["response_format"] = {"type": "json_schema", "json_schema": {"name": "reply", "strict": True, "schema": SCHEMA}}
            request = urllib.request.Request(f"{a.url}/v1/chat/completions", json.dumps(body).encode(), {"Content-Type": "application/json"})
            started = time.perf_counter()
            text = json.load(urllib.request.urlopen(request, timeout=300))["choices"][0]["message"]["content"]
            seconds += time.perf_counter() - started
            try:
                valid += set(json.loads(text)) == set(SCHEMA["required"])
            except ValueError:
                pass
            out.write(json.dumps({"id": row["id"], "reply": text}, ensure_ascii=False) + "\n")
    print(f"{len(rows)}개, 세기 {a.scale}, 모양이 맞는 JSON {valid}개, 한 개에 평균 {seconds / max(len(rows), 1):.1f}초 -> {a.out}")


if __name__ == "__main__":
    main()

"""학습하기 전에 자료를 본다. GPU도 모델도 필요 없고 토크나이저만 쓴다.

uv run --frozen python scripts/check_data.py --data ../tone/seed.jsonl --place campus --tokenizer data/tokenizers/gemma-4-12B-it --cpu
"""

import argparse
import collections
import statistics

import common  # 다른 라이브러리보다 먼저

from transformers import AutoTokenizer


def main():
    p = argparse.ArgumentParser()
    p.add_argument("--data", required=True)
    p.add_argument("--place", choices=["campus", "office"])
    p.add_argument("--tokenizer", required=True)
    p.add_argument("--max-length", type=int, default=4096)
    p.add_argument("--holdout", type=float, default=0.1)
    p.add_argument("--cpu", action="store_true")
    a = p.parse_args()

    tokenizer = AutoTokenizer.from_pretrained(a.tokenizer)
    rows = common.read(a.data, a.place)
    made = common.sft_rows(tokenizer, rows, a.max_length)
    total = sorted(len(r["input_ids"]) for r in made)
    reply = sorted(sum(x != -100 for x in r["labels"]) for r in made)
    for name, n in (("전체", total), ("배우는 답", reply)):
        print(f"{name} 토큰: 가운데값 {statistics.median(n):.0f}, 95% {n[int(len(n) * 0.95)]}, 가장 긴 것 {n[-1]}")
    train, held = common.split(rows, a.holdout)
    texts = [common.compact(r["reply"]) for r in rows]
    leaked = {common.compact(r["reply"]) for r in train} & {common.compact(r["reply"]) for r in held}
    print(f"학습 {len(train)}개, 평가 {len(held)}개, 서로 다른 답 {len(set(texts))}개, 양쪽에 다 있는 답 {len(leaked)}개")
    print("가장 많은 장면", collections.Counter(str(r.get("group")) for r in rows).most_common(5))
    print("배우는 글의 예", repr(tokenizer.decode([x for x in made[0]["labels"] if x != -100])))


if __name__ == "__main__":
    main()

"""학습 스크립트가 함께 쓰는 부분. 이 파일을 다른 라이브러리보다 먼저 불러야 한다.

자료 모양(JSONL, 한 줄에 하나). ai/tone/seed.jsonl을 그대로 쓸 수 있다. group은 같은 장면을 묶는 이름이고 다른 키는 무시한다.
  SFT  {"messages": [{"role": "system", ...}, ..., {"role": "user", ...}], "reply": {...}}
  DPO  {"messages": [...], "chosen": {...}, "rejected": {...}}
reply, chosen, rejected는 앱이 받는 답 객체 그대로다: safety, actions, beats, memory.
messages는 서버가 모델에게 보내는 것과 글자까지 같아야 한다. 지난 하린의 말은 JSON이 아니라 대사만 넣는다(서버가 그렇게 보낸다).
"""

import json
import os
import random
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
if "--cpu" in sys.argv:
    os.environ["CUDA_VISIBLE_DEVICES"] = "-1"
    os.environ["UNSLOTH_COMPILE_DISABLE"] = "1"
# 16GB 카드에서는 빠른 int8 바탕(가중치당 1바이트 추가)보다 메모리가 먼저다. 여유가 있으면 auto로 바꾼다.
os.environ.setdefault("UNSLOTH_GGUF_LORA_INT8", "0")

from unsloth import FastLanguageModel  # noqa: E402
import jsonschema  # noqa: E402
import unsloth_zoo.llama_cpp as _llama  # noqa: E402

_llama.UNSLOTH_HOME = str(ROOT / "tools")  # 사용자 폴더에 .unsloth를 만들지 않게 한다

SCHEMA = json.loads((ROOT / "data" / "reply-schema.json").read_text(encoding="utf-8"))  # server/prompt.ts의 FORMAT을 그대로 옮긴 것
TARGETS = {
    "gemma4": ["q_proj", "k_proj", "v_proj", "o_proj", "gate_proj", "up_proj", "down_proj"],
    "qwen3_5": ["q_proj", "k_proj", "v_proj", "o_proj", "gate_proj", "up_proj", "down_proj", "in_proj_qkv", "in_proj_z", "out_proj"],
}


def compact(reply) -> str:
    """답을 한 가지 모양의 JSON으로 만든다. 키 순서와 띄어쓰기가 자료마다 다르면 모델이 모양을 헷갈린다."""
    if isinstance(reply, str):
        reply = json.loads(reply)
    jsonschema.validate(reply, SCHEMA)
    return json.dumps(ordered(reply, SCHEMA), ensure_ascii=False, separators=(",", ":"))


def ordered(value, schema):
    """키를 스키마에 적힌 순서로 놓는다. llama.cpp도 답을 이 순서로 쓰게 강제한다."""
    if isinstance(value, dict):
        return {k: ordered(value[k], sub) for k, sub in schema["properties"].items()}
    if isinstance(value, list):
        return [ordered(v, schema["items"]) for v in value]
    return value


def load(base: str, max_length: int, adapter: str | None = None, trainable: bool = False, offload: bool = False):
    """base가 .gguf면 그 파일을 양자화된 그대로 바탕으로 쓰고, 아니면 HF 폴더를 NF4 4비트로 읽는다."""
    options = {"max_seq_length": max_length, "dtype": None}
    if base.endswith(".gguf"):
        path = Path(base).resolve()
        options |= {"gguf_file": path.name, "gguf_packed": True}
        if offload:  # 층 일부를 RAM에 두고 돌려 가며 쓴다. 느려지지만 메모리가 모자랄 때 버틴다
            options["offload_layers"] = "auto"
        name = adapter or str(path.parent)
    else:
        options |= {"load_in_4bit": True}
        name = adapter or base
    model, tokenizer = FastLanguageModel.from_pretrained(model_name=name, **options)
    tokenizer = getattr(tokenizer, "tokenizer", tokenizer)
    if adapter and trainable:
        model = FastLanguageModel.for_training(model) or model
    return model, tokenizer


def add_lora(model, rank: int, alpha: int, seed: int = 3407):
    kind = model.config.get_text_config().model_type
    targets = next((v for k, v in TARGETS.items() if kind.startswith(k)), TARGETS["gemma4"])
    return FastLanguageModel.get_peft_model(
        model, r=rank, lora_alpha=alpha, lora_dropout=0, bias="none", target_modules=targets,
        use_gradient_checkpointing="unsloth", random_state=seed,
    )


def end_of_turn(tokenizer) -> str:
    """채팅 틀이 대답 뒤에 붙이는 끝 표시. Gemma 4는 <turn|>, Qwen은 <|im_end|>."""
    mark = "@@끝@@"
    text = tokenizer.apply_chat_template([{"role": "user", "content": "a"}, {"role": "assistant", "content": mark}], tokenize=False)
    return text.split(mark, 1)[1].rstrip("\n")


def prompt_text(tokenizer, messages) -> str:
    """서버(--jinja, 추론 끔)가 모델에 넣는 글과 같다. Gemma 4 12B는 여기서 빈 추론 표시까지 붙는다."""
    return tokenizer.apply_chat_template(fit_template(tokenizer, messages), tokenize=False, add_generation_prompt=True, enable_thinking=False)


def read(path, place: str | None = None) -> list[dict]:
    """place를 주면 그 장소(campus, office)의 줄만 읽는다."""
    with open(path, encoding="utf-8") as f:
        rows = [json.loads(line) for line in f if line.strip()]
    return [r for r in rows if place in (None, r.get("place"))]


def fit_template(tokenizer, messages) -> list[dict]:
    """맨 앞이 아닌 system 글을 받지 않는 틀(Qwen)이면 바로 앞 사용자 글 끝에 붙인다. 서버도 똑같이 보내야 한다."""
    late = [m for m in messages[1:] if m["role"] == "system"]
    if not late or "System message must be at the beginning" not in (tokenizer.chat_template or ""):
        return messages
    out = []
    for m in messages:
        if out and m["role"] == "system":
            if out[-1]["role"] != "user":
                raise ValueError("상태 글 앞에 사용자 글이 없다")
            out[-1] = {**out[-1], "content": f"{out[-1]['content']}\n\n{m['content']}"}
        else:
            out.append(m)
    return out


def sft_rows(tokenizer, rows, max_length: int) -> list[dict]:
    end = end_of_turn(tokenizer)
    out, long = [], 0
    for row in rows:
        prompt = tokenizer(prompt_text(tokenizer, row["messages"]), add_special_tokens=False)["input_ids"]
        reply = tokenizer(compact(row["reply"]) + end, add_special_tokens=False)["input_ids"]
        if len(prompt) + len(reply) > max_length:  # 잘라서 쓰면 답이 끊긴 채로 배운다
            long += 1
            continue
        out.append({"input_ids": prompt + reply, "labels": [-100] * len(prompt) + reply})
    print(f"자료 {len(out)}개, 길어서 뺀 것 {long}개, 가장 긴 것 {max((len(r['input_ids']) for r in out), default=0)}토큰")
    return out


def dpo_rows(tokenizer, rows, max_length: int) -> list[dict]:
    end = end_of_turn(tokenizer)
    bos = tokenizer.bos_token or ""
    adds_bos = bool(bos) and tokenizer("a")["input_ids"][:1] == [tokenizer.bos_token_id]
    out, long = [], 0
    for row in rows:
        prompt = prompt_text(tokenizer, row["messages"])
        if adds_bos:  # TRL이 다시 토큰으로 바꿀 때 하나 붙이므로 겹치지 않게 뺀다
            prompt = prompt.removeprefix(bos)
        chosen, rejected = compact(row["chosen"]) + end, compact(row["rejected"]) + end
        if max(len(tokenizer(prompt + r)["input_ids"]) for r in (chosen, rejected)) > max_length:
            long += 1
            continue
        out.append({"prompt": prompt, "chosen": chosen, "rejected": rejected})
    # TRL은 답 끝에 tokenizer.eos_token이 없으면 덧붙인다. Gemma는 eos가 <eos>라 끝 표시가 둘이 된다
    tokenizer.eos_token = end
    print(f"쌍 {len(out)}개, 길어서 뺀 것 {long}개")
    return out


def split(rows, holdout: float, seed: int = 3407):
    """group이 있으면 같은 장면이 학습과 평가에 나뉘어 들어가지 않게 묶어서 나눈다."""
    groups = sorted({str(r.get("group", i)) for i, r in enumerate(rows)})
    random.Random(seed).shuffle(groups)
    held = set(groups[: round(len(groups) * holdout)])
    train = [r for i, r in enumerate(rows) if str(r.get("group", i)) not in held]
    return train, [r for i, r in enumerate(rows) if str(r.get("group", i)) in held]


def export(model, tokenizer, out: Path):
    """safetensors 어댑터와 llama.cpp용 GGUF 어댑터를 함께 남긴다."""
    model.save_pretrained(str(out / "adapter"))
    tokenizer.save_pretrained(str(out / "adapter"))
    model.save_pretrained_gguf(str(out / "gguf"), tokenizer, save_method="lora", quantization_method="f16")
    for path in sorted((out / "gguf").glob("*.gguf")):
        print(f"어댑터 {path} {path.stat().st_size / 1e6:.1f}MB")


def report_memory():
    import torch

    if torch.cuda.is_available():
        print(f"GPU 최고 사용량 {torch.cuda.max_memory_reserved() / 2**30:.2f}GiB")

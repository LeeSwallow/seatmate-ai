"""GPU 없이 전체 순서를 한 바퀴 돌려 본다. 아주 작은 가짜 모델을 만들어 쓴다(말은 못 한다).

가짜 모델 -> GGUF -> Q4_0 -> SFT -> DPO -> GGUF 어댑터 -> llama-server에 --lora로 얹기 -> 학습 쪽과 비교
uv run --frozen python scripts/smoke_cpu.py --llama-bin <llama-server.exe가 있는 폴더> [--arch gemma4|qwen35]

CPU에서는 Unsloth가 GGUF를 풀어서 쓴다. 양자화된 그대로(gguf_packed) 학습하는 부분은 GPU에서만 확인할 수 있다.
"""

import argparse
import contextlib
import json
import os
import shutil
import subprocess
import sys
import time
import urllib.request
from pathlib import Path

os.environ["CUDA_VISIBLE_DEVICES"] = "-1"
ROOT = Path(__file__).resolve().parent.parent
LLAMA = Path(os.environ.get("UNSLOTH_LLAMA_CPP_PATH", ROOT / "tools" / "llama.cpp-b11873"))
PORT = 18171


def run(*args):
    print("$", *[str(a) for a in args], flush=True)
    subprocess.run([str(a) for a in args], check=True)


def make_base(arch: str, work: Path):
    import torch
    from transformers import AutoTokenizer

    torch.manual_seed(0)
    if arch == "gemma4":  # 12B처럼 층마다 머리 크기가 다르다
        from transformers import Gemma4ForCausalLM, Gemma4TextConfig

        model = Gemma4ForCausalLM(Gemma4TextConfig(
            vocab_size=262144, hidden_size=64, intermediate_size=128, num_hidden_layers=4, num_attention_heads=4,
            num_key_value_heads=2, num_global_key_value_heads=1, head_dim=16, global_head_dim=32, sliding_window=64,
            layer_types=["sliding_attention"] * 3 + ["full_attention"], max_position_embeddings=4096,
            hidden_size_per_layer_input=0, num_kv_shared_layers=0, tie_word_embeddings=True,
        ))
        tokenizer = "gemma-4-12B-it"
    else:  # 게이트 델타 층 셋에 어텐션 층 하나
        from transformers import Qwen3_5ForCausalLM, Qwen3_5TextConfig

        real = json.loads((ROOT / "data/tokenizers/Qwen3.5-9B/config.json").read_text(encoding="utf-8"))["text_config"]
        real |= {"hidden_size": 64, "intermediate_size": 128, "num_hidden_layers": 4, "num_attention_heads": 2, "num_key_value_heads": 1,
                 "layer_types": real["layer_types"][:4], "linear_num_key_heads": 4, "linear_num_value_heads": 4,
                 "linear_key_head_dim": 16, "linear_value_head_dim": 16, "max_position_embeddings": 4096, "mtp_num_hidden_layers": 0}
        model = Qwen3_5ForCausalLM(Qwen3_5TextConfig(**real))
        tokenizer = "Qwen3.5-9B"
    model.to(torch.float32).save_pretrained(work / "hf")
    AutoTokenizer.from_pretrained(ROOT / "data" / "tokenizers" / tokenizer).save_pretrained(work / "hf")


def make_data(work: Path):
    """확인용 자리 채우기 글. 하린의 대사가 아니며 실제 학습에 쓰지 않는다."""
    system = {"role": "system", "content": "시험용 설정"}

    def reply(text, emotion="neutral"):
        return {"safety": "ok", "actions": [], "beats": [{"text": text, "emotion": emotion, "gesture": "none"}], "memory": ""}

    sft, dpo = [], []
    for i in range(12):
        messages = [system, {"role": "user", "content": f"시험 문장 {i}"}]
        sft.append({"group": i, "messages": messages, "reply": reply(f"시험 대답 {i}")})
        dpo.append({"group": i, "messages": messages, "chosen": reply(f"시험 대답 {i}"), "rejected": reply(f"나쁜 대답 {i}", "firm")})
    for name, rows in (("sft", sft), ("dpo", dpo)):
        (work / f"{name}.jsonl").write_text("\n".join(json.dumps(r, ensure_ascii=False) for r in rows), encoding="utf-8")


@contextlib.contextmanager
def serve(server: Path, args: list, log_path: Path):
    """llama-server를 CPU로 띄우고 post(주소, 내용) 함수를 준다. 끝나면 반드시 끈다."""
    def post(path, body):
        request = urllib.request.Request(f"http://127.0.0.1:{PORT}{path}", json.dumps(body).encode(), {"Content-Type": "application/json"})
        return json.load(urllib.request.urlopen(request, timeout=60))

    with open(log_path, "a", encoding="utf-8") as log:
        command = [server, "--host", "127.0.0.1", "--port", PORT, "-ngl", 0, "--no-warmup", "-c", 2048, "--jinja", "--reasoning", "off", *args]
        process = subprocess.Popen([str(c) for c in command], stdout=log, stderr=log)
        try:
            for _ in range(120):
                if process.poll() is not None:
                    raise RuntimeError(f"서버가 꺼졌다. {log_path}를 본다")
                try:
                    urllib.request.urlopen(f"http://127.0.0.1:{PORT}/health", timeout=2)
                    break
                except OSError:
                    time.sleep(0.5)
            yield post
        finally:
            process.terminate()
            process.wait()


def compare(llama_bin: Path, work: Path, arch: str):
    """학습 쪽과 llama.cpp가 같은 프롬프트를 만들고, 같은 어댑터로 같은 확률을 내는지 본다."""
    sys.argv.append("--cpu")
    sys.path.insert(0, str(ROOT / "scripts"))
    import common
    import torch

    base = work / "base-q4_0.gguf"
    talk = [{"role": "system", "content": "시험용 설정"}, {"role": "user", "content": "첫 말"},
            {"role": "assistant", "content": "지난 대답"}, {"role": "user", "content": "둘째 말"}]
    if arch == "gemma4":  # Qwen 틀은 맨 앞이 아닌 system을 거부한다
        talk.append({"role": "system", "content": "[상황] 시험"})
    result = {}
    for name in ("없음", "sft", "dpo"):
        adapter = None if name == "없음" else str(work / name / "adapter")
        model, tokenizer = common.load(str(base), 1024, adapter=adapter)
        model.eval()
        prompt = common.prompt_text(tokenizer, talk)
        ids = tokenizer(prompt, add_special_tokens=False)["input_ids"]
        with torch.no_grad():
            probs = torch.log_softmax(model(input_ids=torch.tensor([ids])).logits[0, -1].float(), -1)
        extra = [] if name == "없음" else ["--lora", next((work / name / "gguf").glob("*.gguf"))]
        with serve(llama_bin / "llama-server.exe", ["-m", base, *extra], work / "server.log") as post:
            theirs = post("/apply-template", {"messages": talk})["prompt"]
            their_ids = post("/tokenize", {"content": theirs, "add_special": True, "parse_special": True})["tokens"]
            answer = post("/completion", {"prompt": ids, "n_predict": 1, "n_probs": 5, "temperature": 0, "cache_prompt": False})
        if their_ids != ids:
            raise SystemExit(f"프롬프트가 다르다\n학습 {prompt!r}\n서버 {theirs!r}")
        top = {t["id"]: t["logprob"] for t in answer["completion_probabilities"][0]["top_logprobs"]}
        gap = max(abs(probs[i].item() - v) for i, v in top.items())
        result[name] = top
        print(f"어댑터 {name}: 프롬프트 {len(ids)}토큰 같음, 상위 5개 로그 확률의 가장 큰 차이 {gap:.4f}")
        if gap > 0.05:
            raise SystemExit("확률이 다르다")
    if result["없음"] == result["sft"] or result["sft"] == result["dpo"]:
        raise SystemExit("어댑터가 적용되지 않았다")
    print(f"프롬프트 끝부분 {prompt[-60:]!r}")
    print(f"{arch} 전체 순서 통과")


def main():
    p = argparse.ArgumentParser()
    p.add_argument("--llama-bin", type=Path, required=True)
    p.add_argument("--arch", choices=["gemma4", "qwen35"], default="gemma4")
    p.add_argument("--only-compare", action="store_true")
    a = p.parse_args()
    work = ROOT / "runs" / f"smoke-{a.arch}"
    if not a.only_compare:
        if work.exists():
            shutil.rmtree(work)
        work.mkdir(parents=True)
        make_base(a.arch, work)
        make_data(work)
        base, scripts = work / "base-q4_0.gguf", ROOT / "scripts"
        run(sys.executable, LLAMA / "convert_hf_to_gguf.py", work / "hf", "--outfile", work / "base-f32.gguf", "--outtype", "f32", *(["--no-mtp"] if a.arch == "qwen35" else []))
        run(a.llama_bin / "llama-quantize.exe", work / "base-f32.gguf", base, "q4_0")
        same = ["--cpu", "--base", base, "--max-length", 1024, "--lr", 1e-2, "--accum", 2]
        run(sys.executable, scripts / "train_sft.py", *same, "--data", work / "sft.jsonl", "--out", work / "sft", "--max-steps", 6)
        run(sys.executable, scripts / "train_dpo.py", *same, "--adapter", work / "sft" / "adapter", "--data", work / "dpo.jsonl", "--out", work / "dpo", "--max-steps", 4)
    compare(a.llama_bin, work, a.arch)


if __name__ == "__main__":
    main()

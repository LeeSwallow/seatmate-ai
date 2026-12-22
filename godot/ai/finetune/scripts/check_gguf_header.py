"""GGUF 앞부분만 읽어, 이 파일을 그대로 학습 바탕으로 쓸 수 있는지 미리 본다. GPU도, 본문 다운로드도 필요 없다.

curl -L -r 0-41943039 <gguf 주소> -o data/headers/이름.head
uv run --frozen python scripts/check_gguf_header.py data/headers/*.head

확인하는 것
  1. Unsloth/transformers가 이 구조(general.architecture)를 GGUF 그대로(gguf_packed) 읽을 수 있는가
  2. 파일의 텐서 이름이 모델의 파라미터에 빠짐없이 들어맞는가
  3. 양자화 형식이 모두 지원되는가, LoRA를 붙일 층이 블록 그대로 남는가
"""

import collections
import glob
import sys

import unsloth  # noqa: F401  transformers보다 먼저 불러야 GGUF 구조가 늘어난다
import torch
from transformers import AutoConfig, AutoModelForCausalLM
from transformers.core_model_loading import WeightRenaming, rename_source_key
from transformers.integrations.gguf import gguf_config_mapping, gguf_conversion_mapping, reader
from unsloth.models import gguf_packed, gguf_packed_archs as extra

# LoRA를 붙일 층. Qwen3.5의 게이트 델타 층 이름도 함께 둔다
LORA = ("q_proj", "k_proj", "v_proj", "o_proj", "gate_proj", "up_proj", "down_proj", "in_proj_qkv", "in_proj_z", "out_proj")


def check(path: str) -> bool:
    print(f"\n== {path}")
    blob = reader._mapped(path)
    metadata, count, pos = reader._read_metadata(blob, path)
    entries, _ = reader._read_tensor_table(blob, count, pos)
    names = tuple(name for name, *_ in entries)
    arch = metadata["general.architecture"]
    types = collections.Counter(reader.GGML_NAME.get(t, {0: "F32", 1: "F16", 30: "BF16"}.get(t, f"모름({t})")) for _, _, t, _ in entries)
    size = sum(reader._byte_count(t, torch.Size(shape).numel(), path) for _, shape, t, _ in entries)
    print(f"구조 {arch}, 텐서 {count}개, 본문 {size / 1e9:.2f}GB, 형식 {dict(types)}")

    configs = {**gguf_config_mapping.GGUF_CONFIG_ARCHS, **extra.EXTRA_GGUF_CONFIG_ARCHS}
    mappings = {**gguf_conversion_mapping.GGUF_ARCHS, **extra.EXTRA_GGUF_ARCHS}
    if arch not in mappings:
        print("  실패 이 구조는 GGUF 그대로 학습할 수 없다. HF 가중치로 QLoRA를 쓴다")
        return False
    if arch not in configs:
        print("  확인 못 함: 설정을 transformers의 옛 읽기 함수가 만드는 구조다")
        return True
    raw = configs[arch](metadata, names)
    config = AutoConfig.for_model(**raw) if isinstance(raw, dict) else raw
    with torch.device("meta"):
        model = AutoModelForCausalLM.from_config(config)
    wanted = {n for n, _ in model.named_parameters()} | {n for n, _ in model.named_buffers() if "layer_scalar" in n}

    rules = mappings[arch](config)
    renames = [r for r in rules if isinstance(r, WeightRenaming)]
    converters = [r for r in rules if not isinstance(r, WeightRenaming)]
    skip = set(extra.GGUF_ARCH_LOAD_HOOKS.get(arch, ((),))[0])
    mapped, kinds = {}, {}
    for name, _, ggml_type, _ in entries:
        if name in skip:
            continue
        target = rename_source_key(name, renames, converters)[0]
        mapped[target] = name
        kinds[target] = ggml_type
    missing = sorted(n for n in wanted if n not in mapped and not (n == "lm_head.weight" and config.tie_word_embeddings))
    unused = sorted(n for n in mapped if n not in wanted)
    lora = [n for n in wanted if n.rsplit(".", 2)[-2] in LORA and n in kinds]
    packed = [n for n in lora if kinds[n] not in gguf_packed._UNPACKED_TYPES]
    print(f"  모델 파라미터 {len(wanted)}개, 빠진 것 {len(missing)}개 {missing[:4]}, 남는 것 {len(unused)}개 {unused[:4]}")
    print(f"  LoRA를 붙일 층 {len(lora)}개 가운데 양자화 블록 그대로인 것 {len(packed)}개")
    return not missing


if __name__ == "__main__":
    paths = [p for pattern in sys.argv[1:] for p in sorted(glob.glob(pattern))]
    results = []
    for p in paths:
        try:
            results.append(check(p))
        except Exception as error:  # 하나가 실패해도 나머지를 본다
            print(f"  실패 {type(error).__name__}: {str(error)[:400]}")
            results.append(False)
    raise SystemExit(0 if results and all(results) else 1)

"""설치 확인. GPU 메모리는 거의 쓰지 않는다(4x4 행렬 곱 한 번).

uv run --frozen python scripts/check_env.py            전체 확인
uv run --frozen python scripts/check_env.py --no-gpu   GPU를 건드리지 않고 가져오기만 확인
"""

import argparse
import importlib
import importlib.metadata as meta
import sys

PACKAGES = ["torch", "transformers", "trl", "peft", "bitsandbytes", "accelerate", "datasets", "gguf", "triton", "xformers", "kiwipiepy", "jsonschema"]


def version(name: str) -> str:
    for dist in (name, f"{name}-windows"):
        try:
            return meta.version(dist)
        except meta.PackageNotFoundError:
            continue
    return "?"


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--no-gpu", action="store_true")
    args = parser.parse_args()
    failed = []

    print("python", sys.version.split()[0])
    # unsloth는 transformers, trl, peft보다 먼저 불러야 고친 부분이 적용된다
    for name in ["unsloth", *PACKAGES]:
        try:
            importlib.import_module(name)
            print(f"  ok   {name} {version(name)}")
        except Exception as error:  # 하나가 실패해도 나머지를 계속 확인한다
            failed.append(name)
            print(f"  실패 {name}: {type(error).__name__}: {str(error)[:300]}")

    if not args.no_gpu:
        import torch

        if not torch.cuda.is_available():
            print("  실패 CUDA가 보이지 않는다")
            return 1
        free, total = torch.cuda.mem_get_info()
        arch = torch.cuda.get_arch_list()
        major, minor = torch.cuda.get_device_capability()
        print(f"gpu {torch.cuda.get_device_name()} sm_{major}{minor}, torch CUDA {torch.version.cuda}, 빈 메모리 {free / 2**30:.1f}/{total / 2**30:.1f}GiB, bf16 {torch.cuda.is_bf16_supported()}")
        if f"sm_{major}{minor}" not in arch:
            failed.append("arch")
            print(f"  실패 이 torch는 이 카드를 지원하지 않는다: {arch}")
        a = torch.eye(4, device="cuda", dtype=torch.bfloat16)
        assert torch.equal(a @ a, a)
        from bitsandbytes.nn import Linear4bit

        layer = Linear4bit(64, 64, bias=False, compute_dtype=torch.bfloat16, quant_type="nf4").to("cuda")
        layer(torch.ones(1, 64, device="cuda", dtype=torch.bfloat16)).sum().item()
        print(f"  ok   4비트 연산. 이 프로세스가 잡은 텐서 메모리 {torch.cuda.max_memory_allocated() / 2**20:.2f}MiB")

    print("실패: " + ", ".join(failed) if failed else "모두 통과")
    return 1 if failed else 0


if __name__ == "__main__":
    raise SystemExit(main())

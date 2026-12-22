"""2단계. 좋은 말투와 나쁜 말투를 짝지어 주고 좋은 쪽으로 기울인다(DPO). 1단계 어댑터에서 이어서 한다.

uv run --frozen python scripts/train_dpo.py --base <같은 파일.gguf> --adapter runs/sft-01/adapter --data data/dpo.jsonl --out runs/dpo-01
"""

import argparse
from pathlib import Path

import common  # 다른 라이브러리보다 먼저

from datasets import Dataset
from trl import DPOConfig, DPOTrainer


def main():
    p = argparse.ArgumentParser()
    p.add_argument("--base", required=True)
    p.add_argument("--adapter", required=True)
    p.add_argument("--data", required=True)
    p.add_argument("--place", choices=["campus", "office"], help="이 장소의 자료만 쓴다")
    p.add_argument("--out", required=True)
    p.add_argument("--max-length", type=int, default=2560)
    p.add_argument("--lr", type=float, default=5e-6)
    p.add_argument("--beta", type=float, default=0.1)
    p.add_argument("--epochs", type=float, default=1)
    p.add_argument("--max-steps", type=int, default=-1)
    p.add_argument("--accum", type=int, default=8)
    p.add_argument("--holdout", type=float, default=0.1)
    p.add_argument("--offload", action="store_true", help="메모리가 모자랄 때 층 일부를 RAM에 둔다")
    p.add_argument("--cpu", action="store_true")
    a = p.parse_args()

    out = Path(a.out)
    model, tokenizer = common.load(a.base, a.max_length, adapter=a.adapter, trainable=True, offload=a.offload)
    train, held = common.split(common.read(a.data, a.place), a.holdout)
    train = Dataset.from_list(common.dpo_rows(tokenizer, train, a.max_length))
    held = Dataset.from_list(common.dpo_rows(tokenizer, held, a.max_length)) if held else None

    trainer = DPOTrainer(
        model=model,
        ref_model=None,  # 따로 올리지 않는다. 이어받은 1단계 어댑터의 처음 상태가 기준이 된다
        processing_class=tokenizer,
        train_dataset=train,
        eval_dataset=held,
        args=DPOConfig(
            output_dir=str(out / "checkpoints"),
            max_length=a.max_length,
            beta=a.beta,
            # 기준 확률을 미리 한 번만 구해 두면 학습 중 앞먹임이 절반으로 준다
            precompute_ref_log_probs=True,
            precompute_ref_batch_size=1,
            per_device_train_batch_size=1,
            per_device_eval_batch_size=1,
            gradient_accumulation_steps=a.accum,
            num_train_epochs=a.epochs,
            max_steps=a.max_steps,
            learning_rate=a.lr,
            warmup_steps=5,
            optim="adamw_torch" if a.cpu else "adamw_8bit",
            bf16=not a.cpu,
            fp16=False,
            use_cpu=a.cpu,
            logging_steps=1,
            eval_strategy="epoch" if held else "no",
            save_strategy="epoch",
            save_total_limit=3,
            dataset_num_proc=None,  # 1로 적으면 datasets가 프로세스를 새로 띄운다
            dataloader_num_workers=0,
            report_to="none",
            seed=3407,
        ),
    )
    trainer.train()
    common.report_memory()
    common.export(model, tokenizer, out)


if __name__ == "__main__":
    main()

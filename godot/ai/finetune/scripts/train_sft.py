"""1단계. 좋은 답을 그대로 배우게 한다(SFT).

uv run --frozen python scripts/train_sft.py --base <서버가 쓰는 파일.gguf> --data data/sft.jsonl --out runs/sft-01
"""

import argparse
from pathlib import Path

import common  # 다른 라이브러리보다 먼저

from datasets import Dataset
from trl import SFTConfig, SFTTrainer


def main():
    p = argparse.ArgumentParser()
    p.add_argument("--base", required=True, help=".gguf 파일이나 HF 모델 폴더")
    p.add_argument("--data", required=True)
    p.add_argument("--place", choices=["campus", "office"], help="이 장소의 자료만 쓴다")
    p.add_argument("--out", required=True)
    p.add_argument("--max-length", type=int, default=2560, help="지금 자료는 가장 긴 것이 2,498토큰이다(check_data.py)")
    p.add_argument("--rank", type=int, default=16)
    p.add_argument("--alpha", type=int, default=16)
    p.add_argument("--lr", type=float, default=1e-4)
    p.add_argument("--epochs", type=float, default=2)
    p.add_argument("--max-steps", type=int, default=-1)
    p.add_argument("--batch", type=int, default=1)
    p.add_argument("--accum", type=int, default=8)
    p.add_argument("--holdout", type=float, default=0.1)
    p.add_argument("--resume", action="store_true")
    p.add_argument("--offload", action="store_true", help="메모리가 모자랄 때 층 일부를 RAM에 둔다")
    p.add_argument("--cpu", action="store_true", help="작은 모델로 순서만 확인할 때")
    a = p.parse_args()

    out = Path(a.out)
    model, tokenizer = common.load(a.base, a.max_length, offload=a.offload)
    model = common.add_lora(model, a.rank, a.alpha)
    train, held = common.split(common.read(a.data, a.place), a.holdout)
    train = Dataset.from_list(common.sft_rows(tokenizer, train, a.max_length))
    held = Dataset.from_list(common.sft_rows(tokenizer, held, a.max_length)) if held else None

    trainer = SFTTrainer(
        model=model,
        processing_class=tokenizer,
        train_dataset=train,
        eval_dataset=held,
        args=SFTConfig(
            output_dir=str(out / "checkpoints"),
            max_length=a.max_length,
            per_device_train_batch_size=a.batch,
            per_device_eval_batch_size=1,
            gradient_accumulation_steps=a.accum,
            num_train_epochs=a.epochs,
            max_steps=a.max_steps,
            learning_rate=a.lr,
            warmup_steps=5,
            lr_scheduler_type="cosine",
            weight_decay=0.01,
            optim="adamw_torch" if a.cpu else "adamw_8bit",
            bf16=not a.cpu,
            fp16=False,
            use_cpu=a.cpu,
            logging_steps=1,
            eval_strategy="epoch" if held else "no",
            save_strategy="epoch",
            save_total_limit=3,
            dataset_num_proc=1,  # Windows에서는 여러 프로세스로 나누면 오히려 멈춘다
            dataloader_num_workers=0,
            report_to="none",
            seed=3407,
        ),
    )
    trainer.train(resume_from_checkpoint=a.resume or None)
    if held:
        print("평가 손실", trainer.evaluate()["eval_loss"])
    common.report_memory()
    common.export(model, tokenizer, out)


if __name__ == "__main__":
    main()

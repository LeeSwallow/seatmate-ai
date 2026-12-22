# 말투 파인튜닝 방법 조사 (2026-12-22)

조사하고, 작업 폴더를 만들고, **아주 작은 가짜 모델로 전체 순서를 CPU에서 돌려 봤다. 진짜 모델은 아직 학습하지 않았다.** GPU 메모리와 걸리는 시간은 첫 학습 때 재야 한다.

## 결론

| 항목 | 고른 것 |
|---|---|
| 도구 | Unsloth 2026.12.14. Windows에서 바로 돌린다(WSL 없이) |
| 바탕 모델 | 앱이 실제로 쓰는 파일 그대로: unsloth `gemma-4-12B-it-qat-UD-Q4_K_XL.gguf` (6.72GB) |
| 방식 | LoRA r=16. 먼저 좋은 답을 배우고(SFT), 그다음 좋은 답과 나쁜 답을 비교해 배운다(DPO) |
| 앱에 넣는 법 | 합치지 않는다. LoRA만 GGUF로 뽑아 llama.cpp `--lora`로 얹는다 |
| 평가 | 규칙 검사기(`ai/tone/lint.py`) + 처음 보는 문제 69개(대학교 64개) + 사람이 가리고 고르기. 돈 드는 심판 모델은 쓰지 않는다 |

이 방식을 고른 까닭은 세 가지다.

1. **학습한 파일과 쓰는 파일이 같다.** 양자화된 GGUF를 풀지 않고 그 위에 LoRA를 학습한다(Unsloth의 `gguf_packed`). 다시 양자화하면서 말투가 깎일 일이 없다.
2. **켜고 끌 수 있다.** 모델은 그대로 두고 LoRA 파일만 바꾸면 되므로 전후 비교와 되돌리기가 쉽다.
3. **메모리가 맞는다.** 12B의 QLoRA는 길이 2,048에서 약 11GB다(Google 표). 우리 자료는 가장 긴 것이 2,498토큰이다.

## 만들어 둔 것

폴더: `D:/Workspace/Projects/SeatMate-Godot/ai/finetune` (약 4.6GB). 파이썬과 캐시까지 안에 있어서 폴더를 지우면 거의 다 없어진다.

| 파일 | 하는 일 |
|---|---|
| `pyproject.toml`, `uv.lock` | 버전 고정(패키지 96개) |
| `env.ps1` | 명령을 쓰기 전에 먼저 읽는 설정. 캐시 위치, 통계 전송 끄기, 인터넷 끊기 |
| `scripts/check_env.py` | 라이브러리와 GPU가 보이는지 확인. 텐서 32MiB만 쓴다 |
| `scripts/check_gguf_header.py` | GGUF 앞부분만 받아 학습할 수 있는 파일인지 확인 |
| `scripts/check_data.py` | 자료의 토큰 길이, JSON 모양, 중복 확인 |
| `scripts/train_sft.py`, `scripts/train_dpo.py` | 1단계, 2단계 학습 |
| `scripts/ask_server.py` | 떠 있는 서버에 시험 문제를 묻고 답을 모은다 |
| `scripts/smoke_cpu.py` | 가짜 모델로 전체 순서를 돌려 보는 시험 |
| `data/reply-schema.json` | `server/prompt.ts`의 `FORMAT`을 옮긴 것. 스키마를 고치면 이것도 다시 뽑는다 |
| `tools/llama.cpp-b11873` | 변환 스크립트(소스) |

### 고정한 버전

Python 3.13, torch 2.14.1+cu130, unsloth 2026.12.14, unsloth-zoo 2026.12.11, transformers 5.18.0, trl 1.20.0, peft 0.22.0, bitsandbytes 0.51.0, accelerate 1.16.0, datasets 4.8.5, gguf 0.19.0.

- RTX 50 시리즈(sm_120)는 CUDA 12.8 이상으로 만든 torch가 필요하다. 이 PC에서 cu130이 도는 것을 확인했다. Unsloth가 torch 2.15 미만을 요구해서 최신인 2.16은 쓸 수 없다.
- GGUF를 바탕으로 학습하려면 transformers 5.18.0 이상이어야 하고, Unsloth는 5.18.0 이하를 요구한다. 그래서 **5.18.0만 맞는다. 따로 올리지 않는다.**
- xformers는 torch 2.14.1과 맞지 않아 안 불러와진다. PyTorch 기본 어텐션을 대신 쓰므로 문제는 없다.

## 실행 순서

모든 명령은 PowerShell에서 이 폴더로 가서 `env.ps1`을 먼저 읽고 쓴다. **학습 중에는 Godot, llama-server, 음성 서버를 모두 끈다.**

```powershell
Set-Location D:\Workspace\Projects\SeatMate-Godot\ai\finetune
. .\env.ps1

# 0. 설치와 확인 (이미 했다. 폴더를 새로 만들 때만)
uv sync --frozen
uv run --frozen python scripts/check_env.py

# 1. 바탕 모델 자리. 서버가 쓰는 파일과 같은 파일이어야 한다
$base = 'D:\경로\gemma-4-12B-it-qat-UD-Q4_K_XL.gguf'
(Get-FileHash $base -Algorithm SHA256).Hash   # 90fd44e29e0d7cffeb0fd00dc73cfdab9ed0b0e95306ecf7821ea634c940c370

# 2. 자료 확인
uv run --frozen python scripts/check_data.py --data ../tone/seed.jsonl --place campus --tokenizer data/tokenizers/gemma-4-12B-it --cpu

# 3. 몇 걸음만 돌려 메모리와 속도를 먼저 본다
uv run --frozen python scripts/train_sft.py --base $base --data ../tone/seed.jsonl --place campus --out runs/sft-try --max-steps 5

# 4. 1단계: 좋은 답 배우기
uv run --frozen python scripts/train_sft.py --base $base --data ../tone/seed.jsonl --place campus --out runs/sft-01

# 5. 2단계: 좋은 답과 나쁜 답 비교
uv run --frozen python scripts/train_dpo.py --base $base --adapter runs/sft-01/adapter --data data/dpo.jsonl --place campus --out runs/dpo-01
```

끝나면 `runs/.../gguf/*.gguf`에 LoRA가 생긴다.

모델을 새로 받을 때:

```powershell
curl.exe -L -o $base https://huggingface.co/unsloth/gemma-4-12B-it-qat-GGUF/resolve/980b060c40a8539ac159e0501a3e0f66a6365af3/gemma-4-12B-it-qat-UD-Q4_K_XL.gguf
```

### 앱에 얹기

```powershell
llama-server.exe -m $base --lora runs\dpo-01\gguf\<이름>-lora-f16.gguf -ngl 99 -c 8192 -np 1 --jinja --reasoning off --host 127.0.0.1 --port 18170

# 서버를 끄지 않고 세기 바꾸기. 0이면 끈 것이다
Invoke-RestMethod http://127.0.0.1:18170/lora-adapters -Method Post -ContentType application/json -Body '[{"id":0,"scale":0.8}]'
```

- 요청 하나에만 `"lora":[{"id":0,"scale":0}]`을 넣을 수도 있다. `/v1/chat/completions`에서 되는 것을 확인했다.
- **`--lora-scaled D:\...gguf:0.8`은 Windows에서 안 된다.** 드라이브 글자 뒤의 `:`까지 나눠 버린다(b11873 소스에서 확인). 위처럼 `--lora`로 얹고 세기를 따로 정한다.
- MTP(여러 단어 미리 추측)를 함께 쓰면 적중률이 떨어질 수 있다. 추측용 모델은 원래 말투로 학습됐기 때문이다. 켠 것과 끈 것의 속도를 따로 잰다.

## 자료

`ai/tone/seed.jsonl`을 그대로 쓸 수 있다. 잰 값은 이렇다(Gemma 4 토크나이저).

| | 줄 수 | 전체 토큰(가운데값 / 최대) | 배우는 답(가운데값 / 최대) |
|---|---:|---:|---:|
| 대학교만 | 269 | 2,330 / 2,460 | 43 / 115 |
| 전부 | 719 | 2,356 / 2,498 | 43 / 115 |

- Qwen3.5 토크나이저로는 가장 긴 것이 2,328토큰이다.
- 토큰의 98%가 시스템 프롬프트라 메모리와 시간은 거의 프롬프트가 쓴다. 최대 길이는 2,560으로 잡았다.
- Unsloth 문서는 최소 100줄, 되도록 1,000줄 이상을 권한다. 대학교 269줄은 **시작은 되지만 넉넉하지 않다.**
- 평가용 10%는 장면(`group`)째로 뺀다. 같은 답이 양쪽에 들어간 경우는 0개였다.

### 학습 전에 고칠 것: `memory`가 모두 비어 있다

지금 seed 719줄은 `memory`가 전부 빈 글이다. 이대로 배우면 모델이 **새 사실을 기억에 적지 않는 버릇**이 들 수 있다. `actions`도 668줄이 비어 있다. 기억을 적는 예를 넣거나, 학습 뒤에 기억과 명령 시험을 따로 봐서 나빠지지 않았는지 확인해야 한다.

### 2단계(DPO) 자료 만들기

한 줄 모양은 `{"group", "place", "messages", "chosen", "rejected"}`다.

1. 1단계를 마친 모델에게 seed의 질문을 여러 번 묻는다.
2. `lint.py`에서 error가 나온 답이 `rejected`다. 번역투, 존댓말 섞임, 조수 말투 같은 것이다.
3. `chosen`은 저장소의 원래 대사나, 검사를 통과하고 **사람이 고른** 답이다.
4. 둘 다 JSON 모양이 맞고 길이가 비슷해야 한다. 한쪽만 짧거나 JSON이 깨져 있으면 말투가 아니라 그 차이를 배운다.
5. `safety`, `actions`, `memory`는 둘을 같게 둔다. 다른 것은 `text`(필요하면 `emotion`)뿐이어야 한다.

비슷한 사례로 `sdgb-ai/ko-anti-cliche-gemma4-12b`가 428쌍으로 번역투 표현을 96.3% 없앴다고 한다(제작자가 잰 값).

짝을 못 만들고 "좋다/나쁘다" 표시만 있으면 KTO를 쓴다. 짝이 필요 없고, 한 번에 답 하나만 올리므로 메모리도 덜 든다. ORPO는 TRL 1.20에서 아직 실험 기능이라 쓰지 않는다.

## JSON 모양 지키기

- 학습 답은 앱의 스키마로 검사하고, 키 순서와 띄어쓰기를 하나로 맞춰 넣는다. `common.py`가 한다. 틀린 줄이 있으면 멈춘다.
- 손실은 마지막 답에만 준다. 시스템 프롬프트와 앞 대화는 배우지 않는다.
- 지난 하린의 말은 JSON이 아니라 대사만 넣는다. 앱이 그렇게 보낸다.
- 실제로 쓸 때는 llama.cpp가 스키마로 모양을 강제한다. 파인튜닝은 그 틀 안의 **말**을 고치는 일이다.
- 강제하지 않았을 때도 스스로 모양을 지키는지 `ask_server.py --no-schema`로 본다. 여기서 크게 떨어졌으면 학습이 지나친 것이다.

### 틀 때문에 틀리기 쉬운 곳

Unsloth 문서는 내보낸 뒤 결과가 나쁜 가장 흔한 까닭으로 학습과 서버의 채팅 틀이 다른 것을 꼽는다. 스크립트에서 이렇게 막았고, 가짜 모델로 토큰까지 같은 것을 확인했다.

| 함정 | 처리 |
|---|---|
| Gemma 4는 추론을 꺼도 답 앞에 빈 추론 표시(`<\|channel>thought` 줄과 `<channel\|>`)가 붙는다 | 학습 프롬프트에도 똑같이 붙인다. 서버는 `--jinja --reasoning off`로 띄운다 |
| 문장 시작 표시가 두 번 들어간다 | TRL이 붙이는 만큼 미리 뺀다 |
| Gemma의 끝 표시는 `<turn\|>`인데 TRL이 `<eos>`를 덧붙인다 | 끝 표시를 `<turn\|>`로 바꿔 둔다 |
| Qwen 틀은 맨 앞이 아닌 `system` 글을 거부한다 | 상태 글을 바로 앞 사용자 글에 붙인다. **Qwen을 쓰면 앱도 똑같이 보내야 한다** |

## 설정과 메모리

| | SFT | DPO |
|---|---|---|
| 학습률 | 1e-4 | 5e-6 |
| 반복 | 2번 | 1번 |
| 묶음 | 1개씩, 8번 모아 한 걸음 | 한 쌍씩, 8번 모아 한 걸음 |
| 최대 길이 | 2,560 | 2,560 |
| 그 밖에 | r=16, alpha=16, dropout 0 | beta 0.1, 기준 확률은 미리 계산 |

문서의 권장 범위(r 16~32, 1~3번 반복, 학습률 2e-4~5e-6)에서 조심스러운 쪽으로 골랐다. 우리 자료로 맞춘 값은 아니다. 학습 손실이 0.2 아래로 내려가면 외우고 있다는 뜻이니 반복을 줄인다.

아래 표는 찾은 숫자다. **이 PC에서 잰 값이 아니다.**

| 구성 | 최대 메모리 | 출처 |
|---|---:|---|
| Gemma 4 12B QLoRA, 길이 2,048 | 약 11GB | Google |
| Gemma 4 E4B QLoRA, 길이 2,048 | 약 9GB | Google |
| Gemma 4 26B-A4B QLoRA | 약 21GB (안 됨) | Google |
| Qwen3.5-4B, GGUF 그대로 학습 | 4.36GB (풀어서 하면 9.29GB) | Unsloth |
| Qwen3-8B Q4_K_M DPO, 1,024토큰 2쌍 | 16.3GiB | Unsloth PR #21159 |

- **SFT는 될 것으로 본다. DPO는 모자랄 수 있다.** 우리 DPO는 한 번에 약 4,900토큰을 올리는데, 마지막 줄의 8B 시험이 4,096토큰에 16.3GiB였다(24GB 카드에서 잰 값이라 그대로 비교할 수는 없다).
- 두 답이 함께 쓰는 프롬프트를 한 번만 계산하는 기능이 Unsloth에 있지만 Gemma 4에서는 켜지지 않는다. 한 줄이 1,024토큰(Gemma가 가까이 보는 범위)을 넘으면 건너뛰게 돼 있다(설치된 소스에서 확인).
- 모자라면 이 순서로 줄인다.
  1. 다른 프로그램을 모두 끈다.
  2. `--offload`를 붙인다. 층 일부를 RAM에 두므로 느려진다(이 PC에서 안 해 봤다).
  3. DPO에만 짧은 시스템 프롬프트를 쓴 자료를 따로 만든다. 한 줄이 1,000토큰이면 SFT보다 가볍다. 대신 실제 프롬프트에서도 효과가 남는지 평가에서 확인한다.
  4. KTO로 바꾼다.
- 26B는 `--offload`로 5~6GB에도 된다고 Unsloth가 적었지만 RAM이 31GB뿐이고 느리다. 권하지 않는다.
- Unsloth는 메모리가 남으면 속도를 위해 가중치당 1바이트를 더 쓴다. 16GB에서는 부담이라 꺼 뒀다(`UNSLOTH_GGUF_LORA_INT8=0`).

## 합치지 않는 까닭

| | LoRA 얹기 (선택) | 합쳐서 다시 양자화 |
|---|---|---|
| 양자화된 QAT 파일 위에 되나 | 된다. 학습한 바로 그 파일이라 가장 잘 맞는다 | 안 된다. 양자화 전 원본(약 24GB)이 필요하다 |
| 말투 손실 | 없음 | 낮은 비트로 다시 양자화하면 작은 LoRA는 반올림으로 사라질 수 있다(Unsloth 문서) |
| QAT 이점 | 그대로 | 잃을 수 있다. Unsloth가 잰 값으로 그냥 Q4_0으로 바꾸면 24.8%만 원래 값과 맞았다 |
| 이 PC에서 | 약 130MB 파일 하나(r=16, 계산값) | 원본, 합친 것, 변환한 것이 각각 약 24GB라 70GB쯤 필요하고 RAM 31GB도 빠듯하다 |
| 단점 | 조금 느려질 수 있다 | 없음 |

`llama.cpp`에 구조가 같은 모델이면 다른 양자화 파일에도 얹을 수 있다. 다만 학습한 파일에서 가장 정확하다.

꼭 합쳐야 한다면 순서는 이렇다. **해 보지 않았다.**

1. `google/gemma-4-12B-it-qat-q4_0-unquantized`(rev `b6ed8627`)를 bf16으로 읽어 LoRA를 합친다. 4비트 위에 합치면 오차가 쌓인다.
2. `convert_hf_to_gguf.py <합친 폴더> --outtype bf16 --outfile merged-bf16.gguf`
3. `llama-imatrix.exe -m merged-bf16.gguf -f calib.txt -o imatrix.gguf` (`calib.txt`는 우리 프롬프트와 답)
4. `llama-quantize.exe --imatrix imatrix.gguf merged-bf16.gguf out.gguf Q4_K_M`
5. LoRA를 얹은 것과 합친 것을 같은 문제로 비교하고, 합친 쪽이 나쁘면 버린다.

## 평가

```powershell
# 서버를 --lora로 띄운 채로, 끈 답과 켠 답을 따로 받는다
uv run --frozen python scripts/ask_server.py --url http://127.0.0.1:18170 --eval ../tone/eval.jsonl --place campus --scale 0 --out runs/eval/before.jsonl
uv run --frozen python scripts/ask_server.py --url http://127.0.0.1:18170 --eval ../tone/eval.jsonl --place campus --scale 1 --out runs/eval/after.jsonl
uv run --frozen python ../tone/lint.py --eval ../tone/eval.jsonl --replies runs/eval/before.jsonl
uv run --frozen python ../tone/lint.py --eval ../tone/eval.jsonl --replies runs/eval/after.jsonl
```

`--place campus`로 모으면 회사 문제는 `lint.py`가 "대답이 없다"로 센다. 전체 점수 말고 대학교 문제만 본다.

1. **평가 손실**: 학습이 끝날 때 나온다. 내려가다 다시 오르면 외우기 시작한 것이다. 앞 단계의 저장본을 쓴다.
2. **규칙 검사**: 반말 유지, 번역투, 금지 표현, 다른 나라 말 섞임, 위기 표현에 `crisis`를 고르는지. 씨앗 값(`--seed`)을 3개쯤 바꿔 평균을 본다.
3. **나빠지지 않았는지**: JSON 모양, 명령 실행, 기억 적기, 위기 대응. 하나라도 떨어지면 말투가 좋아져도 쓰지 않는다.
4. **사람이 고르기**: 켠 답과 끈 답을 순서를 섞어 나란히 놓고 어느 쪽인지 모른 채 고른다. 마지막 판단은 이것이다.

검사 규칙으로 나쁜 답을 골라 학습했으므로 같은 규칙의 점수는 좋아지는 게 당연하다. **2번이 좋아졌다는 것만으로 성공이라고 하지 않는다.** 로컬 모델을 심판으로 쓰는 것은 이상한 답을 추려 내는 데까지만 한다. 자기와 비슷한 말투를 좋게 보는 경향이 있다.

## 다른 바탕 모델

같은 스크립트에서 `--base`만 바꾼다. "헤더 확인"은 진짜 파일의 앞부분 40MB만 받아 텐서 이름과 형식이 모두 맞는지 본 것이다.

| 모델 | 헤더 확인 | 메모 |
|---|---|---|
| Gemma 4 12B QAT (unsloth, Google 파일 둘 다) | 통과. LoRA 붙일 층 328/328 | 1순위 |
| Gemma 4 E4B QAT | 통과. 258/258 | 메모리가 모자라거나 가벼운 판을 만들 때 |
| Qwen3.5-9B UD-Q4_K_XL | 통과. 200/200 | Unsloth가 이 모델에 bitsandbytes 4비트 학습은 권하지 않는다. GGUF 그대로 학습하면 피할 수 있다. 한국어에 외국어가 잘 섞인다 |
| Midm-2.0-Base 11.5B (MIT), Kanana-1.5-8B-2505 (Apache 2.0), A.X-4.0-Light 7B (Apache 2.0) | 안 해 봄 | 국산. 앞의 둘은 Llama, 뒤는 Qwen2 구조라 될 것으로 본다. 모두 2025년 모델이다 |
| Kanana-2, HyperCLOVA X SEED Think 14B, EXAONE 4.5 | 제외 | 판매 조건이 까다롭거나, 저장소의 코드를 실행해야 하거나, 비상업용이다 |

Gemma 4가 아니면 `--base`를 바꾸는 것 말고도 `common.py`의 `TARGETS`에 층 이름이 맞는지 본다. Llama와 Qwen2는 기본값으로 된다.

## 다른 도구

| 도구 | 판단 |
|---|---|
| TRL + PEFT만 | 예비. 원본을 NF4 4비트로 읽어 학습한다(`--base`에 HF 폴더를 주면 된다). 서버 파일과 양자화가 달라 말투가 조금 달라질 수 있고 24GB를 받아야 한다 |
| Axolotl 0.22.0 | Gemma 4와 Qwen3.5를 지원하지만 Windows에서는 WSL2나 Docker를 권한다. GPU 여러 장에서 쓸 때 볼 만하다 |
| LLaMA-Factory 0.9.5 | 화면이 있어 쉽지만 마지막 버전이 5월이고 지원 목록에서 Gemma 4를 찾지 못했다 |

**WSL2를 쓰지 않는 까닭**: Unsloth가 Windows를 바로 지원하고, 개발자가 RTX 5090, Windows 11, 우리와 같은 torch 2.14.1+cu130에서 잰 기록이 있다(PR #22849). WSL2는 가상 디스크가 따로 커지고 메모리를 나눠 써야 한다. Windows에서 막히면 그때 Ubuntu에 같은 버전을 깐다.

## 확인한 것과 확인하지 못한 것

확인했다(직접 돌림).

- 설치, 라이브러리 13개, GPU 인식, 4비트 연산: 통과. GPU 사용량은 앞뒤 모두 178MiB.
- 가짜 Gemma 4와 가짜 Qwen3.5로 만들기 → Q4_0 → SFT → DPO → GGUF LoRA → llama-server `--lora`: 둘 다 통과.
  - 학습 쪽과 서버의 프롬프트가 토큰까지 같았다.
  - 다음 단어 확률(로그)의 차이는 가장 큰 것이 Gemma 0.017, Qwen 0.006이었다. LoRA를 얹으면 확률이 실제로 바뀌었다.
- seed 719줄이 모두 스키마에 맞고 2,560토큰 안에 든다.

확인하지 못했다.

- **진짜 12B를 이 GPU에서 학습하는 것.** 양자화된 그대로 학습하는 부분은 GPU 전용이라 위 시험에 들어 있지 않다. CPU에서는 풀어서 학습했다.
- 최대 메모리, 걸리는 시간, 말투가 실제로 좋아지는지.
- 12B QAT 학습이 실패한다는 Unsloth 이슈 #22362가 아직 열려 있다. 고친 코드(PR #22381)가 12-09에 들어갔고 우리 버전은 그 뒤 것이다. 그래서 3번 명령으로 5걸음만 먼저 돌린다. 여기서 막히면 E4B로 확인하고, 안 되면 TRL + PEFT 방식으로 바꾼다.
- 서버를 b13598로 바꿨을 때. 시험은 b11873으로 했다. LoRA 파일을 만든 뒤 한 번 얹어 보면 된다.

시험을 다시 돌리려면:

```powershell
uv run --frozen python scripts/smoke_cpu.py --arch gemma4 --llama-bin D:/AI/llm/bin/llama-b11873-cuda13
uv run --frozen python scripts/smoke_cpu.py --arch qwen35 --llama-bin D:/AI/llm/bin/llama-b11873-cuda13
```

## 라이선스

- **모델**: Gemma 4와 Qwen3.5-9B는 Apache 2.0. LoRA를 만들어 Steam에서 함께 팔 수 있다. 라이선스 글과 고쳤다는 표시를 넣는다.
- **학습 도구**: Unsloth는 Apache 2.0이라고 적혀 있지만 설치된 파일 가운데 272개(GGUF 학습 부분 포함)는 머리글이 AGPL-3.0이다. unsloth-zoo는 LGPL-3.0 이상이다. **내 PC에서 학습에만 쓰고 앱에는 넣지 않는다.** 보통 도구의 라이선스는 만든 LoRA 파일까지 미치지 않지만 법률 검토는 아니다.
- transformers, TRL, PEFT, accelerate, datasets는 Apache 2.0, bitsandbytes와 llama.cpp는 MIT다.
- **자료**: 지금 seed는 저장소의 본인 대사라 문제가 없다. 바깥 자료를 더하면 하나씩 확인한다.

## 받은 것

| 파일 | 주소 | 확인 값 |
|---|---|---|
| llama.cpp b11873 소스(압축을 푼 뒤 zip은 지움) | https://github.com/ggml-org/llama.cpp/archive/b083c384f.zip | sha256 `298dc48e9fc70590fb877a5b60528e91992f6e5c6665ce8a7700dc2629f64269` |
| Gemma 4 12B 토크나이저와 설정 | google/gemma-4-12B-it, rev `43c9d014` | tokenizer.json `9788bdb6a021…` |
| Gemma 4 E4B 토크나이저와 설정 | google/gemma-4-E4B-it, rev `4ecc2ba6` | tokenizer.json `91d9cf86906f…` |
| Qwen3.5-9B 토크나이저와 설정 | Qwen/Qwen3.5-9B, rev `c2022362` | tokenizer.json `5f9e4d4901a9…` |
| 파이썬 패키지 96개 | PyPI, download.pytorch.org/whl/cu130 | `uv.lock`에 모두 있음 |

모델 본문은 받지 않았다. 헤더 확인용 조각 4개(160MB)와 시험 결과물은 지웠다. 토크나이저는 `main`에서 받았고 rev는 같은 날 나중에 조회한 값이다.

폴더 밖에 남은 것은 작은 파일 셋이다. 지워도 된다.

- `%USERPROFILE%\.triton\cache\AGQ5SFPJ…\cuda_utils.cp313-win_amd64.pyd` (53KB)
- `%USERPROFILE%\.cache\unsloth\cpu_bf16_probe.json` (114바이트)
- `%USERPROFILE%\AppData\Local\Temp\x` (curl 시험)

앞의 둘은 `env.ps1`에서 캐시 위치를 안쪽으로 돌려 더 생기지 않는다.

## 출처

- Unsloth GGUF 학습: https://unsloth.ai/docs/get-started/fine-tuning-llms-guide/gguf-training
- Gemma 4 학습: https://unsloth.ai/docs/models/gemma-4/train
- Gemma 4 QAT: https://unsloth.ai/docs/models/gemma-4/qat
- Windows와 RTX 50, 같은 torch: https://github.com/unslothai/unsloth/pull/22849
- Gemma 4 GGUF 학습 지원: https://github.com/unslothai/unsloth/pull/20914
- DPO 메모리: https://github.com/unslothai/unsloth/pull/21159
- 12B QAT 학습 실패 이슈: https://github.com/unslothai/unsloth/issues/22362
- Google 메모리 표: https://gemma.ai/tuning/ (ai.google.dev/gemma/docs/tune에서 넘어간다)
- TRL: https://huggingface.co/docs/trl
- Axolotl: https://github.com/axolotl-ai-cloud/axolotl
- LLaMA-Factory: https://github.com/hiyouga/LLaMA-Factory
- 번역투 LoRA 사례: https://huggingface.co/sdgb-ai/ko-anti-cliche-gemma4-12b

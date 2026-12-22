# 로컬 LLM 후보 조사 (2026-12-22)

웹 조사와 파일 헤더 확인까지만 했다. **GPU로 돌려 본 모델은 없다.** 속도와 한국어 품질은 벤치마크에서 직접 재야 한다.

## 결론

벤치마크할 모델은 세 개다. 셋 다 Apache 2.0이라 Steam 판매에 쓸 수 있다.

| 순위 | 모델 | 파일 | 역할 |
|---|---|---|---|
| 1 | Gemma 4 12B it QAT | unsloth `UD-Q4_K_XL` 6.72GB | 기본값 후보. GPU에 전부 올라가고, 이 PC에서 말투 파인튜닝을 할 수 있는 유일한 후보 |
| 2 | Gemma 4 26B-A4B it QAT | unsloth `UD-Q4_K_XL` 14.25GB | 품질 비교 기준. 전문가(MoE) 가중치 절반가량을 RAM에 둬야 한다 |
| 3 | KRAFTON Raon-1 mini | KRAFTON `IQ4_XS` 16.21GB | 한국어 대화를 내세운 국산 모델. RAM에 나눠 올리고, 실행 전에 파일 손질이 필요하다 |

말투를 파인튜닝으로 고친다는 조건이 있어서 1번이 가장 유력하다. 2번과 3번이 파인튜닝한 1번보다 확실히 나을 때만 바꾼다.
받을 주소, SHA256, 실행 옵션은 `ai/llm/shortlist.json`에 있다.

## 실제로 시킬 일

Study-Companion의 `server/prompt.ts`를 그대로 실행해 토큰 수를 쟀다(대학교 설정, 할 일 3개, 기억 2개 기준).

| | 시스템 프롬프트 | 상태 정보 | 답 한 개(JSON) |
|---|---:|---:|---:|
| Gemma 4 | 2,081 | 227 | 45 |
| Raon-1 mini | 1,486 | 179 | 40 |
| Qwen3.5 | 1,938 | 219 | 47 |

대화 기록 40개까지 합쳐도 컨텍스트 8K면 넉넉하다. 답이 짧아서 생성 속도보다 **입력을 읽는 시간**이 체감 속도를 정한다.

### 캐시에서 조심할 점

- 지금은 매번 바뀌는 상태 정보가 맨 끝에 붙고 다음 차례에는 사라진다. 그래서 캐시를 300토큰쯤 되돌려야 한다.
- Gemma 4는 최근 1,024토큰만 보는 층이 있고 Raon은 선형 어텐션이라, 캐시를 마음대로 되돌릴 수 없다. llama.cpp가 중간 저장점(context checkpoint)을 만들어 줘야 한다.
- b11873은 저장점 간격(`--checkpoint-min-step`) 기본값이 8,192토큰이다. 우리 입력은 이보다 짧아 저장점이 안 생길 수 있다. 값을 작게 주고, 응답의 `timings`에서 캐시가 실제로 쓰였는지 확인해야 한다.
- Gemma에 `--swa-full`을 쓰면 되돌릴 수는 있지만 8K 기준 캐시가 12B는 608MiB에서 2,688MiB로, 26B는 460MiB에서 1,760MiB로 는다(설정 파일로 계산).
- 끝에 붙는 `system` 메시지는 Gemma와 Raon 템플릿 모두 오류 없이 처리한다(직접 렌더링). 답변에 잘 반영되는지는 따로 봐야 한다.

## 세 후보 자세히

### 1. Gemma 4 12B it QAT

- 구조: 일반(dense) 11.95B. 48층.
- VRAM 추정: 가중치 6.7GB + 캐시 0.6GB(8K) + MTP 0.25GB + 계산용 공간, 합쳐서 약 8GB.
- **Google 공식 Q4_0 파일 대신 unsloth 파일을 쓴다.** unsloth가 잰 값으로, 다음 단어 1순위 예측이 원본(QAT BF16)과 같은 비율이 Google 파일 74.1%, unsloth 파일 88.8%다. 크기도 더 작다. 직접 확인한 값은 아니다.
- QAT 모델은 4비트에 맞춰 학습됐다. unsloth는 더 높은 비트로 올리면 오히려 나빠진다고 적었다. 큰 양자화를 비교하려면 QAT가 아닌 `gemma-4-12b-it-Q5_K_M`(8.41GB)을 쓰는데, 예산을 넘기 쉽다.
- MTP(미리 여러 단어를 추측해 속도를 높이는 기능): b11873에도 있다. RTX 4070 Super에서 55 → 140 tok/s라는 블로그 수치가 있지만 확인되지 않았다. 캐시를 q8_0으로 줄이면 추측이 전부 빗나가는 버그가 있었다고 하니 F16으로 시작한다.
- 파인튜닝: Google 문서 기준 QLoRA에 약 11GB(길이 2,048). 16GB에서 된다.
- 같은 모델에 한국어 번역투를 줄이는 LoRA(`sdgb-ai/ko-anti-cliche-gemma4-12b`, r=16, 428쌍)를 만든 사례가 있다. 목표 표현을 96.3% 없앴다고 한다(제작자 측정). 우리 목표와 방법이 비슷하다.
- 약점: 커뮤니티에서는 "12B도 쓸 만하다"와 "26B부터 쓸 만하다"로 의견이 갈린다.

### 2. Gemma 4 26B-A4B it QAT

- 구조: MoE 25.2B, 한 번에 3.8B만 사용. 30층.
- 파일 헤더를 읽어 계산했다. 전문가 가중치는 층당 0.428GB, 나머지는 1.39GB다. `--n-cpu-moe 17`이면 VRAM 약 8.3GB, RAM 약 7.3GB다. 14~20 사이에서 맞춘다.
- 한국어 근거: 외국어 섞임 시험에서 한국어 답 12개 중 0개. KRAFTON 내부 한국어 대화 시험 90.6점.
- 캐릭터 대화 근거: HiWaifu 앱의 이용자 블라인드 투표에서 손대지 않은 원본이 90일 승률 49.5%였다. 한국어만 따로 낸 수치는 아니다.
- 약점: RAM에 나눠 올리면 입력을 읽는 속도가 크게 떨어진다. 비슷한 구성에서 초당 약 300토큰이라는 보고가 있다. 이 속도면 캐시가 없을 때 시스템 프롬프트만 약 7초다.
- MTP 효과가 작다(1.3배 정도, 블로그 수치).
- 파인튜닝은 QLoRA에 약 21GB가 필요해 이 PC에서는 안 된다.

### 3. KRAFTON Raon-1 mini

- 2026-11-24 공개. 한국어 중심으로 처음부터 학습한 MoE 28.8B, 한 번에 4.3B 사용. 25층.
- 추론 끄기를 공식 지원하고, 제작사가 대화에는 끄기를 권한다.
- 계산: 전문가 가중치 층당 0.585GB, 나머지 2.16GB. `--n-cpu-moe 16`이면 VRAM 약 7.8GB(추측용 모델까지 쓰면 약 8.5GB), RAM 약 8.8GB다. 캐시는 8K에 약 64MB로 아주 작다.
- 한국어 근거: KRAFTON 내부 시험 92.7점으로 비교 모델 중 1위. **제작사가 만든 비공개 시험이라 그대로 믿으면 안 된다.**
- 이용자 평: "빠르고 말을 잘한다", "맥락을 자주 벗어나고 고집이 세다"는 말이 함께 나온다(검색 요약으로만 확인).
- 문제: 정식 GGUF는 공식 llama.cpp에서 열리지 않는다. 추론 강도를 조절하는 텐서 5개(`blk.12/14/16/18/20.ffn_effort_steer.weight`)를 모르기 때문이다. b13598 소스에도 아직 지원이 없다.
- 해결: `ai/llm/strip_raon_steering.py`로 그 5개만 뺀다. 작은 가짜 파일로는 나머지가 바이트까지 같은 것을 확인했고, 진짜 16GB 파일로는 돌려 보지 않았다. 이렇게 빼면 잘 돌아간다는 이용자 보고가 있다.
- 추측용 모델(DFlash2)도 있다. KRAFTON 안내는 `--spec-type draft-dflash`인데 b13598에는 `draft-dflash2`가 따로 있다. 어느 쪽이 맞는지, 공식 빌드에서 되는지는 확인하지 못했다. 먼저 빼고 잰다.
- 파인튜닝은 이 PC에서 사실상 안 된다. 4비트 가중치만 약 16GB다.

## 한국어 근거 비교

| 모델 | 한국어에 외국어 섞임(12개 중) | KRAFTON 한국어 대화 점수 |
|---|---:|---:|
| Raon-1 mini | 시험 안 됨 | 92.7 |
| Gemma 4 26B-A4B | 0 | 90.6 |
| Qwen3.8-27B | 1 | 90.1 |
| Gemma 4 E2B | 0 | 87.6 |
| Qwen3.6-35B-A3B | 1 | 74.5 |
| Qwen3.5-9B | 6 | 시험 안 됨 |
| Qwen4-35B-A3B | 8 | 시험 안 됨 |

- 섞임 시험은 langleak-bench(추론 끔, llama.cpp, 4비트)다. 언어당 12개뿐이라 대략적인 값이다.
- **Gemma 4 12B는 두 시험 모두에 없다.** 가장 유력한 후보인데 한국어 근거가 가장 얇으니 벤치마크에서 먼저 확인해야 한다.
- 반말을 끝까지 지키는지 재는 공개 시험은 찾지 못했다.

## 뺀 모델

| 모델 | 뺀 이유 |
|---|---|
| Qwen4-35B-A3B (12-03 공개) | 한국어 답 12개 중 8개에 중국어나 영어가 섞였다. 고치는 LoRA를 겹쳐 쓰면 0~2개로 준다. 4비트 20.5GB에 별도 표 11.5GB가 더 필요하다 |
| Qwen3.8-27B | 예산 초과. 이 PC의 기존 기록에서도 카드를 거의 다 쓰고 27~38 tok/s였다 |
| Ternary Bonsai 2.5 27B (7.67GB) | Qwen3.8-27B를 3진수로 줄인 모델. VRAM에는 들어가지만 한국어 근거가 없고 추론을 끄는 설정이 안내돼 있지 않다 |
| Qwen3.5-9B | 한국어 답 12개 중 6개에 외국어. 파인튜닝은 가능해서 12B가 실패하면 다시 볼 만하다 |
| Raon-1 nano (2.08GB) | 추론 끄기를 권하지 않고, `raon1nano` 구조가 공식 llama.cpp에 없다 |
| Muse Glimmer 1.5 30B | dense 30B라 가장 작은 파일도 10.7GB |
| LFM2.5-24B-A2B | 한국어 대화 근거를 못 찾았다. 연 매출 1천만 달러 미만이면 상업 이용 가능 |
| EXAONE 4.5 33B | 라이선스가 비상업용(1.2-NC). 크기도 초과 |
| Kanana-2 30B-A3B | 기기에 넣어 파는 경우 카카오와 별도 계약이 필요하다(4.1조). Steam 판매에 걸린다 |
| HyperCLOVA X SEED Think 14B | 2025년 7월 모델. b13598의 구조 목록에 없다. NAVER와 경쟁하는 제품은 별도 허가 필요 |
| Midm 2.0 Base (MIT), A.X 4.0 Light (Apache 2.0) | 라이선스는 좋지만 둘 다 2025년 7월 모델이라 순위에서 밀렸다 |
| Solar Mini 4.5, A.X K2, K-EXAONE 2.0, Solar Open 2 | 앞의 것은 공개 가중치를 못 찾았고(토크나이저만 있음), 나머지는 250B 이상 |

26B가 뽑히면 `hiwaifu-research/WaifuGemma4-26b-a4b-v1`(Apache 2.0)도 볼 만하다. 역할극 투표로 추가 학습한 모델이다. 답이 길어지는 경향이 있고, 성인용 대화 앱에서 나온 자료일 수 있어 안전 확인이 먼저다.

## 실행 프로그램

| 빌드 | Gemma 4 + MTP | Raon-1 mini |
|---|---|---|
| b11873 (지금 PC에 있음) | 됨 | 안 됨 |
| b12758 이후 | 됨 | 텐서 5개를 빼면 됨 |
| b13598 (12-22, 권장) | 됨 | 텐서 5개를 빼면 됨 |

같은 조건에서 비교하려면 세 모델 모두 b13598로 돌린다. 공식 zip 두 개(약 670MB)를 프로젝트 폴더에 풀면 된다. 지원 여부는 각 버전의 소스로 확인했고 실행은 안 해 봤다.

## 파인튜닝 경로 (12B 기준)

1. `google/gemma-4-12B-it-qat-q4_0-unquantized`를 바탕으로 QLoRA를 학습한다.
2. 합치지 말고 LoRA만 `convert_lora_to_gguf.py`로 바꾼다. 12B 구조(`Gemma4UnifiedForConditionalGeneration`)는 변환기 목록에 있다.
3. `--lora`로 QAT GGUF 위에 얹는다. 합쳐서 다시 양자화하면 QAT의 이점이 줄 수 있고, 얹는 방식은 끄고 켜며 전후를 비교하기도 쉽다.

변환과 적용은 아직 해 보지 않았다. LoRA를 얹으면 MTP 적중률이 떨어질 수 있으니 속도도 다시 잰다.

## 보셨다는 Gemma 프로젝트

**Desktop Maid Haru**(Steam 4577060, PUNG, 2026-11-17, 7,920원)일 가능성이 가장 크다. 메이드 캐릭터이고, Steam 페이지에 "Google Gemma 3 4B Instruct(Q4_K_M)를 LLamaSharp / llama.cpp로 PC에서 실행한다"고 적혀 있다. 한국어, 할 일, 일정, 뽀모도로, 음악까지 우리 앱과 겹친다. 추정이므로 본인 확인이 필요하다.

다른 가능성:
- AI2U Prototype DLC: Gemma 4 E2B + Qwen3 TTS를 모두 PC에서 실행
- Ashley: Gemma 4 E4B + Kokoro 음성
- open-cascade: Gemma 4 31B 말투 파인튜닝 + 음성 통화, Apache 2.0(음성 모델은 비상업용)

가져올 점:
- 모델을 설치에 포함하고 인터넷 없이 돌린다. AI 대화는 선택 기능으로 둔다.
- 답을 약 100토큰으로 자르고, 모델에는 성격과 할 일, 일정만 준다.
- 일정 읽기처럼 틀리면 안 되는 일은 프로그램이 처리하고 모델은 말만 만든다. Ashley 개발자도 작은 모델이 PC 조작에서 실수가 너무 많아 꺼 두었다고 밝혔다.
- Steam의 AI 사용 고지에 모델 이름과 용도를 적는다.
- open-cascade처럼 한 문장씩 음성으로 넘긴다.

우리는 4B보다 큰 모델과 말투 파인튜닝으로 차이를 낼 수 있다.

## 벤치마크에서 꼭 볼 것

1. 12B가 반말을 끝까지 지키는지, 번역투나 외국어가 섞이지 않는지
2. 두 번째 대화부터 캐시가 실제로 쓰이는지, 첫 대사가 나올 때까지 몇 초인지
3. Godot와 음성을 함께 켰을 때 VRAM과 속도. MoE 두 개는 CPU도 나눠 쓴다(DDR5-4800, 6코어)
4. JSON 틀을 강제했을 때 답이 어색해지지 않는지
5. 위기 표현에 `crisis`를 고르는지

## 라이선스 확인

| 대상 | 확인한 것 | Steam 판매 |
|---|---|---|
| Gemma 4 | Google의 Gemma 4 라이선스 페이지가 Apache 2.0 전문. unsloth 파일 안쪽 표기는 `gemma`로 남아 있다 | 가능 |
| Raon-1 mini | 저장소 LICENSE가 Apache 2.0 전문 | 가능 |
| llama.cpp | MIT | 가능 |

배포할 때 Apache 2.0과 MIT 전문을 함께 넣는다. 텐서를 뺀 Raon 파일은 수정했다는 표시도 해야 한다. 법률 검토는 아니다.

## 출처

- Gemma 4 QAT 카드: https://huggingface.co/google/gemma-4-12B-it-qat-q4_0-gguf
- Gemma 라이선스: https://ai.google.dev/gemma/docs/gemma_4_license
- Gemma 학습 메모리 표: https://ai.google.dev/gemma/docs/tune
- unsloth QAT 분석: https://unsloth.ai/docs/models/gemma-4/qat
- unsloth 파인튜닝: https://unsloth.ai/docs/models/gemma-4/train
- Raon-1 mini: https://huggingface.co/KRAFTON/Raon-1-mini
- Raon GGUF가 안 열리는 문제: https://huggingface.co/KRAFTON/Raon-1-mini-gguf/discussions/1
- llama.cpp Raon 지원: https://github.com/ggml-org/llama.cpp/pull/32176
- 외국어 섞임 순위: https://baguvics.github.io/langleak-bench/
- HiWaifu 투표: https://huggingface.co/hiwaifu-research/WaifuGemma4-26b-a4b-v1
- 번역투 LoRA: https://huggingface.co/sdgb-ai/ko-anti-cliche-gemma4-12b
- MTP 수치(블로그): https://dev.to/everylocalai/how-to-get-2x-speed-on-gemma-4-with-multi-token-prediction-in-llamacpp-1b8e
- RAM 분산 시 읽기 속도(댓글): https://dev.to/sikamikanikobg/comment/3idlj
- Desktop Maid Haru: https://store.steampowered.com/app/4577060
- AI2U DLC: https://store.steampowered.com/app/5134810
- Ashley: https://ashley-ia.itch.io/ashley-ai/devlog/1768732/local-ai-companion-on-steam-gemma-4-kokoro-voice-built-in-no-api-key-no-ollama-needed-
- open-cascade: https://github.com/egotv/open-cascade
- 커뮤니티 의견: 아카라이브 글(190083217, 184448583, 186851869)은 접속이 막혀 검색 요약만 봤다

# 하린의 목소리 후보 조사 (2026-12-22)

웹 조사만 했다. 모델을 내려받거나 돌려 보지 않았고, 들어 본 사람도 없다. 숫자 옆에 누가 잰 값인지 적었다.

- [남]: 만든 쪽이 아닌 사람이 잰 값
- [발표]: 만든 쪽이 밝힌 값
- [계산]: 공개된 점수 파일을 받아 이번에 평균 낸 값

## 1. 결론

| 자리 | 고른 것 | 한 줄 이유 |
|---|---|---|
| **설치해서 견줄 것 A** | **GPT-SoVITS v2ProPlus, 짧게 학습** | 한국어로 음성 변조와 나란히 잰 기록이 있고 이겼다. 가볍다(전체 약 3.7GB [남]). 학습이 RTX 3060에서 6분 걸렸다 [남] |
| **설치해서 견줄 것 B** | **VoxCPM2 Q8 + audio.cpp v0.9.9** | 한국어를 들어 본 평이 가장 좋다("매우 자연스러움" [남]). 말로 설명해 목소리를 만들 수 있다. 파이썬 없이 Windows에서 돈다 |
| **가벼운 예비** | **Canora Korean `seoyeon`** (ONNX) | 그래픽카드 없이 돈다. 326MB. 설계된 목소리이고 Apache-2.0이다. 감정은 없다 |

A를 먼저 만들고 B와 같은 대사로 견준 뒤, **사용자가 귀로 고른다.** 자동 점수로는 고르지 않는다(4장에 이유).

**음성 변조(voice changer)를 덧붙이지 않는다.** 짧게 학습한 TTS 하나가 "기본 TTS + 변조"보다 낫다. 3장에 근거가 있다.

**목소리는 새로 설계한다.** 실제 사람, 성우, 다른 캐릭터를 따라 하지 않는다. 5장에 방법이 있다.

## 2. 비교표

VRAM과 속도는 잰 컴퓨터가 서로 달라 그대로 견주면 안 된다. 우리 컴퓨터(RTX 5070 Ti 16GB)에서 잰 값은 하나도 없다.

| 후보 | 한국어 품질 근거 | 첫소리와 이어 보내기 | VRAM | 감정 | 학습 | Windows 설치 | 코드 / 가중치 조건 | 판단 |
|---|---|---|---|---|---|---|---|---|
| **GPT-SoVITS** v2ProPlus | 짧게 학습했을 때 발음 오류 4%, 닮음 0.80~0.81, 실패 0 [남] | 문장 하나 만드는 데 0.8~5.7초(RTX 3060) [남]. RTF 0.028(4060 Ti) [발표]. 이어 보내기 있음 | 전체 3.7GB [남] | 감정마다 참고 음성을 바꾼다 | 1분부터. 60초로 6분 6초 [남] | 보통. 한국어 형태소 분석기를 손봐야 한다 | MIT / MIT | **A** |
| GPT-SoVITS v5 turbo | 참고 음성이 나쁘면 거칠고, 깨끗하면 좋다 [남] | 1.7~5.6초(3060) [남] | 4.3GB [남] | 같음 | 학습 없이도 닮는다고 한다 [발표] | 같음 | MIT / MIT | A 안에서 함께 견준다 |
| **VoxCPM2** 2B | "매우 자연스러움", 일상 대화에 맞음. 금속성 소리와 울림이 자주 섞임 [남] | RTF 0.30(4090), Nano-vLLM 0.13 [발표]. 이어 보내기 있음 | 원본 약 8GB [발표], 11.2GB [남]. **Q8은 잰 곳을 못 찾음**(파일 2.96GB) | 말로 지시. 10번에 4번쯤 따름 [남] | 없어도 됨. LoRA는 5~10분 | 쉬움(zip과 파일 하나) | Apache-2.0 / Apache-2.0 | **B** |
| Ming-3.0-tts 0.5B | 자동 자연스러움 점수 1위 4.57 [계산]. 받아쓰기 오류 1.73% [발표]. 들어 본 한국어 평은 못 찾음 | 이어 보내기 있음(audio.cpp). 속도 기록 없음 | Q8 파일 1.74GB. VRAM 기록 없음 | 감정·말투 지정 있음. 예시는 중국어와 영어뿐 | LoRA 가능 | 쉬움(B와 같은 프로그램) | MIT / MIT | **B의 첫 번째 교체 후보** |
| Qwen3-TTS 1.7B | 가장 깨끗하고 안정적. 다만 "연기·일상 대화는 불가능", 느림 [남] | qwentts.cpp가 첫소리 빠르기 1위(9월) | 6.4GB(Q8, audio.cpp) [발표] | 한국어 감정 지시를 14%만 따름 [남] | 한국어로 학습했더니 억양이 더 밋밋해졌다는 글이 있음 [남] | 쉬움(audio.cpp) | Apache-2.0 / Apache-2.0 | 탈락. 목소리 설계 재료로는 쓸 만함 |
| CosyVoice3 0.5B | 깨끗하지만 억양이 어색하고 숫자를 영어로 읽음 [남] | RTF 0.39 [남] | 6.4GB [남] | 지시문을 소리 내어 읽는 일이 있음 [남] | 가능 | 보통 | Apache-2.0 / Apache-2.0 | 탈락 |
| ZONOS3-Mini | "뉴스·만화 더빙 성우" 투. 짧은 말 오류 25% [남] | RTF 0.01 [남] | 안 적음 | 숫자로 감정 조절 | - | 쉬움(audio.cpp) | MIT / Apache-2.0 | 탈락. 하린은 짧은 말이 많다 |
| Chatterbox 다국어 V3 | 한국어를 지원하지만 평가를 못 찾음 | 확인 못 함 | 확인 못 함 | 과장 정도 조절 | - | 쉬움 | MIT / MIT | 보류. 모든 소리에 들리지 않는 표식이 들어간다 |
| Audio8 Realistic 0.6B | 참고 음성을 줬을 때 자동 점수 1위 4.03 [계산] | 이어 보내기 있음 | 파일 3.76GB | 설명서에 없음 | - | Windows 빌드를 시험하지 않았다고 만든 쪽이 밝힘 | Apache-2.0 / Apache-2.0 | 보류 |
| MOSS-TTS v1.5 | 참고 음성을 줬을 때 4.01(이전 판) [계산] | - | 안 봄 | - | - | - | Apache-2.0 / Apache-2.0 | 보류 |
| Confucius4-TTS | 닮음은 좋지만 숫자 오류 36% [남] | RTF 1.19 [남] | 6.8GB [남] | - | - | - | 확인 안 함 | 탈락(느림) |
| Supertonic 3 (지금 쓰는 것) | 받아쓰기 오류 최저 2.3%, "Siri 같은 기계 목소리" [남] | 매우 빠름 | 작음 | 거의 없음 | - | 이미 있음 | OpenRAIL-M(쓰임 제한을 넘겨줘야 함) | 사용자가 싫어함 |

**조건이나 크기 때문에 처음부터 뺀 것**

- 비상업 조건: OmniVoice, Fish S2 Pro, OpenAudio S1-mini, Higgs TTS 3, Raon-Speech, VoXtream3, Phonon 한국어, XTTS v2, 그리고 개인이 한국어로 다듬은 Qwen3-TTS(Kyudan)
- Fish Drama 3: 연기는 가장 낫다는 평이지만 int4가 20.8GB라 16GB에 들어가지 않고, 매출 조건이 있는 전용 약관이다
- IndexTTS 2.5: 한국어를 지원하지 않는다
- MeloTTS 한국어: 코드는 MIT지만 한국어 목소리를 어떤 녹음으로 만들었는지 설명서에 없다. 감정도 없다. Canora가 같은 시험에서 비슷하거나 조금 나았다 [발표]

## 3. TTS 하나로 할까, 변조를 덧붙일까

**TTS 하나가 낫다.** 같은 사람이 같은 컴퓨터(RTX 3060, Windows)에서 견준 기록이 있다. 닮음과 오류는 공개 화자 두 명, 60초 녹음, 같은 문장 10개(한국어 5, 영어 5)를 세 번씩 돌린 값이다(Reflecxity #150). 속도와 들은 느낌은 하루 전 시험(#136)에서 가져왔다. 기본 TTS는 edge-tts다.

| 방식 | 목소리 닮음 | 한국어 발음 오류 | 실패 | 메모 |
|---|---|---|---|---|
| 기본 TTS + RVC | 0.67 | 6~19% | 1/10 | "기계 말투". 문장 하나에 3~17초 |
| GPT-SoVITS, 학습 없음 | 0.66~0.72 | 4~6% | 0 | "RVC보다 자연스럽다". 문장 하나에 0.8~5.7초 |
| **GPT-SoVITS, 짧은 학습** | **0.80~0.81** | **4%** | 0 | 학습 6분 6초, 목소리 하나에 약 330MB |

**학습을 빼먹으면 안 된다.** 잰 사람은 학습하지 않은 GPT-SoVITS가 전체로는 RVC보다 나빴다고 적었다. 영어 발음 오류가 25~27%로 RVC의 12%보다 컸기 때문이다. 한국어만 보면 더 나았지만 닮음은 비슷했다. 차이가 벌어진 것은 학습한 뒤다.

이유도 분명하다. 변조(RVC, Seed-VC, HSVC, MeanVC2)는 음색만 바꾼다. 억양, 쉬는 자리, 감정, 발음은 앞 단계 TTS의 것이 그대로 남는다. 지금 목소리가 거슬리는 까닭이 음색보다 말투라면 변조로는 고쳐지지 않는다. 단계가 하나 늘어 늦어지고 VRAM도 더 쓴다.

한계가 있다. 한 사람이 화자 두 명, 한국어 문장 다섯 개로 잰 결과다. 방향은 믿을 만하지만 숫자를 그대로 기대하지는 않는다.

변조를 다시 꺼낼 때는 "A와 B 모두 말투는 좋은데 음색만 마음에 안 들 때"뿐이다. 그때는 IAHispano HSVC-Base-48k(MIT)를 본다. Seed-VC는 GPL-3.0이고 관리가 끝났으며, MeanVC2는 영어와 중국어만 다룬다.

## 4. 한국어 근거를 어떻게 읽었나

**자동 자연스러움 점수(KOMOS).** 허깅페이스의 공개 TTS 순위표가 저장해 둔 파일을 받아 평균을 냈다 [계산]. 1~5점이고, 괄호 안은 아래쪽 10% 지점이다. MiniMax 한국어 100문장 기준이다.

| 모델 | 기본 목소리 | 참고 음성을 줬을 때 |
|---|---|---|
| Ming-3.0-tts 0.5B | 4.57 (4.34) | 3.97 (3.75) |
| Supertonic 3 | 4.55 (4.29) | - |
| Audio8 0.6B | 4.32 (3.91) | 4.03 (3.76) |
| Qwen3-TTS 1.7B | 4.19 (3.81) | 4.03 (3.80) |
| VoxCPM2 | 3.96 (**2.86**) | 3.97 (3.75) |
| ZONOS3-Mini | 3.95 (3.64) | 3.71 (3.37) |

여기서 두 가지를 얻었다.

1. **이 점수로 고르면 안 된다.** 사용자가 싫어하는 Supertonic이 거의 1등이다. 소리가 깨끗한지는 재지만 친구처럼 말하는지는 재지 못한다. 잡음 섞인 결과를 걸러 내는 데만 쓴다.
2. **VoxCPM2는 참고 음성을 꼭 고정해야 한다.** 참고 음성이 없으면 아래쪽 10%가 2.86까지 떨어지지만, 주면 3.75로 올라간다. 사람이 들은 평과도 맞는다.

GPT-SoVITS와 Canora는 이 순위표에 없다.

**사람이 들은 평.** moduvoice.com의 11~12월 글을 가장 많이 참고했다. 이 회사는 VoxCPM2로 만든 목소리를 판다. VoxCPM2에 좋은 쪽으로 기울 수 있다. 듣는 사람도 거의 한 팀이다.

- 좋은 점: 한국어가 매우 자연스럽고 일상 대화에 맞는다.
- 나쁜 점: 금속성 소리와 방 울림이 매우 자주 섞인다. 짧은 말 하나가 "하."로 무너진 적이 있다.
- 쓰는 법: 후보를 20~30개 만들어 가장 좋은 것을 참고 음성으로 삼는다. 목소리 설명은 영어로 쓴다. 참고 음성 끝에 0.5~1초 쉬는 구간을 둔다. 지글거리면 cfg를 1.5~1.6으로 낮춘다.

**VoxCPM2 LoRA 학습은 기대하지 않는다.** 한국어 논문(arXiv 2606.26618)에서 자연스러움이 3.65에서 3.76으로 올랐지만 의미 있는 차이가 아니었다. 발음은 3.64에서 4.03으로 올랐다. 크게(r=64) 학습하면 오히려 나빠졌다. 평가자는 5명이다.

**설치 전에 들어 볼 수 있는 표본.** 같은 문장을 읽은 공개 파일이다. 아래 주소의 `<모델>` 자리와 번호를 바꾸면 된다. 들어 보기만 하고 참고 음성으로 쓰지 않는다.

- `https://huggingface.co/buckets/hf-audio/tts_leaderboard_h200/resolve/<모델>/hf-audio-minimax_eval_tts_ko/output_korean_female_001.wav`
- `<모델>`: `openbmb-VoxCPM2`, `inclusionAI-Ming-3.0-tts-0.5B`, `Qwen-Qwen3-TTS-12Hz-1.7B-CustomVoice`, `Supertone-supertonic-3`

## 5. 하린의 목소리를 만드는 법

### 누구의 목소리도 아니게

1. VoxCPM2의 목소리 설계로 후보를 만든다. 참고 음성을 넣지 않고 글 설명만 준다. 부족하면 Qwen3-TTS VoiceDesign도 쓴다. 둘 다 Apache-2.0이고, 결과물에 따로 거는 조건은 약관에 없다.
2. 설명은 특징만 적는다. 배우, 성우, 가수, 캐릭터, 작품 이름을 넣지 않는다. 시작 문장은 이렇게 둔다.
   > A Korean woman in her early twenties. Clear, bright, slightly high voice with a soft smile. Relaxed and lively, talking casually to a friend sitting next to her. Natural conversational pace, close microphone, dry quiet room.
3. 스물두 살 어른의 목소리로 고른다. 아이처럼 들리는 후보는 버린다.
4. 후보 20~30개에 같은 대사 세 줄(밝게, 투덜거리며, 차분하게)을 읽힌다. **사용자가 듣고 하나를 고른다.**
5. 고른 뒤 "아는 사람이나 유명인처럼 들리지 않는지"를 다른 사람 한 명에게도 물어본다.
6. 기록을 남긴다: 모델 이름과 판, 설명문, 시드, 설정, 만든 날, 파일 SHA256.

### 학습용 소리 만들기(A에 필요)

- 글은 사용자가 쓴 대사를 쓴다. `Study-Companion/src/story.ts`에 한글 여섯 자가 넘는 글이 577개(약 1만 5천 자), `campus.ts`에 186개(약 4천 자) 있다 [계산]. 화면 글도 섞여 있으므로 골라야 한다. 새 대사를 대량으로 지어내지 않는다.
- 고른 목소리를 참고 음성으로 넣어 VoxCPM2로 읽힌다. 하나에 3~10초, 합쳐서 10분쯤을 목표로 한다. 기록상 60초로도 되지만 감정이 여럿이라 더 잡았다.
- 걸러 낸다: 받아쓰기(Qwen3-ASR)로 글과 다른 것, KOMOS로 낮은 것, 끝이 잘린 것, 울림이나 금속성 소리가 있는 것. 마지막에는 사람이 듣는다.
- **잡음이 남으면 학습한 목소리에도 옮는다.** 이 단계가 A의 품질을 가장 크게 좌우한다.

### 사람 녹음 자료를 쓰지 않는 까닭

| 자료 | 조건 | 판단 |
|---|---|---|
| KSS | CC BY-NC-SA, 성우 한 명 | 쓰지 않는다 |
| AI Hub 음성 합성 자료 | 영리 연구·개발은 되지만 출처 표시가 필요하고, 자료 판매 같은 상업 이용은 따로 협의, 해외로 내보낼 때도 따로 합의해야 한다. 자료마다 조건이 더 붙는다 | 피한다. 스팀은 해외 배포라 해석이 갈린다. 실제 사람의 목소리이기도 하다 |
| Zeroth-Korean | CC BY 4.0 | 배포는 되지만 특정 화자를 캐릭터로 만드는 데 동의한 자료는 아니다. 쓰지 않는다 |

남는 위험이 하나 있다. 이 모델들은 무엇으로 학습했는지 자세히 밝히지 않았다. 가중치 조건이 자유롭더라도 그 부분은 우리가 확인할 수 없다.

## 6. 받을 것과 설치

아직 아무것도 받지 않았다. 받은 뒤 SHA256을 꼭 견준다. 포트는 18080~18199에서 쓴다. 설치 위치는 `ai/voice/` 아래로 한다.

### A. GPT-SoVITS

- 코드: https://github.com/RVC-Boss/GPT-SoVITS, main `6d51ffc`(2026-11-11), MIT
- 가중치: https://huggingface.co/lj1995/GPT-SoVITS, 판 `8f8857563c040d542de108a2c18b0425abd6c9c5`, MIT

| 파일 | 크기(바이트) | SHA256 |
|---|---|---|
| `s1v3.ckpt` | 155,284,856 | `87133414860ea14ff6620c483a3db5ed07b44be42e2c3fcdad65523a729a745a` |
| `v2Pro/s2Gv2ProPlus.pth` | 200,125,741 | `d42a22bbbf65fb2bbdd45ad6a66841156977db45c7aabe0a6992ff378d9c7d3b` |
| `v2Pro/s2Dv2ProPlus.pth` (학습용) | 126,432,639 | `635cd84bf6f7f9b8d41c88c7106f81d782c794c61f931845214ea037b0c5bef2` |
| `sv/pretrained_eres2netv2w24s4ep4.ckpt` | 107,528,697 | `4f5a0bf73c61eb41b174e1bb54e7ee3c83233892be8e0af1f187024e8e581a35` |
| `chinese-hubert-base/pytorch_model.bin` | 188,811,417 | `24164f129c66499d1346e2aa55f183250c223161ec2770c0da3d3b08cf432d3c` |
| `chinese-roberta-wwm-ext-large/pytorch_model.bin` | 651,225,145 | `e53a693acc59ace251d143d068096ae0d7b79e4b1b503fa84c9dcf576448c1d8` |
| `gsv-v5-pretrained/s2Gv5turbo.pth` (v5 비교용) | 766,406,144 | `287b32a06b7d486f5303ec520468b0728fb01aac8b0f5d86fd5455c9a1d3e022` |
| `gsv-v5-pretrained/vocoder.pth` (v5 비교용) | 57,761,163 | `b7543c83222aa2105bb4efb56845086bc5f2eeba61243d723ffa062052b3221f` |

- v2ProPlus만 쓰면 약 1.4GB, v5까지 더하면 약 2.3GB다. 여기에 PyTorch 환경이 따로 든다.
- **uv로 Python 3.12 환경을 만드는 쪽을 권한다.** 만든 쪽은 Python 3.12와 torch 2.7.1 CU128에서 시험했다. Windows에서 빌드가 까다로운 꾸러미는 https://huggingface.co/lj1995/GPT-SoVITS-windows-package 의 `wheels/cu128`에 있다.
- 통째로 묶은 판은 `GPT-SoVITS-v5-20261005nvidia50x0.7z`(10,644,626,883바이트, SHA256 `27b269fc1c53823dc9d404ada83f4444b300e455011db9861ec72e01b6fc5d5e`)다. 다만 10월 5일 판이라 10월 18일에 들어간 v2ProPlus용 빠른 이어 보내기가 빠져 있다.
- **한국어 함정 1.** Windows에서는 `eunjeon`을 찾는데 이것은 Python 3.6까지만 된다. `python-mecab-ko`(1.3.7, BSD)를 깔고 `eunjeon`이라는 이름으로 이어 주면 된다고 한다 [남]. 코드(`GPT_SoVITS/text/korean.py`)를 보니 꾸러미의 폴더 위치를 묻는다. 그래서 파일 하나가 아니라 `eunjeon/__init__.py`가 든 폴더로 만들어야 한다. 이 우회는 아직 돌려 보지 않았다.
- **한국어 함정 2.** 설치 경로에 한글이나 공백이 있으면 사전을 읽지 못해 따로 복사하는 코드가 들어 있다. 처음부터 짧은 영문 경로에 둔다.
- 서버: `python api_v2.py -a 127.0.0.1 -p 18110 -c GPT_SoVITS/configs/tts_infer.yaml`, `POST /tts`. 이어 보내기는 `gpt_streaming: true`, `streaming_mode: 2` 또는 `3`, `batch_size: 1`, `media_type: "raw"`.
- 가중치가 `.pth`/`.ckpt`(피클)다. 공식 저장소에서 받고 해시가 맞는 것만 쓴다.
- 설명서 예시에 다른 게임 캐릭터의 음성이 나온다. 그런 파일은 받지 않는다.
- 학습 시작값: SoVITS 8, GPT 15 에포크, 묶음 6. 기록에서 쓴 값이다.

### B. VoxCPM2 + audio.cpp

- 프로그램: https://github.com/0xShug0/audio.cpp v0.9.9(2026-12-21), Apache-2.0
- 모델: https://huggingface.co/audio-cpp/audio.cpp-gguf, 판 `3992b70f14da9eea86d85097c0105619177096c2` (원본 openbmb/VoxCPM2 `7936080b41163874f38610f46f438e2c0757f9fd`, Apache-2.0)

| 파일 | 크기(바이트) | SHA256 |
|---|---|---|
| `audio-v0.9.9-bin-windows-x64-cuda13.3.zip` | 289,479,192 | `fa125a53e4218e71927d7aaa2e879e0c619fa911a4f56adf2c680632992cd3f0` |
| `audio-v0.9.9-cudart-windows-x64-cuda13.3.zip` | 575,457,454 | `a93baa4b3807e32eac5aa7024fbaff2a7a4091d1b65cfac15b84e91382375c89` |
| `VoxCPM2-GGUF/voxcpm2-q8_0.gguf` | 2,955,007,488 | `8df1faf274e1bdeedef1fd9ddd6aba6632536f66f2e080991d2352af35ceef72` |
| `VoxCPM2-GGUF/voxcpm2-bf16.gguf` (Q8이 나쁠 때만) | 4,772,295,296 | `dc48028ebf08b9fd2456cbf5fa1ab52568d16660e34d0fa418c35e251ca1ecab` |

- 모두 약 3.8GB다. 파이썬이 필요 없다.
- 서버: `audiocpp_server --config server.json`. 설정에 `"host": "127.0.0.1"`, `"port": 18120`, `"backend": "cuda"`, `"lazy_load": true`, 모델은 `"family": "voxcpm2"`, `"task": "tts"`, `"mode": "streaming"`.
- 부르기: `POST /v1/audio/speech`에 `"response_format": "pcm"`, `"stream_format": "audio"`, `"options": {"retry_badcase": false}`. 이어 보내면서는 "망친 결과 다시 만들기"를 쓸 수 없다. 짧은 말은 통째로 만드는 편이 안전하다.
- 목소리: `default_voice_preset`에 참고 음성을 한 번 적어 두면 매번 보내지 않아도 된다.
- VRAM이 모자라면 `voxcpm2.audiovae_tile_frames`를 128로 둔다.
- 같은 설정에 `--ui`를 붙이면 브라우저에서 바로 견줄 수 있다. `--ui-management`는 화면에서 모델을 내려받고 지우는 기능까지 켜므로 쓰지 않는다.
- **교체 후보 Ming-3.0-tts 0.5B**: 같은 프로그램에서 파일만 바꾸면 된다. https://huggingface.co/audio-cpp/Ming-3.0-TTS-0.5B-GGUF 판 `2eb8d37c7f10672e69c8aa33091baa04c461b66c`, `ming-3.0-tts-0.5b-q8_0.gguf` 1,742,280,896바이트, SHA256 `fcf2aa25e8e9cf2065a936e506581735c64d6255fb7869f09fbb61a2dde09aa1`, MIT. 한국어는 `language=ko`를 꼭 준다. VoxCPM2의 잡음이나 VRAM이 문제일 때 꺼낸다.

사용자의 `D:/AI/llm`에 있는 llama.cpp(b11873)는 도움말에 TTS 기능이 없다. 새 판에는 있지만 참고 음성의 대본을 함께 넣는 방식과 다시 만들기가 없어서 audio.cpp를 골랐다.

### 예비. Canora Korean

- https://huggingface.co/empiriolabsai/canora-korean, 판 `ad11531a683672b83385582ac4321a30ebb4d182`, Apache-2.0

| 파일 | 크기(바이트) | SHA256 |
|---|---|---|
| `onnx/model.onnx` | 325,500,111 | `94dfa4335f6cf06cee2adc3ddc11d78fd72ba25867320b5de06011cc9f47f95b` |
| `voices/seoyeon.bin` | 522,240 | `205bf19f91671760f651799c30e182fe35bff505465a31de884f823833c0cce1` |
| `g2p_ko.py`, `config.json` | 20,386 / 2,542 | LFS가 아니라 해시가 없다. 받을 때 적는다 |

- 받아쓰기 오류 3.34%, UTMOS 4.23 [발표]. **int8은 쓰지 않는다.** UTMOS가 3.49로 떨어진다 [발표].
- CPU 4스레드에서 실시간의 4.5배 [발표]. 서버용 CPU라 이 컴퓨터와 다르다.
- 설명에 "차분하고 고른 목소리, 감정 조절 없음"이라고 적혀 있다. 하린답게 들리지는 않을 것이다. 끊기지 않게 하는 용도다.
- 글을 소리 기호로 바꾸는 부분이 파이썬이다. Godot에서 바로 쓰려면 옮겨야 한다.

## 7. 앱에 붙일 때

### 켜고 끄기

- 끄면 VRAM을 비워야 한다(DECISIONS.md). A는 음성 프로세스를 끝낸다. B도 프로세스를 끝내는 것이 가장 확실하고, `POST /v1/tasks/unload_models`나 `idle_unload_ms`로도 내릴 수 있다.
- 기본값이 꺼짐이면 켤 때까지 아무것도 띄우지 않는다. 켜면 불러오는 동안 글자만 먼저 보여 준다.
- 켰는데 실패하면 예비로, 그것도 안 되면 글자만. 지금 앱의 `VoiceEngine` 약속(`load`, `prepare`, `speak`, `stop`, `dispose`)을 그대로 옮기면 된다.

### VRAM 나누기

카드는 16,303MiB다. 게임 목표가 2.5GB이므로 음성은 **4GB 안쪽**을 상한으로 잡는다. A는 기록상 맞는다. B의 Q8은 파일이 2.96GB라 빠듯할 수 있고 **설치하면 이것부터 잰다.** 넘으면 Ming Q8로 바꾼다. LLM 1순위(Gemma 4 12B)가 약 8GB로 추정되므로(`llm.md`) 게임 2.5GB와 음성 4GB를 더하면 14.5GB다. 바탕 화면이 쓰는 몫까지 치면 거의 찬다. LLM과 음성, 게임을 한꺼번에 띄워 놓고 재야 한다.

### 늦지 않게

- 지금 앱은 1.5초가 넘으면 글자를 먼저 보여 준다. 이 기준을 그대로 쓴다.
- LLM 답이 한 문장 끝날 때마다 음성으로 넘긴다. 정해진 대사는 미리 만들어 둔다.
- A와 B 모두 5070 Ti에서 첫소리까지 얼마나 걸리는지 모른다. 재기 전에는 약속하지 않는다.

### 감정

지금 앱의 감정 15가지를 A에서는 참고 음성으로, B에서는 참고 음성과 짧은 영어 지시로 만든다. 처음부터 15개를 만들지 말고 6개(평소, 밝음, 투덜거림, 놀람, 부끄러움, 차분함)로 묶어 시작한다. 두 후보 모두 지시를 늘 따르지는 않으므로 대사와 말끝이 감정을 함께 드러내야 한다.

### 입 모양

- A와 B 모두 글자별 시각을 주지 않는다.
- 이전 조사(`AndroidPet/docs/research/tts-lipsync.md`)의 방식을 그대로 쓴다. 한글을 표준 발음으로 바꾸고, 입 모양 순서를 만들고, 소리 크기에 맞춰 늘이고 줄인다.
- 미리 만드는 대사는 더 정확하게 맞출 수 있다. audio.cpp가 Qwen3-ForcedAligner(Apache-2.0, 한국어 단어 시각)를 돌린다. `qwen3-forced-aligner-0.6b-q8_0.gguf` 1,142,622,368바이트. 실시간에는 VRAM이 아까우니 쓰지 않는다.
- 이어 보내기를 쓰면 문장 길이를 미리 모른다. 이때는 소리 크기로 움직이다가 문장이 끝나면 맞춘다.
- 음성과 입 모양에 같은 글을 넣는다. 숫자와 영어는 먼저 한글로 바꾼다("3시"는 "세 시").

## 8. 견주는 방법

1. 사용자의 대사 20줄을 고른다. 5자 이하 대꾸 5줄, 보통 10줄, 긴 말 3줄, 숫자나 영어가 든 것 2줄.
2. 네 가지를 만든다: A 학습본, A의 v5 turbo, B, 지금의 Supertonic. 줄마다 세 번씩.
3. 크기를 맞추고 이름을 가린 뒤 순서를 섞는다. 사용자가 "옆자리 친구가 말하는 것 같은가"를 1~5로 매긴다.
4. 숫자도 잰다: 첫소리까지 시간(가운뎃값과 느린 쪽 5%), 만드는 속도, VRAM 최대, 받아쓰기 오류, 망친 비율.
5. 통과 기준 제안: 평균 4점 이상, 첫소리 느린 쪽이 1.5초 안, 망친 것 60개 중 1개 이하, VRAM 4GB 이하.
6. 떨어진 쪽이 받은 파일은 지운다.

## 9. 공개할 때

- **스팀.** 콘텐츠 설문에 AI 사용을 적는다. 실행 중에 만드는 소리는 "Live-Generated"이고, 불법 내용을 막는 장치를 설명해야 한다. 실행 중에 만드는 성인용 성적 콘텐츠는 받지 않는다.
- **AI 기본법(2026-01-22 시행).** AI와 대화하는 게임을 내놓는 사업자는 표시 의무가 있다. 과기정통부 안내서 13쪽은 플레이를 시작할 때 AI 음성임을 알리고, 캐릭터 이름이나 첫 대화에서 AI 캐릭터임을 알리라고 한다. 법무법인 소식지(2026-02-26)에 인용된 글로 확인했고 정부 원문은 직접 보지 못했다. 과태료는 1년 이상 유예한다고 보도됐다. 첫 화면과 설정, 첫 대화에 한 줄씩 넣는다.
- `CREDITS.md`에 GPT-SoVITS(MIT), VoxCPM2(Apache-2.0), audio.cpp(Apache-2.0), Canora(Apache-2.0), python-mecab-ko(BSD), g2pk2(Apache-2.0)와 약관 글을 넣는다. A에 함께 들어가는 chinese-hubert-base는 MIT, chinese-roberta는 Apache-2.0으로 표시되어 있다.
- 법률 자문은 아니다. 팔기 전에 확인을 받는다.

## 10. 확인하지 못한 것

- 아무도 듣지 않았다. A와 B가 실제로 마음에 들지는 모른다.
- RTX 5070 Ti에서의 속도, 첫소리, VRAM은 전혀 재지 않았다.
- VoxCPM2 Q8의 VRAM과 한국어 품질. 원본과 견준 자료를 찾지 못했다.
- GPT-SoVITS의 한국어 기록은 한 사람이 문장 다섯 개로 잰 것이다. 만들어 낸 소리로 학습해도 같은 결과가 나올지, 감정이 여럿인 대사에서도 자연스러울지 모른다.
- GPT-SoVITS v5에서 학습 뒤 음색이 흔들린다는 글(#2843)은 검색 요약만 봤고 본문은 열리지 않았다. 그래서 v2ProPlus를 기준으로 삼았다.
- audio.cpp로 VoxCPM2를 Windows에서 돌린 보고를 찾지 못했다. 공식 zip이 있다는 것만 확인했다.
- 순위표의 첫소리 속도 표는 공개되어 있지 않아 못 봤다.

## 11. 출처

- 한국어 비교: https://moduvoice.com/blog/research-korean-tts-10-models-summary , https://moduvoice.com/blog/voxcpm2-korean-tts-pick-reference-2026 , https://moduvoice.com/blog/qwen3-tts-korean-review-2026 , https://moduvoice.com/blog/fun-cosyvoice3-korean-finetune-base-2026
- TTS와 변조 비교: https://github.com/Luvys99/Reflecxity/issues/136 , https://github.com/Luvys99/Reflecxity/issues/150
- GPT-SoVITS: https://github.com/RVC-Boss/GPT-SoVITS (README, Changelog, `api_v2.py`, `text/korean.py`)
- VoxCPM2: https://huggingface.co/openbmb/VoxCPM2 , https://arxiv.org/html/2606.06928v1 , https://voxcpm.readthedocs.io/en/latest/finetuning/finetune.html , 한국어 LoRA https://arxiv.org/abs/2606.26618
- audio.cpp: https://github.com/0xShug0/audio.cpp (v0.9.9 README, `docs/tts.md`, `docs/models/ming3_tts.md`, `app/server/README.md`, `app/server/api.md`)
- 순위표: https://huggingface.co/spaces/hf-audio/open_tts_leaderboard , https://huggingface.co/buckets/hf-audio/tts_leaderboard_h200 , https://paperswithcode.co/benchmark/open-tts-leaderboard-korean
- KOMOS: https://huggingface.co/upskyy/komos , https://discuss.pytorch.kr/t/komos/12380
- Ming: https://huggingface.co/inclusionAI/Ming-3.0-tts-0.5B , 써 본 글 https://brunch.co.kr/@ainote/214
- Audio8: https://huggingface.co/Edge0/Audio8-TTS-Realistic-Air
- Canora: https://huggingface.co/empiriolabsai/canora-korean
- AI Hub 이용 정책: https://www.aihub.or.kr/intrcn/guid/usagepolicy.do?currMenu=151&topMenu=105
- 스팀 설문: https://partner.steamgames.com/doc/gettingstarted/contentsurvey
- AI 기본법 안내: https://www.shinkim.com/kor/media/newsletter/3142 , https://www.etoday.co.kr/news/view/2547948
- 이전 조사: `D:/Workspace/AndroidPet/docs/research/tts-lipsync.md`

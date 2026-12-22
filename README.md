# SeatMate AI: 3D Study Companion

A playful 3D seatmate who keeps you company while you focus.

장난기 많은 옆자리 짝 서하린과 함께하는 3D 뽀모도로. 할 일, 집중, 플레이리스트를 함께 관리한다. AI 연결은 선택이고, 연결하지 않아도 준비된 대사로 모두 동작한다.

![창가 세미나실에서 옆자리에 앉은 하린. 왼쪽에는 오늘 할 일, 아래에는 집중 타이머와 음악이 있다](docs/images/seminar-room.jpg)

| 쉬는 시간의 대화 | 내 태블릿의 대시보드 |
|---|---|
| ![하린이 말을 걸고 대답을 고르는 화면](docs/images/talk.jpg) | ![할 일, 캘린더, 집중 시간, 배경을 한눈에 보는 화면](docs/images/tablet.jpg) |

- [기획서](docs/plan.md): 방향, 토론과 결정, 확장 계획, 에셋 목록
- [코드 구조](docs/architecture.md): 상태 머신, 모듈, 몸짓과 모션 추가하기
- [화면 설계](docs/ui-design.md): 할 일, 캘린더, 일지, 음악, 알림, 업적의 자리
- [이야기 설정](docs/story-bible.md), [연출 지침](docs/direction-guide.md), [장면 만드는 법](docs/interaction-design.md)

## 실행

Node 22.18 이상이 필요하다. 처음 한 번 `npm install`을 실행한다.

| 명령 | 하는 일 |
|---|---|
| `npm run dev` | 개발용 실행 |
| `npm run build && npm start` | 빌드해서 실행 (http://localhost:4173, 내 컴퓨터에서만 접속) |
| `npm test` | 테스트 (무료) |
| `npm run eval` | 하린의 대사 품질 평가 (**API 비용 발생**) |
| `npm run metrics` | 응답 시간, 실패, 추정 비용 요약 |

주소에 `?fast`를 붙이면 1분이 1초로 흐르고, 기록은 따로 저장된다. `?fast&hour=18.3`처럼 시각을 정해 빛을 볼 수도 있다. `?debug`를 붙이면 모든 표정, 몸짓, 구도, 상태를 골라 보는 패널이 열린다.

화면 오른쪽 끝의 화살표(또는 `→`, `M`)를 누르면 내 모니터로, 왼쪽 화살표(또는 `←`)를 누르면 하린 쪽으로 돌아온다.

## 장소와 옷차림

설정의 '하린'에서 고른다.

- **장소:** 회사(옆자리 동료)와 대학교(같은 세미나의 만 22살 4학년). 방, 대본, AI 설정이 함께 바뀐다. 호감도와 대화, 하린이 기억하는 것은 장소마다 따로 저장되고 할 일, 일지, 집중 기록은 함께 쓴다.
- **옷차림:** 카디건, 오피스룩, 대학생룩. 장소를 옮기면 그곳에 맞는 옷으로 바뀌고, 그 뒤에 따로 고를 수 있다.

## AI 연결 (선택)

연결하지 않아도 준비된 대사로 모두 동작한다. "내일 3시에 회의 추가해 줘", "보고서 금요일로 미뤄 줘", "오늘 뭐 남았어?", "보고서 끝냈어", "음악 틀어 줘", "25분 시작" 같은 부탁도 알아듣는다.

1. `ant auth login`으로 로그인하거나
2. `.env`에 `ANTHROPIC_API_KEY`를 적는다

`.env`에는 `COMPANION_MODEL`(기본 `claude-opus-5-5`)과 `COMPANION_DAILY_LIMIT`(하루 호출 한도, 기본 300)도 적을 수 있다. 안전 문제로 거절된 답은 다른 Claude 모델이 이어받도록 설정되어 있다.

연결하면 대화, 할 일 이름과 날짜, 기억이 Anthropic API로 전송된다. 일지는 전송되지 않는다.

## 기록과 음악

- 기록은 `data/companion.json`에 저장된다. 직전 저장본은 `.bak`이다. 이 폴더를 복사하면 백업이 된다.
- 음악은 `data/music`에 파일을 넣고 새로고침하면 나온다(mp3, m4a, ogg, wav, flac). 이름은 `가수 - 제목.mp3`가 좋다.

## 하린 목소리

설정의 '하린 목소리'에서 방식, 목소리, 빠르기, 크기를 고른다.

| 방식 | 특징 |
|---|---|
| 하린 목소리 (기본) | Supertonic 3가 브라우저 안에서 목소리를 만든다. 여성 목소리 5종. WebGPU가 되는 브라우저가 필요하고, 켤 때 준비에 10초 넘게 걸린다 |
| 컴퓨터 목소리 | 컴퓨터에 설치된 한국어 음성을 쓴다. 준비가 필요 없다 |

하린 목소리를 쓸 수 없으면 컴퓨터 목소리로, 그것도 없으면 글자로만 이야기한다.

### 모델 받기

모델(약 400MB)은 GitHub 파일 크기 제한에 걸려 저장소에 넣지 않았다. [Hugging Face의 Supertone/supertonic-3](https://huggingface.co/Supertone/supertonic-3/tree/3cadd1ee6394adea1bd021217a0e650ede09a323)에서 받아 `models/supertonic-3/`에 넣는다. 프로젝트 폴더에서 아래를 실행하면 된다.

```bash
BASE=https://huggingface.co/Supertone/supertonic-3/resolve/3cadd1ee6394adea1bd021217a0e650ede09a323
for f in LICENSE \
  onnx/{duration_predictor,text_encoder,vector_estimator,vocoder}.onnx onnx/{tts,unicode_indexer}.json \
  voice_styles/{F1,F2,F3,F4,F5,M1,M2,M3,M4,M5}.json; do
  curl -fL --create-dirs -o "models/supertonic-3/$f" "$BASE/$f"
done
```

라이선스는 OpenRAIL-M이다. 쓰기 전에 [LICENSE](https://huggingface.co/Supertone/supertonic-3/blob/3cadd1ee6394adea1bd021217a0e650ede09a323/LICENSE)를 읽는다.

## 에셋 조건

캐릭터 `public/character.vrm`은 pixiv의 VRoid 샘플 모델 AvatarSample_A다. CC0가 아니며, 파일을 유료로 재배포하거나 CC0로 표시해 배포하면 안 된다. 쓰기 전에 [공식 이용 조건](https://vroid.pixiv.help/hc/en-us/articles/4402394424089)을 읽는다. 나머지 에셋의 출처와 조건은 [기획서](docs/plan.md#에셋)에 있다.

## 구조

자세한 설명은 [코드 구조](docs/architecture.md)에 있다.

| 위치 | 내용 |
|---|---|
| `shared/` | 화면과 서버가 함께 쓰는 규칙, 저장 형식, 통계, 명령 |
| `server/` | 저장, 음악 목록, AI 호출과 출력 검증 |
| `src/core/` | 상태 머신, 관리자, 소식 통로, 스프링 |
| `src/config/` | 자세, 손 모양, 속도, 구도 같은 숫자 |
| `src/app/` | 집중, 대화, 이야기, 화면, 설정 |
| `src/voice/` | 목소리 방식과 음성 인식 |
| `src/character/`, `stage/` | 하린의 몸과 카메라 |
| `src/story.ts`, `campus.ts`, `director.ts` | 회사 대본, 대학교 대본, 장면 고르기 |
| `src/wardrobe/` | 옷차림 |
| `src/room.ts`, `props.ts`, `light.ts` | 방, 소품, 시각별 빛 |
| `public/furniture.glb` | 가구. SereinArt의 CC0 에셋을 골라 묶었다 |
| `public/character.vrm`, `motions.json` | 캐릭터와 사람 모션. 예전 캐릭터는 `assets-src/`에 있다 |

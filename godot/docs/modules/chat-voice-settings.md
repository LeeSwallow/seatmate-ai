# 대화, 목소리, 설정

사용자가 정한 것(2026-12-23): 로컬 AI는 골라 쓰는 것이고 API도 된다. **대화는 소리 내지 않고 글로만** 나온다. 정해진 문구만 미리 만든 소리가 난다. 모두 켜고 끌 수 있다.

```mermaid
flowchart LR
  person[사용자] -->|chat.ask| chat
  app[본 앱] -->|voice.cue| voice
  settings -->|settings.changed| chat
  settings -->|settings.changed| voice
  chat -->|"dialogue.say (clip 없음)"| speech[말풍선과 입]
  voice -->|"dialogue.say (clip 있음)"| speech
```

소리가 나는지는 `dialogue.say`에 `clip`이 있는지로만 정해진다. `chat`은 이 칸을 넣지 않는다.

## 대화 (`modules/chat`)

| 설정 | 누가 대답하는지 | 밖으로 나가는 것 |
| --- | --- | --- |
| AI 끄기(처음 값) | 미리 적어 둔 말 | 없음 |
| 내 컴퓨터 AI | OpenAI 방식의 주소를 여는 서버. llama.cpp, Ollama, LM Studio | 적은 주소로만 |
| Claude API | Anthropic. 기본 모델은 Opus 5.6 | 대화와 끝내지 않은 할 일의 이름 |

- 위기를 말하는 글은 어느 설정이든 AI에 보내지 않고, 자살예방상담전화 109를 바로 알려 준다.
- AI가 답하지 못하면 까닭을 위쪽에 잠깐 알리고 미리 적어 둔 말로 대답한다.
- API 키는 `Platform.Secrets`가 이 기기에서만 풀리게 잠가 `user://secrets.cfg`에 둔다. 설정 파일, 소식, 기록에는 남지 않는다. 파일을 다른 기기로 옮겨도 읽히지 않게 막는 정도이고, 같은 계정에서 도는 나쁜 프로그램까지 막지는 못한다.
- 거절된 답은 다른 Claude 모델이 이어받는다(`fallbacks: "default"`). Haiku 5.5에는 이 기능이 없다.
- 대사와 지시문은 웹의 `src/story.ts`에서 옮긴다: `node scripts/chat-data.ts`.

## 목소리 (`modules/voice`)

`voice.cue { when }`을 받으면 때, 시간대, 사이에 맞는 문구 하나를 골라 말한다. 문구와 소리는 `data/phrases.json`과 `clips/`에 있다. 앱은 소리를 만들지 않으므로 음성 모델도 VRAM도 필요 없다.

- 지금 이어진 때: 켰을 때(`arrive`), 집중 시작(`start`), 집중 멈춤(`quit`). 쓰다듬기, 쉬는 시간, 완료의 소리도 만들어 두었고 그 기능이 본 앱에 붙을 때 `cue()`만 부르면 된다.
- 다시 만들기: `node scripts/voice-clips.ts --force`(모델 `models/supertonic-3`과 ffmpeg가 있어야 한다). 문구를 고쳤으면 꼭 다시 만든다.
- 목소리의 출처와 조건은 [CREDITS](../../modules/voice/CREDITS.md)에 있다. **아직 사람이 듣고 고른 목소리가 아니다.**

## 설정 (`modules/settings`)

`settings.set`에 바꿀 칸만 담아 보내면 저장하고 `settings.changed`로 모두 알린다. 처음 값과 고를 수 있는 값은 `settings_module.gd`의 `DEFAULTS`와 `CHOICES`에 있다. 새 설정은 여기에 칸을 더하고 `ui/settings_view.gd`에 줄을 더한다.

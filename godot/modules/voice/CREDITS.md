# 목소리의 출처

`clips/`의 소리는 사람이 녹음한 것이 아니라 **AI가 만든 목소리**다. 앱의 설정 화면에도 그렇게 적는다.

| 무엇 | 값 |
| --- | --- |
| 만든 모델 | [Supertonic 3](https://huggingface.co/Supertone/supertonic-3) (Supertone Inc.) |
| 조건 | BigScience Open RAIL-M. 만든 소리를 상업적으로 쓰고 나눌 수 있다. 속이거나 사칭하는 것처럼 조건의 부록 A가 금지하는 쓰임에는 쓰지 못한다 |
| 목소리 | `data/phrases.json`의 `voice` 칸. 모델에 든 목소리를 섞은 것이고 실제 사람을 흉내 내지 않았다 |
| 다시 만들기 | `node scripts/voice-clips.ts --force`. 목소리를 바꾸려면 `--voice <이름>` |
| 문구 | `app/data/story_campus.json`의 한마디(`ambient`) |

모델은 저장소에도 앱에도 들어 있지 않다.

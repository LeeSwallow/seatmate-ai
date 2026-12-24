# 인수인계서

2026-12-23 새벽에 작업을 멈추며 적었다. 다음에 이 저장소를 맡는 에이전트나 사람은 이 문서부터 읽는다. 규칙은 [AGENTS.md](../AGENTS.md), 요청과 상태는 [requirements.md](requirements.md), 심사 기준은 [SHIP-GATE](../godot/docs/SHIP-GATE.md)에 있다. 여기에는 그 문서들에 없는 것만 적는다.

## 지금 켤 수 있는 것

```sh
node scripts/godot.ts run              # Godot 본 앱(macOS, Linux, Windows)
node scripts/godot.ts export           # 설치 파일(Mac, Windows, Android). godot/README.md의 '설치 파일'
pwsh godot/run.ps1 -Screen 0           # Godot 본 앱(Windows)
pwsh godot/run.ps1 market -Screen 0    # 모듈 시연: market, wardrobe, notes, tasks, minigames, theme
pwsh godot/run.ps1 -Check -Screen 0    # 켜서 몇 초 뒤 스스로 끄고 스크립트 오류를 센다
npm run dev                            # 웹 버전
```

처음 켤 때는 에셋을 가져오느라 4분쯤 걸린다. Godot 4.8은 `GODOT` 환경 변수, PATH, `C:\Applications` 순서로 찾는다. `-Screen`을 빼면 주 모니터에 뜬다. 만든 PC에서는 0이 둘째 모니터, 1이 주 모니터다. 사용자가 주 모니터를 쓰고 있으니 시험은 0번에서 한다.

깨끗한 폴더에 `27146fa`를 새로 받아 확인한 결과다.

| 무엇 | 결과 |
| --- | --- |
| 가져오기 | 249초, 종료 코드 0. 글꼴 `ERROR` 네 줄은 처음 한 번 나오는 알려진 것 |
| 본 앱과 시연 여섯 개 켜기 | 모두 종료 코드 0, 스크립트 오류 0 |
| 모듈 시험 10개와 이름 시험 | 9개 통과. 아래 둘은 실패 |
| `character` | 1,939개 가운데 11개 틀림. 동작 몇 개의 튐과 접힌 팔꿈치, 꼬리표. 맡은 일 `r4-fix-failing-tests`, `r8-fix-clips` |
| `diagnostics` | 365개 가운데 2개 틀림. 인물 모듈의 `module.json`이 가리키는 `cast_module.gd`가 아직 없어서 스스로 살피기가 1로 끝난다. 맡은 일 `r15-cast-entry` |
| 웹 | `tsc` 통과, 시험 120개 통과 |

## 꼭 알아야 할 것

- **본 앱에는 모듈이 넷만 붙어 있다.** `theme`, `settings`, `voice`, `chat`이고, 붙이는 곳은 `godot/app/scripts/main.gd`의 `MODULES`와 `core/ctx.gd`다. `ctx.gd`는 `feat/maid-cafe`에도 같은 이름으로 있으니 합칠 때 하나로 맞춘다. 마켓, 노트, 할 일, 미니게임, 옷장, 달력, 기억은 시연 화면에서만 열린다. 붙이는 일은 `r4-host-wiring`이고, 이것이 끝나야 다른 많은 일이 풀린다. **가장 먼저 할 일이다.**
- **아직 팔 수 있는 수준이 아니다.** 요청 54줄 가운데 완료는 6줄이다. 상태는 `requirements.md`를 따른다.
- 로컬 `main`은 `origin/main`보다 앞서 있고 올리지 않았다. 올리기 전에 사용자에게 묻는다. `gh`는 다시 로그인해야 하므로, 그때까지는 이슈와 PR 대신 [CONTRIBUTING의 'GitHub에 올리기 전'](../CONTRIBUTING.md#github에-올리기-전)을 따른다.

## 만들던 것

모두 브랜치에 커밋되어 있다. 브랜치는 대부분 `../seatmate-wt/` 아래에 이미 꺼내져 있어서 이 폴더에서는 바꿔 꺼낼 수 없다. `git worktree list`로 찾아 그 폴더에서 잇는다. `wip`로 시작하는 커밋은 만들다 멈춘 것이고 심사를 받지 않았다. **아래 어느 것도 심사를 통과하지 않았으므로 그대로 합치지 않는다.**

방 꾸미기 설계(`deco-design`)만 이날 심사를 통과해 `main`에 합쳤다. 문서뿐이고 놓는 기능과 물건은 아직 없다. 다음은 `deco-module`이다.

같은 날 뒤이어 캐릭터 명암(`look-core`, 82e6fb7)이 세 번째 심사에서 통과해 `main`에 들어갔다. 셰이더 값, 노출, 무대 빛은 이제 `godot/modules/look` 하나에 있고, 쓰는 법은 [look.md](../godot/docs/modules/look.md)에 있다. 새 화면에 캐릭터를 세울 때 빛을 따로 만들지 말고 이것을 쓴다. 명암을 건드렸으면 `modules/look/tests/run.gd`를 돌린다(5초). 이벤트, 동작 시험, 계절, 방 미리보기는 아직 제 빛을 쓰며 `look-stages`가 맡는다.

| 브랜치 | 무엇 | 상태와 다음에 할 것 |
| --- | --- | --- |
| `feat/r4-host-wiring` (6d3daf7) | 모듈을 본 앱에 붙이기 | 시작만 함. 내용 없음 |
| `feat/window-view` (3df89a8) | 창밖을 실제 거리가 있는 캠퍼스로 | 한 번 떨어짐. 지적 셋(그림 크기를 2048 안으로 나누기, 상점의 조건 글에서 개발용 말 빼기, 꽂는 법 문서의 흐림 값)을 고치기 시작만 했다. 본 앱에 꽂는 일은 `r1-window-sky` |
| `exp/look-a` (61cba79) | 캐릭터 명암 시안 A: 웹처럼 또렷하게 | 고르지 않은 시안. 합치지 않는다 |
| `exp/look-b` (886501c) | 시안 B: 만화 그림처럼 뚜렷한 그늘 | 고르지 않은 시안. 합치지 않는다 |
| `exp/look-c` (da4321f) | 시안 C: 영화처럼 부드럽게 | 사용자가 고른 명암. **본 앱에는 `look-core`로 이미 들어갔다.** 이 브랜치는 더 쓰지 않는다 |
| `fix/crisis` (392ddc2) | 위기 표현을 놓치지 않기 | 두 번 떨어짐. 공부 낱말이 있으면 위기 감지가 꺼지는 것, 애매한 말이 "괜찮음"으로 빠지는 것, 손으로 쓴 규칙이 처음 보는 말의 16~22%를 놓치는 것을 고친다. 웹에도 같은 구멍이 있다 |
| `feat/life-events` (d2a6630) | 졸기, 깨기 같은 생활 동작 | 세 번 떨어짐. 시선이 처음부터 1.0에서 시작하는 것, 시선이 한 프레임에 바뀌는 것, 깰 때 머리카락이 소매에 파묻히는 것이 지적됐다. 고치던 것과 시험은 브랜치에 있지만 심사받지 않았다. 다음 심사가 마지막(네 번째)이다 |
| `feat/voice-samples` (84e7244) | 목소리 후보 열 개와 듣기 화면 | 만들기는 끝. 사용자가 듣고 고른 다음 심사한다 |
| `feat/maid-cafe` (40cee07) | 메이드 카페 장소 | 장소, 모델, 손님 맞기와 주문이 한 브랜치에 있다. 앱에 붙이고 빛을 맞추다 멈춤. 모듈 시험은 통과. 심사 전. 새 명암과 `app/scripts/character/wardrobe.gd`에서 부딪히니 `modules/look` 쪽을 살리고 빛을 다시 맞춘다 |
| `feat/music` (38532f7) | 배경 음악 12곡, 짧은 소리 3개, 재생 모듈 | 한 브랜치에 있다. 모듈 시험 630개 통과. 섞인 소리를 재다 멈춤. 심사 전이고 아직 아무도 듣지 않았다 |
| `feat/shop-photo` (74919aa) | 상점 사진을 다시 찍기 | 한 번 떨어짐. 책을 뚫는 팔, 허공에 뜬 손, 갈라지는 치마, 작게 찍힌 양말, 서기와 같은 '돌아보기'를 고치다 멈춤. 새 명암과 `modules/market/preview`의 세 파일에서 부딪힌다. 합친 뒤 명암 시험의 흰 옷과 얼굴 검사가 통과해야 한다 |
| `feat/outfit-accessories` (c6a672a) | 안경, 비니, 베레모, 버킷햇, 머리띠 | 만들다 멈춤. 심사 전 |
| `feat/outfit-dresses` (c10096c) | 정통 메이드복, 카페 유니폼, 앞치마 | 만들다 멈춤. 심사 전. 사용자는 정통 메이드복이 카페답지 않다고 했다. 새 옷 `maid_cafe`의 기준은 requirements.md 55번 |
| `feat/outfit-home` (0d11d75) | 잠옷 두 벌, 체육복, 운동복, 실내화 | 만들다 멈춤. 심사 전 |
| `feat/outfit-outers` (6e36f92) | 후드 집업, 우비, 트렌치코트 | 만들다 멈춤. 심사 전 |
| `feat/outfit-robes` (0b73ad3) | 졸업 가운, 생활한복, 유카타 | 만들다 멈춤. 심사 전 |
| `feat/santa-christmas` (997da25) | 산타 옷과 크리스마스 창밖 | 만들다 멈춤. 심사 전. 디자인은 사용자가 본다 |
| `feat/pass-guide` (b1da481) | 심사 통과 안내서와 내기 전 검사기 | 두 번 떨어짐. `scripts/preflight.ts`가 주소와 "Godot/Blender" 같은 글을 잘못 막고, 실제 파일 이름은 놓친다. `main`과 requirements.md가 부딪힌다. 급하지 않다 |

`feat/maid-cafe-assets`, `feat/maid-cafe-place`, `docs/maid-cafe-spec`는 `feat/maid-cafe`에, `feat/music-player`, `feat/music-tracks`, `docs/music-plan`은 `feat/music`에 이미 들어 있다. 이름이 `docs/shared-`로 시작하는 브랜치는 공개하면 안 되는 글이라 합치지도 올리지도 않는다.

## 이어서 하는 법

1. `r4-host-wiring`부터 한다. 브랜치는 만들어 두었고 내용은 비어 있다. `feat/maid-cafe`가 카페를 붙이느라 `app/scripts/main.gd`와 `tablet_screen.gd`를 이미 고쳤으니 먼저 읽고 맞춘다. 거기에는 모듈이 쓸 통로, 저장, 시각, 설정을 묶은 `app/scripts/core/ctx.gd`와 장소 바꾸기도 있다. 새로 만들지 말고 가져온다.
2. 창밖(`feat/window-view`)을 끝낸다. 사용자가 여러 번 말한 것이다. 캐릭터 명암은 본 앱에 들어갔고, 나머지 화면에 입히는 `look-stages`가 남았다.
3. 생활 이벤트, 위기 표현, 목소리, 옷 순서로 심사를 마저 받는다.
4. 나머지는 작업 폴더의 `plan/TASKS.md`를 위에서부터 한다. 지금 바로 할 수 있는 일이 표시되어 있다. 순서가 이 문서와 다르면 이 문서를 따른다.

작업 폴더는 이 저장소 옆의 `../SeatMate-Godot/handover/2026-12-23/`이고 `README.md`부터 읽는다. 일마다의 자세한 지시, 심사 결과, 여럿을 함께 돌리는 스크립트가 있다. 큰 실행 파일과 모델도 `../SeatMate-Godot`에 있다. 이 저장소만 받았다면 [맡은 일 목록](../godot/docs/port-map.md#맡은-일-목록)과 [backlog.md](backlog.md)를 따른다.

이 문서에 나오는 일의 아이디(`r4-fix-failing-tests`, `lic-harin-terms` 같은 것)는 `TASKS.md`에 있다.

## 심사에서 배운 것

밤사이 심사 41번 가운데 22번 떨어졌다. 자주 떨어진 까닭은 넷이다.

- 문서의 숫자나 이름이 실제 저장소와 달랐다. 적기 전에 재고 찾아본다.
- 쉬운 상태만 시험했다. 굴린 뒤, 도중에 끊었을 때, 창 크기를 바꿨을 때를 시험한다.
- 자기가 찍은 화면을 크게 보지 않았다. 모든 색과 자세를 100%로 본다.
- 알려 준 보기만 고쳤다. 같은 까닭의 다른 자리를 모두 찾는다.

알고도 고치지 않고 보고만 한 결함도 떨어졌다. 자세한 안내서와 내기 전 검사기는 `feat/pass-guide`에 있다. 안내서는 쓸 만하고, 검사기는 잘못 막는 경우가 남아 두 번째 심사에서 떨어졌다.

## 사용자가 정할 것

- 하린의 목소리. `feat/voice-samples`를 꺼내 `godot/ai/voice/samples/index.html`을 연다
- 메이드카페 옷의 방향과 기본 색
- 말투 교정 초안 56줄과 서로 다른 3줄
- 음악을 듣고 고르기. `feat/music`의 `godot/assets/music/index.html`
- 산타 옷, 새 캐릭터와 머리 모양의 겉모습
- **하린 모델을 유료로 팔아도 되는지(`lic-harin-terms`).** 풀리지 않으면 팔 수 없다
- 올리기 전에 기록을 정리할지, GitHub에 다시 로그인하기
- 실제 펜과 한글 입력기로 써 보기

## 되풀이하지 않을 실수

- `../seatmate-wt/`의 폴더를 통째로 지우지 않는다. 몇 개에는 이 저장소의 `node_modules`로 이어지는 연결이 있어 원본까지 지워질 수 있다. 연결을 먼저 끊고 `git worktree remove`를 쓴다.
- 여러 작업이 같은 `main` 폴더에 합치면 서로 막는다. 합치기는 한 번에 하나씩 하고, 따로 합칠 때는 `git merge --ff-only`만 쓴다.
- Godot 시험을 함께 돌릴 때는 저마다 `APPDATA`를 다른 빈 폴더로 준다. 그러지 않으면 저장 파일이 섞인다.
- 전에는 하린의 머리 그림자가 얼굴을 다 덮어 명암이 죽었다. 그래서 `modules/look`은 캐릭터에게만 닿는 부드러운 빛을 따로 둔다. 밝기만 바꿔서는 명암이 돌아오지 않는다. 까닭과 잰 값은 작업 폴더의 `look/diagnosis.md`에 있다.
- 화면을 찍을 때는 자리(`seat`), 정면, 전체 구도에서 배경 흐림을 확인한다. 흐림이 1이면 창밖이 뭉개진다.

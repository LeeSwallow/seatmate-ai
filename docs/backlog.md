# 할 일 목록

GitHub에 이슈를 열기 전까지 일은 여기 적는다. 줄 하나가 나중에 이슈 하나가 된다.
브랜치는 `종류/아이디-이름`(예: `feat/r5-local-llm`)이고, 끝나면 `main`에 squash로 합친다.
심사 기준은 [godot/docs/SHIP-GATE.md](../godot/docs/SHIP-GATE.md)다.

상태: `대기` → `진행` → `심사` → `합침`. 사람이 골라야 하면 `사용자`. 사용자의 요청 하나하나가 어디까지 됐는지는 [requirements.md](requirements.md)에서 본다.

## 흐름과 가져오기

| 아이디 | 제목 | 종류 | 상태 |
| --- | --- | --- | --- |
| flow | chore: stickypane식 PR 흐름 | chore | 합침 |
| web-room | feat(web): 세미나실 가구, 불러오기 화면, 화면 속도 조절, 옷장, 쓰다듬기 | feature | 합침 |
| godot-import | feat(godot): Godot 재작성을 godot/에 들인다 | feature | 합침 |
| crisis | fix: 돌려 말한 위기 표현에도 도움받을 곳을 보여 준다 | bug | 대기 |

## 판매 수준(SHIP-GATE)

| 아이디 | 제목 | 상태 |
| --- | --- | --- |
| r1 | 대학 세미나실로 보이는 방 | 대기 |
| r2 | 책상 위에 놓인 진짜 같은 태블릿 | 대기 |
| r3 | Blender 에셋의 폴리곤, 노말맵, LOD 예산 | 진행 |
| r3-commit-models | fix(godot): Blender로 만든 모델 101개와 그림의 가져오기 설정(`.import`)을 맞춰 저장소에 넣기 | 합침 |
| r3-budget | build(godot): 세모 수와 그림 용량의 예산을 정하고 `kit/check_budget.py`와 커밋 훅으로 확인하기. 숫자는 `kit/budget.json`, 뜻은 [MODULE-CONTRACT의 '예산'](../godot/docs/MODULE-CONTRACT.md#예산). 메이드 카페처럼 새 장소를 합칠 때는 `places`에 더해야 합계도 센다 | 합침 |
| r3-budget-rest | fix(godot): 예산 검사의 남은 것: 장소에 든 묶음이라도 `models` 폴더 밖의 GLB는 이름만 알리고 넘어가는 것(`desk/deco/`에 세모 1만 개를 두어도 0으로 끝난다), 배치표에 없는 모델(강의실의 시침, 분침, 스크린 봉, 합쳐서 340개)을 합계에서 빼면서 알리지 않는 것, `budget.json`이 깨지면 파이썬 오류와 함께 예산을 넘었다고 잘못 말하는 것 | 대기 |
| r3-lod-debts | fix(godot): 예산에 빚으로 적어 둔 모델 17개의 LOD 줄이기(크리스마스 11, 강의실 5, 책상 1). `window_frame`과 `snow_globe`는 LOD1이 없다. 목표 숫자는 `kit/budget.json`의 `fix`에 있고, 끝나면 `check_budget.py --strict`가 0으로 끝난다 | 대기 |
| r3-cast-budget | feat(godot): 인물과 옷의 예산 정하기. 지금은 세지 않고 이름만 알린다. 압축하지 않고 들어가는 그림도 함께 본다: 하린의 임시 옷과 머리색 18장 96.0MB, 차도연 11장 30.2MB, 본 앱의 `assets/props` 5장 26.7MB와 `assets/stage` 4장 16.0MB | 대기 |
| r3-import-check | build(godot): `kit/import_rules.py --check`를 커밋 훅이나 CI에 붙이기. 지금은 사람이 돌려야 해서, 옛 캐시 위에서 다시 가져오다 기본값으로 돌아간 `.import`를 그대로 커밋할 수 있다. `r3-budget`의 pre-commit은 `.import`가 빠졌는지만 보고 설정은 보지 않는다. `kit/README.md`에는 이미 저장소에 든 `.import`가 되돌아갔으면 먼저 `git checkout`으로 되돌리고 다시 가져오라고 적는다(`import_rules.py`로만 고치면 uid가 새것으로 남는다) | 대기 |
| r3-ignore-weights | build(godot): `godot/.gitignore`가 `*.gguf`와 `ai/llm`만 막아 `godot/ai/voice`와 `godot/ai/music`의 `.safetensors`, `.onnx`, `.pt`는 그대로 커밋될 수 있는 것. 목소리와 음악 브랜치를 합치기 전에 막는다 | 대기 |
| r3-desk-catalog | fix(godot): 책상 모델과 `catalog.json`이 어긋난 것 맞추기. 책상 미리보기 시험 1400개 중 4개가 실패한다: earphone_case 세모 636(목록 316), tablet 1960(목록 1864), harin_notebook과 harin_candy_b의 겹침 | 대기 |
| r4 | 웹 기능을 빠짐없이 옮긴다 | 진행 |
| r4-seasons-window | fix(seasons): 계절 모듈이 혼자서도 읽히지 않는 문제 고치기 | 합침 |
| r4-class-name-clash | fix(godot): 본 앱과 모듈의 이름 겹침 없애기 | 합침 |
| r4-parity-doc | docs(godot): 웹 기능 대조표를 고치고 뺀 기능을 사용자에게 알리기 ([port-map](../godot/docs/port-map.md#웹-기능-대조표)). 뺄 다섯 가지의 답은 아직 받지 못했다 | 합침 |
| r4-single-project | refactor(godot): 본 앱, 모듈, 에셋을 `godot/project.godot` 하나로 합치기 | 합침 |
| r4-remove-dev-copies | refactor(godot): 남은 `project.godot` 8개 없애기: `modules/{cast,character,diagnostics,market,memory,seasons,wardrobe}/dev`와 `tools/blender/desk/preview`. 옷장의 탈의실(`wardrobe/dev/fitting.ps1`)과 책상 미리보기의 시험은 하나로 합친 프로젝트에서 돌게 옮긴 뒤에 지운다. 끝나면 `find godot -name project.godot`(애드온 빼고)이 `godot/project.godot` 하나만 찍는다 | 대기 |
| r4-test-all | test(godot): 모든 시험을 명령 하나로 돌리기. 이제 모든 작업 폴더가 사용자 폴더 `app_userdata/SeatMate`를 함께 쓰므로 시험마다 `APPDATA`를 따로 준다. 심사 때 미니게임 시험 6개를 함께 돌리니 2개가 서로의 파일을 덮어써 실패했다. 에셋 예산 검사 두 줄(`python3 -I godot/tools/blender/kit/check_budget.py --self-test`와 `--self-test`를 뺀 것)도 여기와 `ci.yml`에 넣는다. 지금은 커밋 훅을 켠 사람의 컴퓨터에서만 돈다 | 대기 |
| r4-ime-out | fix(godot): `tools/godot/ime-check.cmd`가 `tools/godot/out` 폴더가 없으면 '경로를 찾을 수 없다'며 켜지지 않는 것. 기록을 쓰기 전에 폴더를 만든다. 사용자에게 켜 달라고 한 도구라 먼저 한다 | 대기 |
| r5 | 로컬 LLM: 16GB 안에서 돌고, 꺼도 쓸 수 있다 | 대기 |
| r6 | 한국어 말투 교정과 파인튜닝 | 사용자 |
| r7 | 켜고 끌 수 있는 더 나은 목소리 | 사용자 |
| r8 | 동작과 표정을 모듈로 불러오고 놓는다 | 대기 |
| r9 | 졸기, 엎드려 자기, 깨기, 쉬기 | 대기 |
| r10 | 이벤트, 달력, 미니게임 | 진행 |
| r10-minigame-polish | fix(minigames): 미니게임 화면 자잘한 것 다듬기 | 합침 |
| r10-doodle-crash | fix(minigames): 창 없이 시험하다가 낙서의 글자 그리기(`doodle/game.gd:313`)에서 한 번 튕긴 것(signal 11). 그 뒤 만든 쪽 24번, 심사 7번, 합친 뒤 1번에서는 다시 나오지 않았고 까닭을 모른다 | 대기 |
| r11 | 할 일과 방법론 | 진행 |
| r11-detail-save | fix(tasks): 할 일 상세에서 고친 글이 닫아도 남게 하기 | 합침 |
| r11-detail-rest | fix(tasks): 상세에서 아직 잃는 글: '단계 추가'와 '날짜'에 적고 Enter 없이 떠나거나 닫으면 버려지는 것, 밖에서 다시 그릴 때 끝의 빈칸과 쉼표가 빠지는 것. 화면을 떼어 냈다가 지울 때 나는 `grab_focus` 오류와 `detail.gd` `_place()`의 누수도 고친다 | 대기 |
| r11-keyboard-polish | fix(tasks): 빠른 추가의 Esc로 카드에 나오기, 알림을 제목 줄 빈자리에 하나만 띄우기, 시간표가 새 칸을 따라가기, 처음 화면의 안내 하나 | 합침 |
| r11-keyboard-rest | fix(tasks): 심사와 만들기에서 나온 남은 것: 오늘 화면을 떠났다 오면 시간표가 지금 시각으로 돌아가 방금 늦은 시각에 넣은 칸이 다시 화면 밖에 있는 것, 이미 시간표에 있는 카드에서 B를 또 누르면 칸이 하나 더 생기는 것(있는 칸을 옮기거나 고르게 한다), 시각만 정해진 약속(예: 오후 6시 운동)을 B가 빈 시간으로 보아 그 위에 칸을 놓고 약속 글을 가리는 것, 켜 놓은 채 글자 크기를 바꾸면 시간표에 보이는 시각이 조금 밀리는 것 | 대기 |
| r12 | 태블릿과 작은 글씨에서 또렷한 폰트 | 대기 |
| r13 | 노트와 펜글씨 | 진행 |
| r13-quit-crash | fix(notes): 노트를 띄운 채로 앱을 꺼도 튕기지 않게 하기 | 합침 |
| r13-editor-null | fix(notes): 글상자에 치자마자 끝내면 나던 오류와 잃던 글자 고치기 | 합침 |
| r13-ui-test | test(notes): 노트 화면 시험 `ui.gd`가 창 없이도 끝나고 84개 모두 통과하게 하기. 실패하던 5개는 제품이 아니라 시험의 잘못이었다 | 합침 |
| r13-ui-test-rest | test(notes): `ui.gd`가 아직 잡지 못하는 것: 누르고 있는 동안의 올가미 선과 지우개 동그라미를 그리다 난 오류(`held_frame()`에 `view._draw_overlay()`를 더하면 올가미 선의 것은 잡힌다. 심사자가 확인했다), 창이 포커스를 잃으면 획을 끝내는 것, `HOLD` 값이 바뀐 것, 점마다 적는 시간이 0이 된 것 | 대기 |
| r13-editor-rest | fix(notes): 글상자의 남은 것: 글을 끝낼 때 글이 세로로 약 4픽셀 움직이는 것(155%), 끝낸 글이 최대 0.8초 뒤에야 디스크에 남는 것, 한 프레임 안에 Esc, 같은 글 누르기, 새 글자가 모두 오면 새 글자를 잃는 것 | 대기 |
| r14 | 옷: 메이드복 두 벌과 여러 옷 | 진행 |
| outfit-pipeline | feat(outfits): 옷을 짓고 입히고 시험하는 길과 일상 옷 다섯 벌(줄무늬 티셔츠, 일자 청바지, 야구 점퍼, 가죽 운동화, 골지 양말) | 합침 |
| r14-socks-loafers | fix(outfits): 골지 양말을 하린의 기본 갈색 구두와 신기면 뒤꿈치에서 양말이 구두를 뚫는 것. 지금은 마켓이 늘 운동화를 함께 신겨 나오지 않는다. 옷을 마음대로 섞어 입는 화면을 내기 전에 `crew_socks/wear.json`의 `cover`나 `modules/wardrobe/core/dresser.gd`에서 막는다 | 대기 |
| r14-seat-feet | fix(godot): 앉은 자세에서 발이 바닥에서 약 4cm 뜨고(발목 뼈 높이 앉아서 0.132, 서서 0.092) 엉덩이와 의자 사이에 틈이 있는 것. 탈의실에서 쟀고, 탈의실은 본 앱의 `SEAT_HEIGHT`와 의자를 따르므로 본 앱의 옆 구도에서도 확인한다 | 대기 |
| r15 | 하린과 같은 그림체의 여러 캐릭터 | 대기 |
| r16 | 전부 무료인 마켓과 진짜 미리보기 | 진행 |
| r16-esc-close | fix(market): 찾기 칸에 초점이 있어도 Esc로 마켓 닫기 | 합침 |
| r16-150-thumbs | fix(market): 150%로 처음 열 때 카드 그림이 안 뜨는 것 고치기. 내린 채 창을 키우거나 키보드로 건너뛸 때도 | 합침 |
| r16-broken-page | fix(market): 기본 미니게임 네 개의 없는 그림 이름을 고치고, '문제 있는 항목'은 사용자가 직접 넣은 폴더의 것만 쉬운 말로 보이기(조사의 M9, M15) | 합침 |
| r16-broken-rest | fix(market): '문제 있는 항목'의 남은 것: 문제 폴더를 고치지 않고 지워도 '모두 읽었습니다. 이제 마켓에 나옵니다'라고 하는 것(`_look_again()`, '고칠 항목이 없습니다'처럼 둘 다 맞는 말로), `payload.game`이나 `payload.template`이 없을 때 '잘못 적힌 곳이 있습니다'로만 말하는 것, UTF-16으로 저장한 파일을 쉼표와 따옴표 탓으로 돌리는 것(`TROUBLE`에 UTF-8로 저장하라는 말), 빈 갈래의 글에 `item.json`이 그대로 나오는 것(조사의 M3) | 대기 |
| r16-layout-loop | fix(market): **급함, 튕김.** 1280x720에 글자 125%로 '옷'이나 '캐릭터'를 누르거나 창 높이를 줄이면 막대가 생겼다 없어졌다 하며 배치가 끝없이 되풀이되어 앱이 죽는다(signal 11). 카드 높이가 너비를 따라가서다. `market_view.gd`의 `_scroll.vertical_scroll_mode`를 `SCROLL_MODE_RESERVE`로 두면 멈춘다(심사자가 해 봄). 갈래마다 100, 110, 125, 150%로 열고 창 높이를 800에서 560까지 1픽셀씩 줄이는 시험을 더하고, `UI.scroll`을 쓰는 다른 화면도 본다 | 대기 |
| market-research | docs(market): 비슷한 상점과 장터 조사, 권고 M1~M16, 심사표 C1~C20 ([godot/docs/research/market.md](../godot/docs/research/market.md)) | 합침 |
| r16-swatch-dots | fix(market): 자세히 보기의 색 점이 모두 검게 나와 흰색도 검은 점으로 보이는 것. 테마의 아이콘 색이 점을 물들인다. `ui/detail.gd`에서 `b.icon = _dot(...)`을 둔 뒤 색 단추의 아이콘 색(보통, 올림, 누름, 초점)을 흰색으로 덮는다. 새 옷 다섯 벌과 함께 바로 눈에 띄므로 먼저 한다 | 대기 |
| r16-urgency-words | test(market): 급하게 만드는 낱말 목록 다듬기: 놓치는 말('마지막 기회', '선착순', '남은 수량')을 더하고, 잘못 잡는 말('선물 상자', '세일러', '슬퍼하는')을 뺀다. 조사 문서의 동물의 숲 문장과 7장 `run_ui.gd` 결과도 고친다 | 대기 |
| r17 | 우리만의 산타 옷과 크리스마스 | 진행 |
| r17-models-in-repo | fix(godot): 크리스마스, 강의실, 책상 모델이 저장소에 들어가게 `.gitignore`의 `models`를 `/models`로 좁히기. 고친 것은 `r4-gitignore-data-models`(`0bd56e5`)와 `r3-commit-models`(`9dddb74`)에서 이미 들어갔고, 여기서는 새로 복제한 곳에서 다 읽히는지 확인했다 | 합침 |
| r17-tree-clip | fix(godot): 트리가 옆 책상의 가방을 뚫는 것. `season.json`의 트리나 `campus/layout.json`의 가방을 옮긴다. 리스도 걸이 없이 창 앞에 떠 있어 고리나 끈을 단다 | 대기 |
| r17-seasons-module | feat(seasons): 계절 모듈을 규약대로 갖추기: `module.json`, `tests/run.gd`, 없는데 `dev/project.godot`이 가리키는 `demo.tscn`. 시험 방(`seasons/dev`의 `harin.gd`, `room.gd`)의 하린이 팔을 옆으로 벌리고 있고 낮 2시에 옷이 하얗게 날아가는 것도 함께 고친다. 그래야 R17 화면을 하린까지 넣고 심사할 수 있다 | 대기 |
| r17-toggle | feat(godot): 크리스마스 방을 사용자가 켜고 끄기. 지금은 날짜(12월 1일~30일)와 시험용 명령줄로만 켜진다. 마켓 항목과 설정 스위치를 본 앱의 방에 잇는다 | 대기 |
| r18 | 장기 기억: 저장, 정리, 꺼내기 | 대기 |
| r19 | 오류와 문제 관리 | 대기 |
| r20 | 화면과 그래픽 설정 | 대기 |
| r23 | 방 꾸미기(deco-*) | 진행 |
| r24 | 캐릭터, 옷, 머리핀 늘리기(char-*, hair-*, wear-*) | 진행 |
| r25 | 화보 같은 상점 사진(shop-photo) | 진행 |
| r26 | 창밖 풍경(window-view) | 진행 |
| r27 | 캐릭터 명암과 셰이더(look-*) | 진행 |
| look-core | feat(look): 공용 명암 모듈. 셰이더 값, 노출, 무대 빛을 `modules/look` 하나로 모으고 본 앱, 다른 인물, 옷장과 옷 맞춤이 쓴다. 쓰는 법은 [look.md](../godot/docs/modules/look.md) | 합침 |
| look-stages | feat(look): 나머지 미리보기와 시험 무대(이벤트, 동작 시험 창 `character/demo_stage.gd`, `cast/dev`, 계절 시험 방, 마켓의 방 미리보기)도 `Look.Stage`를 쓰기. 지금은 제 빛 그대로라 본 앱보다 얼굴이 어둡다 | 대기 |
| look-stages-shop | feat(market): 상점의 돌려 보는 무대를 `Look.Stage`로 바꾸기. 지금은 제 빛 그대로 `turntable.gd`의 값과 `doll.gd`의 `SKIN`(살의 밝기)만 새 명암에 맞췄다. 옮기면 `SKIN`은 지운다. 밤에도 본 앱의 밤과 같은 사람으로 보이는지 본다. 낮에 발판 앞 테두리(#fbf0e8)가 흰 운동화의 밝은 쪽(#f4ede8)보다 밝아 눈을 끄는 것도 `_make_floor`에서 함께 낮춘다. `feat/shop-photo`가 같은 파일(`turntable.gd`, `doll.gd`, `doll_preview.gd`)을 바꾸므로, 그것을 합친 뒤 `modules/look/tests/run.gd`의 흰 티셔츠, 흰 운동화, 얼굴 검사를 다시 통과시킨다 | 대기 |
| look-stages-hands | fix(look): 책상에 얹은 손과 팔 아래의 닿는 그늘을 더 짙게 하기. 햇볕이 든 낮의 책상에서 아직 옅다 | 대기 |
| look-stages-sleeves | fix(look): 빛을 받은 흰 소매에 주름이 거의 보이지 않는 것. 상점의 민무늬 흰 티셔츠는 거꾸로 가슴 위의 짧고 짙은 주름 하나가 얼룩처럼 보일 수 있어 함께 본다(티셔츠의 노멀 맵이나 `cloth.gdshader`의 `WRINKLE`) | 대기 |
| look-stages-grain | fix(look): 목, 옷깃, 셔츠의 부드러운 그림자 가장자리에 2~3배로 키우면 보이는 고운 점무늬를 없애기. 고개를 돌리는 동안 목에서 튀는 화소가 0.29~0.37%(전에는 0.17~0.20%)다. 일하는 자세의 옆모습에서 먼 쪽 머리칼 속이 까만 조각으로 보이는 것도 함께 본다 | 대기 |
| look-stages-thumbs | feat(market): 상점의 대표 그림을 새 명암으로 다시 찍기. 지금은 예전 명암이라 돌려 보는 무대와 살빛이 다르다. 화보 사진(`shop-photo`)이 들어온 뒤에 한다 | 대기 |
| look-stages-textures | fix(assets): 그림에 그려진 것: 머리칼의 딱딱한 흰 하이라이트와 들쭉날쭉한 목둘레선. 셰이더가 아니라 그림을 고쳐야 한다 | 대기 |
| look-stages-sheets | test(look): 나머지 시각, 날씨, 표정, 인물의 견줌 그림을 더 찍어 보기 | 대기 |
| look-stages-api | feat(look): `Look.Stage`의 편의 기능은 새 무대가 필요로 할 때만 더하기(바닥, 발 밑 그늘, 화질 단계). 지금은 본 앱과 옷장이 쓰는 것만 있다 | 대기 |
| look-shop-worn | fix(market): 본 앱을 켠 채 상점을 열면 기본 옷차림과, 기본 옷 위에 보여 주는 것이 앱에서 지금 입은 옷으로 나오는 것(전부터 있던 것). 카디건 미리보기에 대학생룩 점퍼가 보이고 운동화 미리보기에 청치마가 보인다. 앱이 가져온 재질에 옷 그림을 써 넣고(`app/scripts/character/wardrobe.gd`의 `_put`), 상점의 인형이 그것을 원래 옷으로 적어 둔다(`market/preview/doll.gd`의 `_make_private`). 본 앱에 상점을 잇는 `r4-host-wiring`과 함께 고친다 | 대기 |
| look-exit-hang | fix(godot): 처음 보는 셰이더가 있는 채 켜자마자 끄면 끝나는 중에 멈추고 프로그램이 남는 일이 있는 것. main에서도, 부드러운 그림자를 켜지 않아도 되풀이된다: 빈 캐시로 켜서 4.3초 안에 끄면 멈추고 5초를 넘겨 끄면 멈추지 않는다. 캐시가 쌓이면 사라진다. 원인은 아직 모른다. 남은 프로그램이 쌓일 수 있어 먼저 한다 | 대기 |

## 전체

| 아이디 | 제목 | 상태 |
| --- | --- | --- |
| first-10 | 처음 10분과 한 작품으로 보이는 화면 | 대기 |
| soak | 두 시간 켜 두기: 메모리와 그리는 일 | 대기 |
| engine-dinput-crash | fix(godot): 고돗이 켜진 지 몇 초 안에 드물게 튕기는 것(0xC06D007F). r13-ui-test 심사에서 창을 띄운 96번 중 1번, 끄기 시험 22번 중 1번 났고, 덤프에서는 윈도우의 `dinput8.dll`이 `inputhost.dll`의 함수를 읽지 못했다. 12월 23일 이벤트 기록에 세 번 있고 하나는 다른 폴더의 `godot.exe`다. 우리 코드 탓인지, 이 컴퓨터만의 일인지 아직 모른다. 튕김은 SHIP-GATE의 자동 실패라 팔기 전에 까닭을 찾는다 | 대기 |
| install | 설치 파일과 모델 받기 | 대기 |
| lic-credits | docs(godot): 에셋마다 출처와 조건을 `CREDITS.md`에 적기. 크리스마스, 강의실, 책상 모델은 저장소의 `tools/blender` 스크립트로 만들었지만 그렇게 적은 줄이 없다 | 대기 |
| release-notes | 팔 때 필요한 것: 만든 이와 조건, AI 안내, 개인정보 | 사용자 |

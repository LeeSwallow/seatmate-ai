# 꾸미기 설계: 방, 머리, 새 인물, 일상복

요청 49("방 꾸미기 요소도 추가해줘"), 50("캐릭터와 옷, 헤어핀 등 꾸미기 요소"), 심사 기준 R23과 R24의 설계다.
조사와 근거는 [research/decorating.md](../research/decorating.md)에 있다. 여러 사람이 이 문서만 보고 동시에 만든다.
**표의 id, 크기, 좌표가 약속이다.** 바꾸려면 이 문서를 먼저 고친다.

| 맡은 일 | 읽을 곳 | 만드는 곳 |
| --- | --- | --- |
| `deco-module` | 1~4장, 9장 | `godot/modules/decor`, `godot/modules/market`의 `schema/kinds.json`, `schema/item.schema.json`, `market.gd`, `ui/{detail,card,market_view,icons}.gd`(고칠 줄은 3.1장에 모두 있다), `godot/tools/blender/kit`의 `budget.json`, `check_budget.py`, `import_rules.py`(4.4장) |
| `deco-desk`, `deco-wall`, `deco-floor` | 1장, 2장, 5장 | 자기 갈래의 폴더만: `godot/assets/decor/{desk,wall,floor}/`, `godot/tools/blender/decor/{desk,wall,floor}/` |
| `outfit-accessories`(짓는 중) | 3.2장, 3.5장, 8.4장 | 안경, 머리띠, 모자와 그것을 다는 옷장의 `accessory` 길 |
| `hair-pins` | 3.5장, 6장, 8.4장 | `godot/assets/outfits/hair_<이름>/`, `godot/modules/wardrobe/hair`(장신구의 미리보기 포함), 옷장의 저장 둘째 판 |
| `hair-styles` | 3.5장, 6장, 8.4장 | `godot/assets/hair/<이름>/`, `godot/modules/wardrobe/hairstyle`(머리의 미리보기 포함), `wardrobe_module.gd`의 `hair` 갈래 |
| `char-base`, `char-miharu`, `char-gaon`, `char-new-a`, `char-new-b` | 7장 | `godot/modules/cast/people/<id>/`, `godot/assets/cast/<id>/` |
| `wear-a` | 8장 | `godot/assets/outfits/wear_a_<이름>/`, 색이 한 벌을 통째로 바꾸게 하는 일(8.4장의 가) |
| `wear-b` | 8장 | `godot/assets/outfits/wear_b_<이름>/`, 앉으면 가방을 고리에 거는 일(8.4장의 나) |

**옷장의 파일은 여러 일이 함께 고친다.** 누가 무엇을 어느 차례로 고치는지는 8.4장의 두 표가 정한다.

## 0. 한눈에

- **자유롭게 놓고, 붙는 도움을 준다.** 겹치면 막기 전에 가장 가까운 빈 곳으로 옮겨 준다. 처음부터 완성된 **조합 셋**도 있다.
- **하린은 늘 보인다.** 얼굴, 두 팔, 태블릿, 칠판을 보는 눈길, 사람이 지나는 길은 비워 둔다. 2.3장의 상자가 그 규칙이다.
- **기본 구도에 잘 보이는 자리는 다섯이다:** 하린 책상, 창가 빈 책상, 창턱, 창 가로대, 하린 의자의 등받이. 여기에 놓을 물건을 먼저 잘 만든다. 바닥과 벽은 다른 구도에서만 보인다.
- 물건 48가지(책상 18, 벽과 창 15, 바닥과 천 15), 머리 장신구 14, 머리 모양 5와 색 8, 새 인물 5, 일상복 10벌.
- 모두 무료이고 바로 쓴다. 뽑기, 기간, 화폐가 없다.
- 마켓에 갈래 셋이 생긴다: `decor`(방 꾸미기), `hair`(머리), `accessory`(장신구). **머리핀을 `outfit`으로 올리면 입던 옷이 벗겨진다.** 그래서 나눈다(3.2장).

## 1. 모든 물건이 지킬 것

| 항목 | 약속 |
| --- | --- |
| 단위와 방향 | 1 = 1m. 앞이 +Z, 위가 +Y |
| 원점 | 바닥 물건은 밑면 가운데, 벽 물건은 뒷면 가운데, 거는 물건은 고리, 유리는 가운데, 의자 물건은 앉는 면 가운데 |
| 삼각형 | 가장 긴 쪽이 0.35m 이하면 LOD0 1,500개, 그보다 크면 2,500개까지. LOD0이 500개를 넘으면 LOD1을 만들고 LOD0의 45% 이하로 한다(`tools/blender/kit/budget.json`과 같은 값) |
| 그림 | `<이름>_albedo`, `_normal`, `_orm`의 한 변은 표의 값(512 또는 1024)이고 **`_tint`는 그 절반**(256 또는 512)이다. `_tint`는 색을 나누는 자리만 적는다. 경계가 두어 점 번지므로 색이 갈리는 곳을 이음매나 단차에 둔다. `.import`는 옷과 같다(BC7, 법선은 BC5, 밉맵). 그러면 하나가 1024는 4.33MB, 512는 1.08MB다. 글자가 읽혀야 하는 면은 같은 그림의 절반을 그 면에 준다. 그림을 더 두지 않는다. `choices`의 모양들도 그림 한 벌을 나눠 쓴다 |
| 물들이기 | `_tint`의 R, G, B가 색을 바꿀 자리다. 옷과 같은 방식이고, 겉면의 R+G+B는 1이다. 놋쇠처럼 남길 자리는 `item.json`의 `x-undyed`에 몫을 적는다. `_tint`는 GLB의 재질에 넣지 않는다(예산 검사가 그림을 두 벌 쓴다고 센다). 꾸미기 모듈이 이름으로 찾아 입힌다 |
| 모양 | 곧은 상자의 모서리는 2~6mm로 굴린다. 완전히 똑바른 물건은 없다. 책은 1~3도 돌아가 있고, 천은 두께가 있고, 화분의 흙은 볼록하다 |
| 쓴 자국 | 물건마다 하나씩 있다. 표의 "재질" 칸에 적었다 |
| 빛과 외곽선 | 하린과 같은 빛, 방의 다른 소품과 같은 재질과 외곽선. 3.5m 밖에서는 외곽선을 끈다 |
| 글자 | 실제 상표, 책 제목, 로고, 사람 이름을 쓰지 않는다. 표지와 포스터는 직접 그린 무늬다 |
| 폴더 | 물건 하나가 폴더 하나다: `models/<이름>.glb`, `textures/<이름>_albedo.png` 등과 저마다의 `.import`, 그리고 바로 아래에 `item.json`과 `thumb.webp`(480×600). **GLB가 `models` 밖에 있으면 예산 검사가 세지 않는다.** id는 `decor.` 뒤에 이름의 `_`를 `-`로 바꾼 것 |
| 출처 | `credits`와 `license`를 채운다. 직접 만든 것이면 `직접 만듦`. 갈래 폴더의 `CREDITS.md`에 도구와 만든 법을 적는다 |

### 색표

물건은 아래 14색에서만 고른다. 그래서 무엇을 함께 놓아도 색이 맞는다. 방의 책상, 남색 가방, 청록 의자와 나란히 두고 골랐다.

| id | 이름 | 색 | L\* |
| --- | --- | --- | --- |
| `milk` | 우유 | `#f1eadc` | 93 |
| `sand` | 모래 | `#d8c5a3` | 80 |
| `peach` | 복숭아 | `#e8b49c` | 77 |
| `brick` | 벽돌 | `#b5674e` | 52 |
| `mustard` | 겨자 | `#d6a94c` | 72 |
| `moss` | 이끼 | `#7c8c62` | 56 |
| `mint` | 박하 | `#a9cdbf` | 80 |
| `sky` | 하늘 | `#a6c3da` | 77 |
| `navy` | 남색 | `#40537b` | 35 |
| `plum` | 자두 | `#7f5a6c` | 43 |
| `ink` | 먹 | `#3b404c` | 27 |
| `birch` | 자작나무 | `#e2d3ba` | 85 |
| `walnut` | 호두나무 | `#8a5f45` | 44 |
| `brass` | 놋쇠 | `#c4a163` | 68 |

- **첫 색은 L\* 32~80이다.** 처음 놓일 때의 색이다. 낮의 흰 벽 앞에서 우유색 물건이 사라지는 것을 블록아웃에서 보았다. 우유색과 자작나무는 둘째부터 둔다.
- 강한 원색, 형광색, 순수한 검정과 흰색은 쓰지 않는다.
- 천과 나무는 무늬가 색보다 먼저 보여야 한다. 색만 다른 두 물건이 같은 물건으로 보이면 안 된다.

## 2. 놓는 곳(세미나실)

방 좌표다. 원점은 하린 의자, 창은 −z, 칠판은 +x, 복도는 +z. `assets/campus/layout.json`과 같다.
파일은 `godot/modules/decor/surfaces/campus.json`이다. 방 장면에 `decor_surface` 그룹의 `Marker3D`가 같은 이름으로 있으면 그쪽을 쓴다(계절 모듈의 `season_anchor`와 같은 방식).

### 2.1 자리

| id | 이름 | 갈래(`on`) | 가운데 | 크기 | 높이까지 | 처음 방향 | 잘 보이는 구도 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `desk.mine` | 내 책상 | `desk` | (0.5, 0.745, 1.5) | 0.76×1.8 | 0.45 | -90° | monitor, wide |
| `desk.hers` | 하린 책상 | `desk` | (0.5, 0.745, -0.36) | 0.76×1.8 | 0.45 | 0° | seat, wide, desk |
| `desk.next` | 창가 빈 책상 | `desk` | (-1.3, 0.745, -0.36) | 0.76×1.8 | 0.6 | 45° | seat, front, wide, room |
| `window.sill` | 창턱 | `sill` | (-0.2, 0.965, -1.465) | 7.9×0.16 | 0.45 | 0° | seat, front, window, wide |
| `shelf.low` | 낮은 책장 위 | `shelf` | (2.3, 0.8, -1.385) | 1.25×0.28 | 0.5 | 0° | wide, room |
| `shelf.tall` | 높은 책장 위 | `shelf` | (-2.31, 1.92, 4.235) | 2.62×0.28 | 0.5 | 180° | back |
| `floor.window` | 창가 바닥 | `floor` | (-0.64, 0, -0.85) | 0.48×0.86 | 0.9 | 0° | seat, wide |
| `floor.front` | 칠판 앞 바닥 | `floor` | (1.77, 0, 0.56) | 1.66×3.48 | 1.8 | -90° | wide, room |
| `floor.back` | 뒷벽 앞 바닥 | `floor` | (0.875, 0, 4.02) | 3.55×0.68 | 1.9 | 180° | back |
| `floor.rug` | 깔개 바닥 | `rug` | (-0.3, 0, 1.5) | 7.2×5.6 | 0.03 | 0° | wide, room, back |
| `window.rail` | 창 위 봉 | `rail` | (-0.2, 2.46, -1.44) | 7.9×0.12 | 1.6 | 0° | wide, room, window |
| `window.bar` | 창 가로대 | `bar` | (-0.2, 2.02, -1.515) | 7.9×0.12 | 0.95 | 0° | seat, front, window |
| `window.glass` | 창유리 | `glass` | (-0.2, 1.485, -1.597) | 7.9×1.03 | 0.01 | 0° | seat, front, window |
| `wall.board` | 칠판 위 벽 | `wall` | (3.835, 2.67, 0.935) | 3.23×0.66 | 0.12 | -90° | room, wide |
| `wall.back` | 뒷벽 | `wall` | (1.325, 1.975, 4.395) | 4.45×2.05 | 0.25 | 180° | back |
| `wall.west` | 문서판 위 벽 | `wall` | (-4.235, 2.635, 1.25) | 5.3×0.83 | 0.25 | 90° | front |
| `wall.corner` | 옷걸이 옆 벽 | `wall` | (-4.235, 1.475, 3.23) | 1.54×1.35 | 0.12 | 90° | back |
| `ceiling.window` | 창가 천장 고리 | `ceiling` | (-0.2, 3.262, -1.15) | 6×0.3 | 1.2 | 0° | wide, room, low |
| `seat.hers` | 하린 의자 | `seat` | (0, 0.45, 0) | 0.45×0.45 | 0.6 | 90° | wide, seat |
| `seat.mine` | 내 의자 | `seat` | (-0.1, 0.45, 1.42) | 0.45×0.45 | 0.6 | 90° | room |

- **크기**는 바닥에 놓는 자리는 x×z, 벽과 유리는 가로×세로다. **처음 방향**은 놓는 순간 물건의 앞이 보는 쪽이다(0이 +z).
- **물건의 상자를 세우는 법.** 책상, 선반, 창턱, 바닥, 깔개, 의자는 물건의 밑면이 가운데의 y에 온다. 벽과 유리는 물건의 가운데가 오고 두께는 방 쪽으로 나온다. 봉, 가로대, 천장은 물건의 위 끝이 온다. 의자 담요만 앉는 면에서 0.09 위, 뒤로 0.225 물려서 등받이에 건다.
- `window.sill`의 폭은 0.16뿐이다. 깊이가 더 큰 물건은 창턱에 놓이지 않고, 까닭을 말한다.
- 거는 물건은 뒷면이 유리에서 2cm 떨어지도록 방 쪽으로 나온다. 화분처럼 깊은 물건은 짧은 팔이 달린 고리를 함께 만든다.
- **`window.bar`(y 2.02)는 기본 구도의 화면 위 끝보다 높다.** 기본 구도에서 보이려면 0.35m보다 길게 늘어져야 한다. 알전구와 덩굴의 길이는 그래서 정했다.
- `window.rail`에 커튼이나 가리개를 달면 그 폭의 블라인드 살은 숨는다.
- `window.glass`에서는 창틀을 넘지 못한다. 한 칸은 x = −4.2 + 1.0n에서 시작한다.
- 옆 사람들의 책상(x −3.1의 두 책상과 (−1.3, 1.5))은 꾸미지 않는다. 남의 자리다.

### 2.2 물건 위의 자리

위에 얹은 물건은 받친 물건과 함께 움직이고 함께 치워진다. 한 겹까지만 얹는다.

| 받치는 물건 | 면 | 높이 | 크기(가로×깊이) | 얹는 물건의 높이까지 |
| --- | --- | --- | --- | --- |
| 읽다 만 책 세 권 | `top` | 0.096 | 0.18×0.13 | 0.15 |
| 책상 선반 | `top` | 0.118 | 0.54×0.18 | 0.32 |
| 책상 선반 | `under` | 0 | 0.5×0.18 | 0.1 |
| 벽 선반 | `top` | 0.018 | 0.58×0.16 | 0.35 |
| 협탁 | `top` | 0.52 | 0.34×0.34 | 0.45 |
| 낮은 책장 | `top` | 0.86 | 0.76×0.26 | 0.5 |

잎이 늘어지는 화분(`고사리`)은 화분의 밑면(크기의 62%)만 면 안에 들면 된다. 잎은 밖으로 나와도 된다.

**상태가 있는 물건의 크기.** 5장 표의 크기와 규칙은 언제나 **지금 상태의 크기**로 살핀다. 첫 줄이 처음 놓을 때의 상태다. 커튼은 **폭 0.26m로 묶인 채** 놓인다. 5장의 커튼 크기(1000)는 다 쳤을 때다.

| 물건 | 상태 | 이름 | 크기(mm) | 뜻 |
| --- | --- | --- | --- | --- |
| 커튼 한 폭 | `tied` | 묶기 | 260×1480×90 | 가운데로 모아 끈으로 묶는다. 처음 |
| 커튼 한 폭 | `half` | 반쯤 | 620×1480×90 | 창 한 칸의 반 |
| 커튼 한 폭 | `drawn` | 치기 | 1000×1480×90 | 창 한 칸을 덮는다 |
| 접는 천 가리개 | `half` | 반쯤 | 980×420×50 | 위쪽만 가린다. 처음 |
| 접는 천 가리개 | `up` | 걷기 | 980×160×70 | 단이 모두 접혀 올라간다 |
| 접는 천 가리개 | `down` | 내리기 | 980×1000×40 | 창 한 칸을 덮는다 |
| 알전구 줄 | `draped` | 늘어뜨리기 | 2000×440×40 | 두 번 처진다. 처음 |
| 알전구 줄 | `straight` | 곧게 | 2000×90×40 | 팽팽하게 건다 |

상태를 바꿀 때도 놓을 때와 같은 규칙을 지난다. 커튼을 치려는데 옆 화분에 닿으면 상태를 바꾸지 않고 까닭을 말한다("펼치면 다른 물건에 닿습니다."). 아래 조합 셋의 물건은 모두 가장 넓은 상태로 바꾸어도 규칙을 지난다.

### 2.3 비워 둘 곳

놓을 때 물건의 상자가 아래 상자에 들어가면 막는다.

| id | 무엇 | 낮은 구석 | 높은 구석 | 놓아도 되는 층 | 말 |
| --- | --- | --- | --- | --- | --- |
| `arms` | 하린의 두 팔과 태블릿 | (0.08, 0.745, -0.4) | (0.66, 1.25, 0.46) | `mat` | 하린이 쓰는 자리입니다 |
| `my_tablet` | 내 태블릿과 그 앞 | (0.02, 0.745, 1.24) | (0.62, 1.1, 1.62) | `mat` | 내 화면이 가려집니다 |
| `board` | 칠판을 보는 눈길 | (1.1, 1, 0.1) | (3.7, 2.3, 2.6) | 없음 | 칠판이 가려집니다 |
| `walk_board` | 칠판 앞 길 | (2.65, 0, -0.5) | (3.6, 2, 3.6) | `rug` | 사람이 지나는 길입니다 |
| `walk_back` | 뒤쪽 길 | (-3.8, 0, 2.45) | (3.6, 2, 3.6) | `rug` | 사람이 지나는 길입니다 |
| `walk_chairs` | 의자 뒤 길 | (-0.88, 0, -0.38) | (-0.4, 2, 2.45) | `rug` | 사람이 지나는 길입니다 |
| `door` | 문이 열리는 자리 | (2.7, 0, 3.1) | (3.84, 2.1, 4.15) | 없음 | 문이 열리지 않습니다 |

상자만으로 지킬 수 없는 셋은 선으로 살핀다.

| 규칙 | 살피는 법 | 말 |
| --- | --- | --- |
| **하린의 얼굴과 손** | 아래 표의 카메라 다섯에서 하린의 여덟 점으로 그은 선이 물건의 상자를 지나면 막는다 | "하린이 가려집니다" |
| **머리 위로 솟는 물건** | `seat`과 `profile`에서 머리의 좌우 0.17, 높이 1.10~1.45를 지나 창까지 늘인 선(점은 좌우 −0.17, 0, 0.17과 높이 1.10, 1.275, 1.45의 아홉)에 높이 0.3이 넘는 물건이 걸리면 막는다. 책상, 선반, 창턱, 바닥에 놓는 것과 매단 화분, 풍경, 모빌만 본다. 벽과 유리의 물건, 의자의 물건, 커튼과 가리개, 폭 0.5가 넘는 줄(알전구, 깃발, 사진 줄)은 보지 않는다. 얇고 넓어서 머리에 돋은 것처럼 보이지 않는다 | "하린의 머리 뒤에 겹칩니다" |
| **창밖** | 창 한 칸(폭 1m)에서 창턱, 가로대, 봉의 물건이 가리는 넓이(높이 0.965~2.46)의 합이 0.45㎡를 넘으면 막는다. 두 칸에 걸친 물건은 칸마다 나누어 센다. 커튼과 폭 0.5가 넘는 줄은 세지 않는다 | "창밖이 거의 가려집니다" |

| 구도 | 카메라 |
| --- | --- |
| `seat` | (0.5, 1.14, 1.32) |
| `front` | (0.94, 1.2, 1.02) |
| `close` | (0.36, 1.13, 0.98) |
| `profile` | (0.8, 1.1, 1) |
| `low` | (0.62, 0.92, 1) |

| 하린의 점 | 점(m) |
| --- | --- |
| 얼굴 가운데 | (0.02, 1.07, 0) |
| 정수리 | (0, 1.2, 0) |
| 머리 왼쪽 | (0, 1.06, 0.12) |
| 머리 오른쪽 | (0, 1.06, -0.12) |
| 가슴 | (0, 0.86, 0) |
| 왼손 | (0.4, 0.8, 0.15) |
| 오른손 | (0.4, 0.8, -0.15) |
| 태블릿 | (0.49, 0.84, 0.01) |

둘째 규칙은 블록아웃에서 나왔다. 장스탠드를 하린 뒤 통로에 세웠더니 기본 구도에서 머리에 갓이 돋은 것처럼 보였다. 그래서 `floor.window`의 높이도 0.90까지다.

**카메라가 지나는 곳.** 자유롭게 도는 카메라에서 0.35m 안에 들어오거나 카메라와 하린 사이에 낀 물건은 0.2초에 걸쳐 흐려진다(점 무늬로 비침, 그림자는 남김). 이것은 막지 않는다.

### 2.4 원래 있던 물건

방에는 처음부터 물건이 있다. 놓을 자리 안에 드는 것은 아래가 전부다. 상자는 방 좌표이고, 시험용 방에서 쟀다.

- **비켜 준다:** 0.25초에 사라지고, 놓은 물건을 치우면 돌아온다.
- **비키지 않는다:** 놓지 못한다. 하린의 것이면 "하린의 물건이 있습니다", 나머지는 "옮길 수 없는 물건이 있습니다".
- 벽의 포스터와 지도는 놓은 벽 물건과 겹치면 비켜 준다. 자리는 `r1-campus-room`이 정한 뒤 `surfaces/campus.json`에 적는다.

| 원래 물건 | 어디 | 낮은 구석 | 높은 구석 | 겹치면 |
| --- | --- | --- | --- | --- |
| `can_redbean` | 하린 책상 | (0.541, 0.745, -0.289) | (0.609, 0.849, -0.221) | 비키지 않는다: 하린의 캔 |
| `candy_strawberry` | 하린 책상 | (0.579, 0.743, 0.198) | (0.621, 0.767, 0.252) | 비키지 않는다: 하린의 사탕 |
| `candy_strawberry` | 하린 책상 | (0.545, 0.743, 0.246) | (0.599, 0.767, 0.278) | 비키지 않는다: 하린의 사탕 |
| `earphone_case` | 하린 책상 | (0.512, 0.745, -0.402) | (0.578, 0.768, -0.328) | 비키지 않는다: 하린의 이어폰 |
| `notebook_harin` | 하린 책상 | (0.272, 0.743, 0.176) | (0.559, 0.758, 0.402) | 비키지 않는다: 하린의 공책 |
| `pen_yellow_clip` | 하린 책상 | (0.329, 0.752, 0.217) | (0.441, 0.762, 0.313) | 비키지 않는다: 하린의 펜 |
| `pencil_case` | 하린 책상 | (0.68, 0.745, -0.132) | (0.75, 0.799, 0.082) | 비키지 않는다: 하린의 필통 |
| `phone` | 하린 책상 | (0.278, 0.745, -0.309) | (0.432, 0.753, -0.221) | 비키지 않는다: 하린의 휴대폰 |
| `student_id` | 하린 책상 | (0.398, 0.745, -0.52) | (0.605, 0.749, -0.318) | 비키지 않는다: 하린의 학생증 |
| `tablet` | 하린 책상 | (0.385, 0.745, -0.145) | (0.575, 0.922, 0.155) | 비키지 않는다: 태블릿 |
| `notebook_mine` | 내 책상 | (0.294, 0.743, 1.605) | (0.576, 0.758, 1.823) | 비키지 않는다: 내 공책 |
| `tablet` | 내 책상 | (0.398, 0.745, 1.275) | (0.588, 0.922, 1.575) | 비키지 않는다: 태블릿 |
| `lectern` | 낮은 책장 | (2.761, 0.01, -1.36) | (3.339, 1.317, -0.54) | 비키지 않는다: 교탁 |
| `professor` | 창턱 | (0.932, 0.965, -1.679) | (1.356, 1.278, -1.248) | 비키지 않는다: 화분 "교수님" |
| `note_folded` | 하린 책상 | (0.604, 0.744, 0.266) | (0.706, 0.782, 0.374) | 비켜 준다 |
| `ring_binder` | 하린 책상 | (0.435, 0.745, -0.99) | (0.765, 0.781, -0.728) | 비켜 준다 |
| `textbook_numbers` | 하린 책상 | (0.602, 0.745, -0.628) | (0.797, 0.764, -0.372) | 비켜 준다 |
| `textbook_writing` | 하린 책상 | (0.614, 0.764, -0.617) | (0.775, 0.78, -0.393) | 비켜 준다 |
| `cup_takeaway` | 내 책상 | (0.605, 0.745, 1.604) | (0.725, 0.874, 1.726) | 비켜 준다 |
| `handout` | 내 책상 | (0.346, 0.745, 1.913) | (0.689, 0.754, 2.192) | 비켜 준다 |
| `highlighter` | 내 책상 | (0.41, 0.747, 1.929) | (0.47, 0.763, 2.041) | 비켜 준다 |
| `pen_red` | 내 책상 | (0.377, 0.748, 1.036) | (0.473, 0.76, 1.154) | 비켜 준다 |
| `sticky_pad` | 내 책상 | (0.668, 0.745, 1.173) | (0.732, 0.766, 1.238) | 비켜 준다 |
| `textbook_observe` | 내 책상 | (0.651, 0.745, 2.002) | (0.868, 0.769, 2.277) | 비켜 준다 |
| `thesis_draft` | 내 책상 | (0.308, 0.745, 0.98) | (0.634, 0.757, 1.23) | 비켜 준다 |
| `thesis_page` | 내 책상 | (0.392, 0.745, 0.756) | (0.738, 0.751, 1.044) | 비켜 준다 |
| `backpack` | 창가 빈 책상 | (-1.431, 0.746, -1.171) | (-1.057, 1.215, -0.794) | 비켜 준다 |
| `laptop` | 창가 빈 책상 | (-1.505, 0.747, -0.067) | (-1.255, 0.762, 0.267) | 비켜 준다 |
| `library_books` | 창가 빈 책상 | (-1.417, 0.745, -0.577) | (-1.143, 0.826, -0.263) | 비켜 준다 |
| `journals` | 창턱 | (2.04, 0.965, -1.6) | (2.424, 1.223, -1.405) | 비켜 준다 |
| `library_books` | 창턱 | (-3.145, 0.965, -1.589) | (-2.855, 1.046, -1.351) | 비켜 준다 |
| `novels` | 창턱 | (1.609, 0.965, -1.604) | (1.997, 1.197, -1.415) | 비켜 준다 |

**의자는 비키지 않는다.** 의자 하나를 상자 하나로 보면 앉는 면 위의 빈 곳까지 막힌다. 그래서 두 상자로 나누고, 의자의 자리와 방향으로 돌린다. 값은 `chair.glb`에서 쟀다(의자의 앞이 +z).

| 의자의 부분 | 가로 x | 높이 y | 앞뒤 z |
| --- | --- | --- | --- |
| 앉는 면과 다리 | −0.228 ~ 0.228 | 0 ~ 0.480 | −0.267 ~ 0.208 |
| 등받이 | −0.207 ~ 0.207 | 0.480 ~ 0.961 | −0.291 ~ −0.190 |

| 의자 | 자리 | 방향 |
| --- | --- | --- |
| 하린 의자 | (0, 0, 0) | 90° |
| 내 의자 | (-0.1, 0, 1.42) | 90° |
| 옆 의자 1 | (0.12, 0, 2.08) | 84° |
| 옆 의자 2 | (-1.84, 0, -0.86) | 97° |
| 옆 의자 3 | (-1.72, 0, -0.04) | 82° |
| 옆 의자 4 | (-1.8, 0, 1.08) | 92° |
| 옆 의자 5 | (-1.68, 0, 1.96) | 88° |
| 옆 의자 6 | (-3.52, 0, -0.8) | 90° |
| 옆 의자 7 | (-3.5, 0, 0.02) | 94° |
| 옆 의자 8 | (-3.53, 0, 1.06) | 87° |
| 옆 의자 9 | (-3.5, 0, 1.94) | 91° |

**겹침에서 보지 않는 원래 물건:** `room_shell`(벽, 바닥, 천장), `table`(책상), `sill`(창턱), `window_frame`(창틀), `blind_rail`과 `blind_slat`(블라인드), `bag_hook`(가방 고리). 물건을 올리거나 거는 바탕이라 늘 닿아 있다. 이들을 뚫고 나가는 것은 자리의 크기와 높이가 막는다. 창틀 앞에 거는 물건은 2.1장의 2cm로 떨어뜨리고, 블라인드 살은 커튼이 덮으면 숨긴다.

**세는 법.** 돌린 상자끼리 겹치는지 본다. 위아래 2mm, 옆 1mm까지는 닿은 것으로 본다. `mat`과 `rug`는 원래 물건과의 겹침을 보지 않는다(위에 얹힌다). 방석과 담요는 의자와의 겹침을 보지 않는다. 받친 물건과 그 위의 물건도 서로 보지 않는다. 놓은 물건끼리는 `soft`만큼 상자의 네 옆을 안으로 줄여서 본다: 고사리와 꽃 0.15, 덩굴·몬스테라·떡갈잎고무나무 0.2, 커튼·담요·바구니 0.1, 나머지 0. 원래 물건과는 줄이지 않고 본다.

**계절 소품과의 차례:** 사용자가 놓은 것 > 계절 소품 > 원래 물건. 꾸미기 모듈이 `decor.changed`에 상자들을 실어 보내면 계절 모듈은 겹치는 소품을 숨기고, 비면 다시 놓는다. 꾸미기 화면에서는 숨은 계절 소품의 수를 "잠시 치운 계절 소품 2개"로 알려 준다.

## 3. 마켓에 올리는 법

### 3.1 새 갈래

`godot/modules/market/schema/kinds.json`에 더한다. 차례는 옷, 머리, 장신구, 캐릭터, 방 꾸미기, 그다음은 지금 그대로다. `off`(끄는 단추의 글)와 `said`(켰을 때와 껐을 때의 말)는 새 칸이고, 없으면 지금처럼 움직인다.

```json
"hair":      { "label": "머리",      "mode": "one",    "use": "바꾸기",    "using": "지금 머리", "default": "hair.bob" },
"accessory": { "label": "장신구",    "mode": "many",   "use": "달기",      "using": "다는 중",   "default": "", "off": "떼기", "said": ["달았습니다", "뗐습니다"] },
"decor":     { "label": "방 꾸미기", "mode": "launch", "use": "놓아 보기", "using": "",          "default": "" }
```

`decor`가 `launch`인 까닭: 같은 머그를 둘 놓을 수 있어서 "켜짐"이 뜻이 없다. "놓아 보기"를 누르면 마켓이 닫히고 그 물건을 든 채로 꾸미기 화면이 열린다.

**`kinds.json`만 고치면 "놓아 보기"가 움직이지 않는다.** 지금 `market.gd`의 `launch`는 서식이 아니면 모두 `minigame.start`로 보낸다. 그래서 `deco-module`이 마켓의 코드도 함께 고친다. 다른 모듈의 파일은 고치지 않는 것이 규칙이지만, 이 표의 줄만은 이 일에 맡긴다.

| 파일 | 고칠 곳 | 바꿀 것 |
| --- | --- | --- |
| `market.gd` | `use()`의 `launch` 갈래 | 아래 `decor` 가지를 더한다. 말은 "관절 스탠드를 놓을 곳을 고릅니다" |
| `market.gd` | `_set_used()` | `market.use`에 싣는 것을 `_use_data()`로 떼어 낸다. 두 길이 같은 내용을 보내게 |
| `market.gd` | `use()`의 말 | `said`가 있으면 그것을 쓴다. 머리는 "이제 낮게 묶은 머리입니다" |
| `market.gd` | `setup()`, `teardown()`, `_on_take()` | `market.take`를 듣는다. 꾸미기 서랍에서 놓은 물건을 조용히 연다(4.5장) |
| `ui/detail.gd` | `_facts()`의 `fits` | 옷만 보던 것을 셋으로: "입을 수 있는", "할 수 있는"(머리), "달 수 있는 캐릭터"(장신구) |
| `ui/detail.gd`, `ui/card.gd` | "끄기" 단추 | `spec.get("off", "끄기")` |
| `ui/market_view.gd` | "지금 캐릭터에 맞는 것" 거르기 | `["outfit", "hair", "accessory", "", "@owned", "@liked"]` |
| `ui/icons.gd` | `PATHS` | 아래 그림 셋. 없으면 상자 그림이 나온다 |
| `schema/item.schema.json` | `$defs` | 3.3장 |

```gdscript
# use()의 launch 갈래. note_template 다음, else(미니게임) 앞
elif kind == "decor": # 여러 개 놓을 수 있어 '쓰는 것'으로 적지 않는다
	_publish(&"market.use", _use_data(kind, id, [id], true, []))
	return {"ok": true, "message": "%s 놓을 곳을 고릅니다" % Korean.with(name, "을", "를"), "undo": Callable(), "leave": true}

## market.use에 싣는 것. 지금 _set_used()의 var entry부터 data.merge까지를 글자 그대로 옮긴다.
## item과 payload는 사본이다. 듣는 쪽이 고쳐도 마켓의 목록은 그대로다
func _use_data(kind: String, main: String, now_ids: Array, on: bool, before: Array) -> Dictionary:
	var entry := catalog.get_entry(main)
	var data := {
		"kind": kind, "id": main, "ids": now_ids, "on": on, "previous": before,
		"item": entry.item.duplicate(true) if entry else {}, "folder": entry.get("folder", ""), "payload": entry.item.payload.duplicate(true) if entry else {},
	}
	if entry and providers.has(kind):
		data.merge(providers[kind].use_data(entry), true)
	return data

# 옮긴 자리에는 이 한 줄이 남는다(_set_used()의 끝, changed.emit(id) 앞)
_publish(&"market.use", _use_data(kind, main, now_ids, on, before))

## 다른 모듈에서 바로 쓴 항목을 조용히 연다. 이미 연 것, 모르는 id, 값이 있는 것은 지나간다
func _on_take(data: Dictionary) -> void:
	for id: Variant in data.get("ids", []):
		if id is String and catalog.has(id) and not shelf.owns(id) and int(catalog.get_entry(id).item.get("price", 0)) == 0:
			open(id)
```

`market.use`로 가는 내용(관절 스탠드):

```json
{ "kind": "decor", "id": "decor.desk-lamp", "ids": ["decor.desk-lamp"], "on": true, "previous": [],
  "item": { "id": "decor.desk-lamp", "name": "관절 스탠드" }, "folder": "res://assets/decor/desk/desk_lamp",
  "payload": { "scene": "models/desk_lamp.glb", "on": ["desk"], "size": [0.19, 0.43, 0.38] },
  "variant": "mustard" }
```

`item`과 `payload`는 `item.json`의 것이 모두 간다(위에서는 줄였다). `payload.scene`은 `folder`에서부터의 이름이다. `variant`는 `decor_provider`의 `use_data()`가 더하는, 미리보기에서 고른 색이다. 꾸미기 모듈이 아직 없으면 아무도 듣지 않으므로, 꾸미기 모듈과 이 변경은 같은 PR에 넣는다.

갈래 그림(24칸, 굵기 1.8, 지금 그림들과 같은 방식):

```gdscript
"hair": "<path d='M5.500 20V11.500a6.500 6.500 0 0 1 13 0V20M5.500 20h3v-6.200M18.500 20h-3v-6.200M8.500 13.800c3.200-.300 5.300-1.700 6.200-4 .200 1.900.500 3.100.800 4'/>",
"accessory": "<path d='M12 11.500c-2.500-3.300-5.300-4.400-8-3.900v7.300c2.700.500 5.500-.600 8-3.400zM12 11.500c2.500-3.300 5.300-4.400 8-3.900v7.300c-2.700.500-5.500-.600-8-3.400zM11 13l-2.700 6M13 13l2.700 6'/>",
"decor": "<path d='M8.200 4h7.600l2.700 7.500h-13zM12 11.500V19M8 19.500h8'/>",
```

**돌려 본 것(2026-12-23).** main(6f91059)의 사본에 위에 인쇄한 코드, 갈래, 그림과 3.3장의 `$defs`를 글자 그대로 떼어 넣고 가짜 통로로 확인했다. 놓아 보기는 `market.use`를 보내고 `minigame.start`를 보내지 않는다. **듣는 쪽이 받은 `item`과 `payload`를 고쳐도 마켓의 목록(`catalog.get_entry()`)은 그대로다.** 갈래 셋에서 모두 보았고, `_use_data()`의 `.duplicate(true)` 둘을 빼면 이 확인이 틀린다. `market.take`는 안 연 무료 항목만 열고 `market.unlocked`를 한 번 보낸다. 값이 있는 항목은 말없이 열지 않는다. 장신구는 "민무늬 똑딱핀을 달았습니다"와 "뗐습니다"로 말한다. 마켓의 시험은 넣기 전과 뒤가 같다: `run.gd` 통과 202, 실패 0. `run_ui.gd` 통과 366, 실패 1. 그 하나(`room_pack.plain`의 미리보기)는 main에서도 실패한다.

### 3.2 옷, 장신구, 머리를 나누는 까닭

`outfit`은 하나만 고르는 갈래다. 머리핀이 `outfit`이면 핀을 다는 순간 마켓이 앞의 옷을 물리고, 옷장은 기본 옷으로 돌아간다. 그래서:

- 머리 장신구 14가지는 `kind: "accessory"`다. 폴더는 `godot/assets/outfits/hair_<이름>/`이고 갈래는 폴더가 아니라 `item.json`이 정한다(마켓은 폴더 이름을 보지 않는다).
- `outfit-accessories`의 안경, 머리띠, 모자도 `accessory`로 올린다. 자리는 `face`, `head`다. 옮기는 일은 그 일이 끝까지 맡는다(8.4장의 라).
- 어느 자리에 달지는 미리보기 아래의 '자리' 단추로 고른다(6.2장).
- 한 자리에는 하나만 단다. 옷장이 `market.use`를 받아 같은 자리의 앞 것을 떼고, 남은 목록을 `market.current { kind: "accessory", ids }`로 돌려보낸다.
- 머리 모양을 바꾸어 달 수 없게 된 장신구는 떼지 않고 쉬게 한다. 그 머리로 돌아오면 다시 단다.

### 3.3 payload

`item.schema.json`의 `$defs`에 그대로 넣는다.

```json
{
  "decor": {
    "type": "object",
    "required": ["scene", "on", "size"],
    "properties": {
      "scene": {"type": "string", "x-file": "model", "description": "원점은 닿는 곳(바닥 물건은 밑면 가운데, 벽 물건은 뒷면 가운데, 거는 물건은 고리), 앞은 +Z"},
      "on": {"type": "array", "minItems": 1, "items": {"enum": ["desk", "shelf", "sill", "floor", "rug", "wall", "rail", "bar", "glass", "ceiling", "seat"]}},
      "size": {"type": "array", "minItems": 3, "maxItems": 3, "items": {"type": "number", "minimum": 0.001, "maximum": 3}, "description": "가로 x, 높이 y, 깊이 z(m)"},
      "layer": {"enum": ["thing", "mat", "rug"], "description": "mat와 rug는 다른 물건 밑에 깔린다"},
      "slot": {"enum": ["pad", "back"], "description": "의자의 자리. 방석은 pad, 담요는 back. 의자 하나에 하나씩만"},
      "turn": {"type": "number", "minimum": 0, "maximum": 90, "description": "한 번에 도는 각도. 빼면 15, 돌지 않으면 0"},
      "soft": {"type": "number", "minimum": 0, "maximum": 0.4, "description": "잎이나 천처럼 겹쳐도 되는 가장자리의 몫. 빼면 0"},
      "variants": {
        "type": "array",
        "maxItems": 8,
        "description": "색. 첫 색이 처음 놓일 때의 색이다. tints는 _tint 그림의 R, G, B 자리에 물들일 색",
        "items": {
          "type": "object",
          "required": ["id", "name", "swatch"],
          "properties": {
            "id": {"type": "string"},
            "name": {"type": "string"},
            "swatch": {"type": "string", "pattern": "^#[0-9a-fA-F]{6}$"},
            "tints": {"type": "array", "minItems": 1, "maxItems": 3, "items": {"type": "string", "pattern": "^#[0-9a-fA-F]{6}$"}}
          }
        }
      },
      "choices": {
        "type": "array",
        "maxItems": 8,
        "items": {"type": "object", "required": ["id", "name"], "properties": {"id": {"type": "string"}, "name": {"type": "string"}, "node": {"type": "string"}}}
      },
      "states": {
        "type": "array",
        "maxItems": 4,
        "items": {
          "type": "object",
          "required": ["id", "name"],
          "properties": {
            "id": {"type": "string"},
            "name": {"type": "string"},
            "size": {"type": "array", "minItems": 3, "maxItems": 3, "items": {"type": "number"}},
            "clip": {"type": "string"}
          }
        },
        "description": "첫째가 처음 놓을 때의 상태. size가 있으면 그 상태의 크기로 규칙을 살핀다"
      },
      "lights": {
        "type": "array",
        "maxItems": 3,
        "items": {
          "type": "object",
          "required": ["at", "color", "energy", "range", "when"],
          "properties": {
            "at": {"type": "array", "minItems": 3, "maxItems": 3, "items": {"type": "number"}},
            "color": {"type": "string", "pattern": "^#[0-9a-fA-F]{6}$"},
            "energy": {"type": "number", "minimum": 0, "maximum": 1.5},
            "range": {"type": "number", "minimum": 0.1, "maximum": 4},
            "when": {"enum": ["night", "always", "day"]}
          }
        }
      },
      "tops": {
        "type": "array",
        "maxItems": 3,
        "items": {
          "type": "object",
          "required": ["id", "at", "size", "high"],
          "properties": {
            "id": {"type": "string"},
            "at": {"type": "array", "minItems": 3, "maxItems": 3, "items": {"type": "number"}},
            "size": {"type": "array", "minItems": 2, "maxItems": 2, "items": {"type": "number"}},
            "high": {"type": "number", "minimum": 0.02, "maximum": 1}
          }
        },
        "description": "이 물건 위에 놓을 수 있는 면"
      },
      "pictures": {
        "type": "array",
        "maxItems": 6,
        "items": {
          "type": "object",
          "required": ["id", "node", "ratio"],
          "properties": {"id": {"type": "string"}, "node": {"type": "string"}, "ratio": {"type": "number", "minimum": 0.3, "maximum": 3}}
        },
        "description": "사용자의 그림을 끼우는 자리. ratio는 가로/세로"
      },
      "does": {"type": "array", "items": {"enum": ["steam", "sway", "clock", "spin", "weather", "music", "note"]}, "description": "꾸미기 모듈이 아는 움직임"},
      "sound": {"type": "string", "x-file": "audio"},
      "places": {"type": "array", "items": {"type": "string"}, "description": "놓을 수 있는 장소. 빼면 모두"}
    }
  },
  "hair": {
    "type": "object",
    "x-any-of": ["manifest", "builtin"],
    "properties": {
      "manifest": {"type": "string", "x-file": "data", "description": "hair.json. 옷장 모듈이 읽는다"},
      "scene": {"type": "string", "x-file": "model"},
      "builtin": {"type": "string"},
      "fits": {"type": "array", "minItems": 1, "items": {"type": "string"}},
      "length": {"enum": ["short", "medium", "long"]},
      "tied": {"type": "boolean", "description": "묶은 머리인지. 곱창 끈은 묶은 머리에만 단다"},
      "slots": {"type": "array", "items": {"enum": ["left", "right", "back", "crown"]}, "description": "이 머리에 달 수 있는 자리"},
      "under_hat": {"enum": ["keep", "flat", "none"], "description": "모자를 쓰면 그대로, 눌린 모양, 함께 쓸 수 없음"},
      "variants": {
        "type": "array",
        "maxItems": 8,
        "description": "색. 첫 색이 처음 놓일 때의 색이다. tints는 _tint 그림의 R, G, B 자리에 물들일 색",
        "items": {
          "type": "object",
          "required": ["id", "name", "swatch"],
          "properties": {
            "id": {"type": "string"},
            "name": {"type": "string"},
            "swatch": {"type": "string", "pattern": "^#[0-9a-fA-F]{6}$"},
            "tints": {"type": "array", "minItems": 1, "maxItems": 3, "items": {"type": "string", "pattern": "^#[0-9a-fA-F]{6}$"}}
          }
        }
      }
    }
  },
  "accessory": {
    "type": "object",
    "required": ["slots"],
    "x-any-of": ["manifest", "scene"],
    "properties": {
      "slots": {
        "type": "array",
        "minItems": 1,
        "items": {"enum": ["left", "right", "back", "crown", "face", "head", "neck", "hand", "bag"]},
        "description": "달 수 있는 자리. 첫째가 처음 다는 자리"
      },
      "scene": {"type": "string", "x-file": "model"},
      "manifest": {"type": "string", "x-file": "data"},
      "size": {"type": "array", "minItems": 3, "maxItems": 3, "items": {"type": "number"}},
      "fits": {"type": "array", "minItems": 1, "items": {"type": "string"}},
      "needs": {"enum": ["tied", "loose"]},
      "pair": {"type": "boolean", "description": "참이면 같은 것을 left와 right에 함께 달 수 있다('양쪽'). 빼면 거짓. 두 개가 든 묶음이라는 뜻이 아니다"},
      "variants": {
        "type": "array",
        "maxItems": 8,
        "description": "색. 첫 색이 처음 놓일 때의 색이다. tints는 _tint 그림의 R, G, B 자리에 물들일 색",
        "items": {
          "type": "object",
          "required": ["id", "name", "swatch"],
          "properties": {
            "id": {"type": "string"},
            "name": {"type": "string"},
            "swatch": {"type": "string", "pattern": "^#[0-9a-fA-F]{6}$"},
            "tints": {"type": "array", "minItems": 1, "maxItems": 3, "items": {"type": "string", "pattern": "^#[0-9a-fA-F]{6}$"}}
          }
        }
      }
    }
  }
}
```

보기 하나(관절 스탠드). 나머지 칸은 다른 갈래와 같다.

```json
{
  "schema": "seatmate.item/1", "id": "decor.desk-lamp", "kind": "decor", "version": "1.0.0",
  "name": "관절 스탠드", "summary": "밤이 되면 저절로 켜지는 책상 등",
  "price": 0, "released": "2026-12-23", "tags": ["책상", "조명", "밤"], "collections": ["focus"],
  "thumbnail": "thumb.webp",
  "credits": [{ "name": "SeatMate", "role": "모양, 그림" }],
  "license": { "name": "직접 만듦", "commercial": true, "modify": true, "redistribute": true },
  "size": { "triangles": 2500, "vram_mb": 4.34 },
  "payload": {
    "scene": "models/desk_lamp.glb", "on": ["desk"], "size": [0.19, 0.43, 0.38],
    "variants": [
      { "id": "mustard", "name": "겨자", "swatch": "#d6a94c", "tints": ["#d6a94c", "#c4a163"] },
      { "id": "milk", "name": "우유", "swatch": "#f1eadc", "tints": ["#f1eadc", "#c4a163"] }
    ],
    "lights": [{ "at": [0, 0.28, 0.12], "color": "#ffbf7a", "energy": 0.42, "range": 1.8, "when": "night" }]
  }
}
```

`size.vram_mb`는 그림 네 장의 VRAM을 재어 둘째 자리에서 올린 값이다(1024는 4.34, 512는 1.09). `tags`의 첫째는 꾸미기 서랍의 갈래다: `책상`, `벽`, `창가`, `바닥`, `천`, `조명`, `초록`. 여럿이면 여러 곳에 나온다.

**검사한 것(2026-12-23).** 이 문서에 인쇄된 `$defs`와 위의 보기를 그대로 떼어 마켓의 사본에 넣고 `schema/validate.gd`를 돌렸다. `decor.desk-lamp`(위의 보기), `decor.desk-riser`, `decor.floor-cushion`(`slot`), `hair.low-tail`, `accessory.hair-ribbon-satin`(`pair`), `character.baek-ideun`, `outfit.wear-a-oxford-vest`는 "문제 없음"이다. 일부러 틀린 둘은 모두 잡았다. 하나는 크기, 파일, 놓는 곳, 견본 색의 네 군데, 하나는 `does`에 `mat`을 적은 한 군데다. 모양 파일과 그림은 자리만 채운 것이라, 여기서 본 것은 `item.json`의 틀뿐이다. 관절 스탠드는 1장의 폴더 모양(`models/`)으로 두고 보았다. 8장의 대표 옷 열 벌의 `item.json`도 8.1~8.3장의 표대로 만들어 모두 "문제 없음"이었다. 지금 main의 스키마는 세 갈래를 모르므로 **`deco-module`이 갈래와 `$defs`를 먼저 합쳐야 다른 일들의 `item.json`이 읽힌다.**

### 3.4 상점 그림

`shop-photo`의 틀을 따른다. 방 물건은 이렇게 찍는다.

- 진짜 자리에 놓고 찍는다. 흰 배경에 혼자 두지 않는다. 물건이 화면 높이의 45~70%다.
- 눈높이보다 조금 위에서, 물건을 25~35도 돌려서. 등이 있는 물건은 저녁에, 유리는 낮의 창 앞에서.
- 곁에 크기를 아는 물건 하나(연필, 하린의 캔)를 흐리게 둔다.
- 자세히 보기의 그림은 넷: 방 전체에서 본 자리, 가까이, 모든 색 한 줄, 쓰는 순간(김, 불빛, 흔들림).

### 3.5 미리보기는 누가 만드나

마켓은 갈래마다 미리보기를 만들어 주는 쪽이 없으면 "이 갈래의 미리보기가 아직 없습니다"를 보여 준다. 그 상태로 물건을 올리지 않는다.

| 갈래 | 만드는 일 | 파일 | 보여 주는 것 | 고르는 단추 | `use_data()` |
| --- | --- | --- | --- | --- | --- |
| `decor` | `deco-module` | `modules/decor/providers/decor_provider.gd` | 방의 한 구석에 놓인 물건. 끌면 돌고, 손잡이로 낮과 밤을 바꾼다 | 색, 모양(`choices`), 상태(`states`) | `{ variant, choice, state }` |
| `hair` | `hair-styles` | `modules/wardrobe/hairstyle/hair_provider.gd` | 지금 인물의 머리와 어깨. 지금 단 장신구를 그대로 단다 | 머리색 여덟 | `{ variant }` |
| `accessory` | `outfit-accessories`가 만들고, `hair-pins`가 6.2장대로 채운다 | `modules/wardrobe/hair/accessory_provider.gd` | 지금 인물의 머리. 카메라가 고른 자리 쪽으로 돈다 | 자리(6.2장), 색 | `{ slot, variant }` |

- 셋 다 `modules/market/providers/provider.gd`를 이어 만들고, `market.ask_providers`를 들으면 `market.provide { provider }`로 건넨다.
- 옷장의 `_provide()`는 main에서 지금 옷 하나만 건넨다. `outfit-accessories`가 이것을 파일의 목록(`PROVIDERS`)으로 바꾸고 **있는 것만** 건넨다. `hair-styles`는 그 목록에 `hairstyle/hair_provider.gd` 한 줄을 더한다. 건네기 전에 `join(옷장)`이 있으면 부른다. 미리보기가 받는 통로는 바깥과 이어지지 않은 사본이라(`modules/market/core/sandbox.gd`), 옷장에 말하려면 이 손잡이가 있어야 한다.
- 옷장의 `_on_use()`도 `accessory`(`outfit-accessories`)와 `hair`(`hair-styles`)를 듣는다. 자기 갈래의 것만 자기 폴더의 파일로 넘긴다.
- 갈래를 합친 뒤 `hair.bob`의 `item.json`이 아직 없어도 마켓은 그대로 뜬다(항목이 없는 갈래는 메뉴에 나오지 않는다). `hair-styles`가 첫 머리와 함께 `hair.bob`을 올린다.

## 4. 꾸미기 모듈

### 4.1 파일

| 파일 | 하는 일 |
| --- | --- |
| `module.json`, `decor_module.gd` | 입구. `docs/MODULE-CONTRACT.md`를 따른다: `setup(ctx)`, `teardown()`, `data_version` 1. 방의 뿌리와 카메라는 `attach(room, camera)`로 받는다 |
| `core/surfaces.gd`, `surfaces/<장소>.json` | 자리, 비워 둘 곳, 비켜 주는 물건 |
| `core/rules.gd` | 놓을 수 있는지와 까닭. 화면을 모른다. 시험이 여기를 본다 |
| `core/limits.gd` | 한도 셋(4.4장) |
| `core/layout.gd` | 놓은 것의 목록, 고치기, 되돌리기, 저장 |
| `core/placer.gd` | 불러오고 놓고 색을 바꾸고 불을 켠다 |
| `ui/` | 꾸미기 화면 |
| `providers/decor_provider.gd` | 마켓의 미리보기(방의 한 구석에 놓아 보여 준다) |
| `presets/*.json` | 조합 셋 |
| `demo.tscn`, `tests/fake_ctx.gd`, `tests/run.gd` | 계약이 바라는 단독 시연과 가짜 통로, 4.8장 끝의 시험 |

### 4.2 놓기

1. 마우스에서 쏜 선이 물건의 `on`과 맞는 자리에 닿으면, 물건이 그 자리를 따라다닌다. 닿지 않으면 마지막 자리에 반투명하게 남는다.
2. **붙기.** 책상과 바닥은 5cm 칸, 자리의 가운데 선, 가장자리에서 2cm 안쪽, 이웃 물건의 가운데와 옆선(1.5cm 안)에 붙는다. 벽은 이웃과 같은 높이, 같은 간격, 눈높이 1.55에 붙는다. 붙은 선은 가는 파란 선으로 보여 준다. `Alt`를 누르는 동안 끄고, `G`로 늘 끄고 켠다.
3. **살피기.** 자리 밖으로 나갔나 → 높이를 넘었나 → 비워 둘 곳인가 → 눈길을 막나 → 비키지 않는 물건과 겹치나 → 놓은 물건과 겹치나. 겹침은 돌린 상자끼리 살핀다(바닥과 벽의 물건도 같은 상자로 보므로, 어느 쪽을 먼저 놓아도 결과가 같다). `soft`가 있는 물건은 가장자리의 그만큼은 겹쳐도 된다.
4. **밀어 주기.** 안 되면 같은 자리에서 12cm 안의 가장 가까운 되는 곳을 찾아(1cm 간격) 그곳에 그림자를 보여 준다. 누르면 거기에 놓인다.
5. 그런 곳도 없으면 붉은 점선 테두리와 까닭 한 줄을 보여 주고 놓지 않는다. 색만으로 알리지 않는다.
6. 놓으면 0.16초 동안 3% 눌렸다 돌아오고, 재질에 맞는 작은 소리가 난다. 움직임 줄이기에서는 소리만 난다.

**깔개.** 매트와 러그는 다른 물건 밑에 들어간다. 데스크 매트를 깔면 그 위의 물건과 원래 소품이 매트 두께만큼 올라간다(`decor.lift`). 하린의 손이 닿는 태블릿과 공책은 2mm까지만 올리고, 손끝이 파묻히지 않는지 본다.

돌리기는 15도씩(러그와 빈백도 같다). 벽 물건은 돌지 않고, 포스터만 ±3도로 기울인다. 크기는 바꾸지 않는다.

### 4.3 빛

- 진짜 빛은 한 번에 **넷까지**다. 카메라에서 가까운 차례로 켜고, 나머지는 빛나는 재질만 남긴다. 그림자는 `desk_lamp`와 `floor_lamp` 가운데 하나만 만든다.
- **하린 책상에 `desk_lamp`를 놓으면 무대의 스탠드 빛을 끈다**(`decor.lamp { on: true }`를 무대가 듣는다). 끄지 않으면 두 빛이 겹쳐 책상과 벽이 하얗게 탄다. 블록아웃에서 보았다.
- 세기의 출발점: 책상 등 0.42(닿는 거리 1.8m), 장스탠드 0.45(2.4m), 알전구 줄 0.10×3(1.3m), 무드등 0.16(1.0m), 난로 0.16(1.2m). 갓과 전구의 발광은 1.15배를 넘지 않는다. 밤 사진에서 완전히 흰 화소가 1%를 넘으면 낮춘다.
- `when: "night"`는 창밖의 `night` 값을 따라 서서히 켜진다.

### 4.4 저장

`ctx.store`의 `decor`. 고칠 때마다 0.5초 뒤에 쓴다. "저장" 단추는 없다.

```json
{
  "version": 1,
  "places": {
    "campus": {
      "items": [
        { "uid": "d1", "id": "decor.desk-riser", "on": "desk.next", "at": [0.02, -0.74], "turn": 0, "variant": "walnut" },
        { "uid": "d2", "id": "decor.desk-succulent", "on": "d1:top", "at": [0.17, 0.0], "turn": 0, "variant": "brick" },
        { "uid": "d3", "id": "decor.wall-curtain", "on": "window.rail", "at": [-2.10, 0.0], "turn": 0, "variant": "mint", "state": "tied" },
        { "uid": "d4", "id": "decor.desk-vase", "on": "window.sill", "at": [0.62, 0.0], "turn": 0, "variant": "sky", "choice": "aster" },
        { "uid": "d5", "id": "decor.desk-lamp", "on": "desk.hers", "at": [0.20, -0.62], "turn": 0, "variant": "mustard", "lamp": "auto" },
        { "uid": "d6", "id": "decor.desk-frame", "on": "window.sill", "at": [1.40, 0.0], "turn": 10, "variant": "birch", "pictures": { "photo": "3f9a…webp" } },
        { "uid": "d7", "id": "decor.wall-cork", "on": "wall.back", "at": [0.0, -0.40], "turn": 0, "variant": "birch", "notes": ["원고 3장까지", "", ""] }
      ]
    }
  },
  "presets": [{ "id": "my-1", "name": "시험 기간", "place": "campus", "items": [] }],
  "snap": true,
  "recent": ["decor.desk-lamp", "decor.desk-riser"]
}
```

- `at`은 그 자리의 가운데에서 잰 거리다(바닥은 x, z. 벽은 가로, 위). 방의 가구를 옮겨도 물건이 따라간다.
- `state`는 상태표(2.2장), `choice`는 모양표(5장)의 id다. `lamp`는 `lights`가 있는 물건의 불로, `auto`(저절로), `on`(켬), `off`(끔)이다. `notes`는 코르크 게시판의 쪽지 세 장이다. 없는 칸은 첫 값으로 읽는다.
- `recent`는 서랍의 "쓰던 것" 탭이다(4.5장).
- 모르는 id와 없는 자리는 **지우지 않고 남긴다.** 놓지만 않는다. 꾸미기 화면에 "찾을 수 없는 물건 1개"가 나온다.
- 내 그림은 `user://decor/pictures/`에 긴 쪽 2048까지 줄여 복사하고, 방에는 긴 쪽 512로 줄여 올린다(밉맵까지 한 장에 1.33MB). 가장 큰 포스터(594mm)에서 한 점이 1.2mm다. 원본의 위치는 적지 않는다. 밖으로 보내지 않고, 하린의 AI에게도 주지 않는다.

**한도.** 닿으면 놓지 않고 아래 글을 보여 준다. 글은 4.6장의 글 표와 같다.

| 무엇 | 한도 | 왜 | 글 |
| --- | --- | --- | --- |
| 한 장소의 물건 | 40개 | 그보다 많으면 방이 창고처럼 보인다. **사용자가 만나는 한도는 이것 하나다** | 물건을 40개까지 놓을 수 있습니다. 하나를 치우면 놓을 수 있습니다. |
| 삼각형(LOD0의 합) | 100,000개 | 가장 무거운 물건(2,500개)을 40개 놓아도 닿지 않는다 | 이 물건은 모양이 복잡해서 더 놓으면 화면이 느려집니다. 다른 물건을 치우면 놓을 수 있습니다. |
| 그림의 합 | 180MB | 서로 다른 물건 가운데 가장 무거운 40가지를 놓으면 160.3MB다(48가지를 다 세면 169.0MB). 남은 자리는 내 그림의 몫이다. 같은 물건과 같은 내 그림은 한 번만 센다 | 이 물건은 그림이 커서 더 놓으면 화면이 느려집니다. 다른 물건을 치우면 놓을 수 있습니다. |
| 얹기 | 한 겹 | 쌓은 것이 무너져 보인다 | 얹은 물건 위에는 놓을 수 없습니다. |
| 내 조합 | 12개 | 고르는 화면 한 장에 들어간다 | 조합을 12개까지 저장할 수 있습니다. 하나를 지우면 저장할 수 있습니다. |
| 조합의 이름 | 12자 | 카드 한 줄 | 이름은 12자까지 쓸 수 있습니다. |
| 코르크 쪽지 | 한 장에 40자 | 기본 구도에서 읽히는 크기 | 쪽지 한 장에 40자까지 쓸 수 있습니다. |
| 내 그림의 종류 | PNG, JPG, WebP | 앱이 읽는 것 | PNG, JPG, WebP 그림만 넣을 수 있습니다. |
| 내 그림의 크기 | 20MB | 불러오다 화면이 멎지 않게 | 20MB보다 작은 그림을 넣을 수 있습니다. |

- **앱에 든 물건만으로는 삼각형과 그림의 한도에 닿지 않는다.** 내 그림을 넣는 자리는 모두 14곳이다(포스터 1, 액자 세 점 3, 사진 줄 6, 코르크 게시판 2, 펠트 보드 1, 사진 액자 1). 다 채우면 18.7MB라, 가장 무거운 40가지와 더해도 179.0MB다. 밖에서 더한 물건이 있거나, 같은 액자를 여럿 놓고 저마다 다른 그림을 넣을 때만 닿는다. 내 그림을 넣을 때도 같은 셈을 하고 같은 글을 보여 준다. 처음에 적었던 삼각형 45,000개는 버렸다. 물건 40개의 평균이 45,343개라 개수보다 먼저 닿았고, 화면에는 그 까닭을 말할 글이 없었다.
- **빠르기는 이렇게 쟀다.** 방만 있을 때와, 물건 하나의 위 끝(삼각형 2,500개, 1024 그림 셋, 외곽선, 그림자)인 덩어리 40개를 더했을 때를 1920×1080에서 번갈아 쟀다(두 번, 가운데 값). RTX 5070 Ti에서 늘어난 시간은 GPU 0.04~0.07ms, CPU 0.02~0.15ms다. 심사 기준 2ms(9.1장)의 십분의 일에 못 미친다. **이 한 대에서만 쟀다.** 잎처럼 겹치는 반투명 그림과 등 넷의 빛은 넣지 않았다. `deco-module`이 진짜 물건으로 다시 잰다.
- 셈은 물건마다 `item.json`의 `size.triangles`와 `size.vram_mb`로 놓기 전에 한다. 이 값이 없는 물건은 물건 하나의 위 끝(2,500개, 4.34MB)으로 센다. 그런 물건이 40개여도 두 한도 안이다.
- **장소의 200MB와는 따로 센다.** `docs/MODULE-CONTRACT.md`의 "예산"은 한 장소의 그림을 200MB로 묶고, 세미나실이 이미 169.0MB를 쓴다. 그 한도는 올리지 않고, 방 물건을 거기에 더하지도 않는다. 장소의 합은 배치표로 정해진 것이고, 방 물건은 무엇을 놓을지 사용자가 고른다. 그래서 인물과 옷처럼 자기 한도를 갖는다. 둘을 더한 380MB는 게임 전체의 2,560MB(`budget.json`의 `runtime`) 안이다. 방 물건 48가지의 합이 세미나실과 같은 169.0MB인 것은 우연이다.

**예산 표에 더하는 일은 `deco-module`이 맡는다.** 지금 `tools/blender/kit/check_budget.py`는 방 물건의 모델을 하나씩 살피지만(모양, LOD, 재질) 합은 세지 않는다. 읽는 쪽과 값을 같은 PR에 넣는다. 갈래의 셋(`deco-desk`, `deco-wall`, `deco-floor`)은 이 파일들을 고치지 않는다.

`budget.json`의 맨 위 층에 한 줄(`places` 다음):

```json
"decor": { "pack": "decor", "most": 40, "lod0": 100000, "texture_vram_mb": 180 }
```

| 파일 | 더할 것 |
| --- | --- |
| `check_budget.py` | `decor`를 읽는 셈. `assets/<pack>` 아래에서 `item.json`이 있는 폴더를 물건 하나로 보고, 물건마다 그림의 VRAM과 LOD0의 세모를 더한 뒤, 저마다 무거운 차례로 `most`가지의 합을 한도와 견준다. `item.json`의 `size`가 잰 값보다 작거나 `models`에 GLB가 없으면 넘은 것으로 알린다. "어느 장소에도 적혀 있지 않아" 알림에서는 이 묶음을 뺀다. `--self-test`에 한도 안과 밖을 하나씩 더한다 |
| `import_rules.py` | `--check`가 `res://assets/<폴더>` 바로 아래의 묶음만 안다. `assets/` 다음의 길을 모두 보게 고친다(한 줄). 사본에서 고치니 물건의 폴더와 지금의 `campus`, `desk`가 모두 지났다 |
| `modules/decor/core/limits.gd` | 놓을 때 쓰는 같은 값 셋(40, 100,000, 180). 꾸미기의 시험이 `budget.json`과 같은지 본다 |
| `docs/MODULE-CONTRACT.md` | 고치지 않는다. 표에 더할 줄("방 꾸미기 물건이 쓰는 VRAM 180MB, 장소와 따로")을 PR의 보고에 적는다 |

- **`places`의 `packs`에 `decor`를 넣지 않는다.** 장소의 200MB에 더해지고, 물건마다 있는 `thumb.webp`가 "크기를 알 수 없는 형식"으로 걸린다.
- 사본에서 해 보았다(2026-12-23). 5장의 표대로 크기가 같은 GLB와 그림을 48가지 만들고 `.import`는 `court_sneakers`의 것을 썼다. main의 검사기는 `models`의 GLB 48개를 모두 셌고, `models` 밖으로 옮긴 하나는 "세지 않은 모델"로 알렸다. 위의 셈을 더하니 세모 52,700개, 그림 160.3MB로 한도 안이고, `_tint`를 다른 그림과 같은 크기로 두면 197.3MB로 걸렸다.

### 4.5 되돌리기와 조합

- 놓기, 옮기기, 돌리기, 색, 상태, 치우기, 조합 적용, 모두 치우기를 **각각 한 걸음**으로 50걸음까지 되돌린다. 조합 적용은 물건이 몇 개든 한 걸음이다. 앱을 끌 때까지 남는다.
- 조합을 적용하거나 모두 치우면 8초 동안 "되돌리기"가 있는 알림이 나온다. 다시 묻는 창은 띄우지 않는다.
- 사용자가 만든 조합은 이름을 붙여 저장한다. 조합의 그림은 그때의 화면을 찍어 쓴다.

**마켓에서 열지 않은 물건.** 꾸미기 서랍은 창고가 아니라 카탈로그다. 여는 일이 꾸미기를 막지 않는다.

| 물음 | 답 |
| --- | --- |
| 서랍에 무엇이 나오나 | 읽을 수 있는 방 물건 **모두**. 마켓에서 열었는지는 보지 않는다. 자물쇠, 가격, "열기" 단추가 없다 |
| 열지 않은 물건을 놓으면 | 바로 놓인다. 꾸미기가 `market.take { ids: [그 id], by: "decor" }`를 보내고, 마켓이 말없이 연다. 마켓에서는 "연 항목"에 들어간다 |
| 조합을 고르면 | 조합의 물건이 모두 놓이고, 안 연 것은 한꺼번에 `market.take`로 연다. 알림은 조합 이름 하나뿐이다 |
| 되돌리면 | 방만 돌아온다. 한 번 연 것은 연 채로 남는다. 다 무료라 잃는 것이 없다 |
| 놓지 않고 들었다 내려놓으면 | 열지 않고, "쓰던 것"에도 넣지 않는다 |
| 조합의 물건이 설치되어 있지 않으면 | 있는 것만 놓고 "물건 2개를 찾을 수 없어 빼고 놓았습니다."라고 말한다 |
| 나중에 값이 붙은 물건이 생기면 | `price`가 0보다 크고 열지 않은 것은 서랍과 조합에 나오지 않는다. 지금은 그런 물건이 없다 |

**"쓰던 것" 탭**은 놓아 본 물건을 최근 차례로 보여 준다(`recent`). 24가지까지, 같은 물건은 하나만. 놓을 때와 조합을 적용할 때 앞에 넣고, 치우거나 되돌려도 빼지 않는다. **비어 있으면 탭이 나오지 않는다.**

**처음 쓰는 사람이 아무것도 열지 않고 `B`를 누르면** 이렇게 된다.

1. 방은 비어 있다. 왼쪽 옆 판의 자리에 조합 셋(그림, 이름, 한 줄)과 "빈 방에서 시작"이 나온다. 하린을 가리지 않는다. 안내는 "조합에서 고르거나, 아래에서 물건을 골라 놓습니다." 한 줄이다.
2. 아래 서랍은 "전체" 탭이고 물건 48가지가 다 있다. "쓰던 것" 탭은 없다. 가격도 자물쇠도 없다.
3. '초록 창가'를 누르면 물건 18개가 놓이고 "'초록 창가'로 바꿨습니다. [되돌리기]"가 나온다. 처음이라 놓인 물건 15가지가 조용히 열린다. 마켓의 "연 항목"이 그만큼 는다.
4. 이제 "쓰던 것" 탭이 생기고, 그 15가지가 표의 차례로 들어 있다.
5. "빈 방에서 시작"을 누르거나 서랍의 물건을 바로 집으면 조합 판이 사라진다. 오른쪽 위의 "조합"을 누르면 같은 판이 다시 나온다(그때는 내가 저장한 조합도 아래에 있다). 놓은 물건이 하나도 없을 때 꾸미기를 열면 저절로 나온다.

들어 있는 조합 셋이다. 좌표는 자리의 가운데에서 잰 값이다. `1:top`은 그 표의 1번 물건 위라는 뜻이다. **처음 켜면 아무것도 놓여 있지 않다.** 꾸미기를 처음 열 때 조합 셋을 먼저 보여 준다.

**새벽 작업실** `dawn`: 스탠드와 알전구, 펠트 보드. 밤에 가장 좋다. 물건 16개, 삼각형 17,700개.

| # | 물건 | 자리 | 가운데에서 | 돌림 | 색 | 상태 |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | 관절 스탠드 | `desk.hers` | 0.2, -0.62 | 0° | mustard | 없음 |
| 2 | 세우는 펠트 보드 | `desk.hers` | -0.13, -0.8 | 0° | navy | 없음 |
| 3 | 읽다 만 책 세 권 | `desk.next` | 0, 0.06 | 20° | navy | 없음 |
| 4 | 도톰한 머그 | `desk.hers` | 0.31, -0.24 | 30° | brick | 없음 |
| 5 | 헤드폰 거치대 | `desk.next` | 0.2, -0.62 | 45° | walnut | 없음 |
| 6 | 조약돌 무드등 | `desk.next` | 0.18, 0.34 | 45° | peach | 없음 |
| 7 | 납작 오소리 인형 | `desk.next` | 0.12, -0.24 | 45° | sand | 없음 |
| 8 | 알전구 줄 | `window.bar` | -0.35, 0 | 0° | brass | `draped` 늘어뜨리기 |
| 9 | 알전구 줄 | `window.bar` | 1.7, 0 | 0° | brass | `draped` 늘어뜨리기 |
| 10 | 장스탠드 | `floor.front` | -0.6, -1.5 | 0° | milk | 없음 |
| 11 | 긴 러그 | `floor.rug` | -0.14, -1.05 | 0° | navy | 없음 |
| 12 | 탁상 시계 | `window.sill` | -0.3, 0 | 0° | brick | 없음 |
| 13 | 천 걸개 | `wall.board` | 0, 0 | 0° | navy | 없음 |
| 14 | 의자 담요 | `seat.hers` | 0, 0 | 0° | navy | 없음 |
| 15 | 둥근 러그 | `floor.rug` | 2.35, 0.3 | 0° | navy | 없음 |
| 16 | 빈백 | `floor.front` | 0.24, 0.7 | -60° | sand | 없음 |

**초록 창가** `green`: 화분과 얇은 천. 낮의 빛이 잘 든다. 물건 18개, 삼각형 26,400개.

| # | 물건 | 자리 | 가운데에서 | 돌림 | 색 | 상태 |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | 책상 선반 | `desk.next` | 0.02, -0.74 | 0° | walnut | 없음 |
| 2 | 고사리 화분 | `1:top` | -0.14, 0 | 0° | sky | 없음 |
| 3 | 작은 다육 화분 | `1:top` | 0.17, 0 | 0° | brick | 없음 |
| 4 | 매단 덩굴 화분 | `window.bar` | 0.42, 0 | 0° | milk | 없음 |
| 5 | 매단 덩굴 화분 | `window.bar` | 0.96, 0 | 0° | brick | 없음 |
| 6 | 작은 다육 화분 | `window.sill` | -0.46, 0 | 20° | milk | 없음 |
| 7 | 유리병 꽃 | `window.sill` | 0.62, 0 | 0° | sky | 없음 |
| 8 | 읽다 만 책 세 권 | `desk.next` | 0, 0.06 | 20° | moss | 없음 |
| 9 | 잎우산 도롱뇽 | `desk.next` | 0.2, -0.2 | 45° | mint | 없음 |
| 10 | 커튼 한 폭 | `window.rail` | -2.1, 0 | 0° | mint | `tied` 묶기 |
| 11 | 커튼 한 폭 | `window.rail` | 2.08, 0 | 0° | mint | `tied` 묶기 |
| 12 | 떡갈잎고무나무 | `floor.front` | -0.46, -1.42 | 0° | brick | 없음 |
| 13 | 몬스테라 | `floor.front` | 0.44, -1.36 | 0° | sand | 없음 |
| 14 | 빈백 | `floor.front` | 0.24, 0.7 | -60° | sand | 없음 |
| 15 | 둥근 러그 | `floor.rug` | 2.35, 0.3 | 0° | moss | 없음 |
| 16 | 천 걸개 | `wall.board` | 0, 0 | 0° | moss | 없음 |
| 17 | 보온 텀블러 | `desk.hers` | 0.3, -0.7 | 0° | mint | 없음 |
| 18 | 의자 방석 | `seat.hers` | 0, 0 | 0° | moss | 없음 |

**포근한 겨울** `warm`: 난로와 담요, 레코드. 크리스마스가 지난 뒤의 겨울. 물건 15개, 삼각형 22,200개.

| # | 물건 | 자리 | 가운데에서 | 돌림 | 색 | 상태 |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | 작은 전기 난로 | `floor.window` | 0, -0.18 | 20° | brick | 없음 |
| 2 | 레코드 스탠드 | `floor.front` | 0.35, -1.5 | 0° | walnut | 없음 |
| 3 | 빈백 | `floor.front` | 0.24, 0.7 | -60° | sand | 없음 |
| 4 | 담요 바구니 | `floor.front` | -0.56, 0.36 | 0° | sand | 없음 |
| 5 | 둥근 러그 | `floor.rug` | 2.35, 0.3 | 0° | brick | 없음 |
| 6 | 간식 접시 | `desk.next` | 0.1, 0.2 | 45° | sky | 없음 |
| 7 | 도톰한 머그 | `desk.next` | 0.18, -0.06 | 60° | moss | 없음 |
| 8 | 납작 오소리 인형 | `desk.next` | -0.06, -0.45 | 45° | sand | 없음 |
| 9 | 유리병 꽃 | `window.sill` | 0.6, 0 | 0° | milk | 없음 |
| 10 | 조약돌 무드등 | `window.sill` | -0.6, 0 | 0° | peach | 없음 |
| 11 | 커튼 한 폭 | `window.rail` | -2.1, 0 | 0° | plum | `tied` 묶기 |
| 12 | 커튼 한 폭 | `window.rail` | 2.08, 0 | 0° | plum | `tied` 묶기 |
| 13 | 천 걸개 | `wall.board` | 0, 0 | 0° | brick | 없음 |
| 14 | 관절 스탠드 | `desk.hers` | 0.2, -0.66 | 0° | moss | 없음 |
| 15 | 의자 담요 | `seat.hers` | 0, 0 | 0° | brick | 없음 |

**어떻게 확인했나.** 이 문서에 인쇄된 표만 읽는 검사로 셋을 모두 살폈다: 자리의 크기와 높이, 비워 둘 곳, 눈길, 머리 위, 비키지 않는 물건과 의자, 물건끼리의 겹침, 창 한 칸의 넓이. `soft`는 쓰지 않았다(쓰지 않아도 지난다). 방에서 잰 물건 가운데 2.4장의 표에 없는 56개와도 겹치지 않는지 따로 보았다. 상태가 있는 물건은 처음 상태와 가장 넓은 상태로 두 번 살폈다. 앞 판의 문서는 "검사를 거쳤다"고 적었지만, 그 검사는 커튼이 묶인 폭과 의자를 나누는 법을 코드 안에만 두고 있어서 표대로 다시 세면 커튼이 화분 "교수님"과(초록, 겨울), 책이 옆 의자와(새벽, 초록) 겹쳤다. 이번에 그 값을 표에 적고, 겹치던 책과 커튼을 옮겼다.

### 4.6 화면

`docs/ui-design.md`와 `modules/theme/tokens.gd`를 따른다. 흰 유리판, 파란 강조 하나, 글자 13 이상, 누르는 자리 44 이상.

```text
1920×1080
┌ 방 꾸미기 ─────┐        ┌ 내 자리 │ 창가 │ 벽 │ 바닥 │ 위에서 ┐        ┌ 되돌리기 │ 다시 │ 조합 │ 마치기 ┐
│ 놓은 물건 13/40 │        └──────────── 460×60 ────────────┘        └──────────── 372×60 ─────────┘
└── 236×64 ──────┘
┌ 관절 스탠드 ───┐                                                       ╭┄┄┄┄┄┄┄╮
│ 하린 책상      │                                                       ┆ 고른  ┆  파란 테두리 3px
│ ● ○ ● ●        │              (하린의 얼굴과 고른 물건은               ┆ 물건  ┆
│ 겨자           │               어떤 판에도 가리지 않는다)              ╰┄┄┄┄┄┄┄╯
│ 왼쪽으로│오른쪽으로│
│ 저절로│ 켬 │ 끔 │
│ 하나 더 │ 치우기   │
└── 300×336 ─────┘
              ( 눌러서 들고, 다시 눌러 놓습니다. 끌어도 됩니다.   R 돌리기   Alt 자유롭게   Delete 치우기 )
┌ 전체│책상│벽│창가│바닥│천│조명│초록│쓰던 것 ─────────────────────────────────────── [ 물건 찾기 ] ┐
│ [머그] [텀블러] [다육] [고사리] [꽃] [스탠드] [무드등] [시계] [연필꽂이] [책] [오소리]  →         │ 226
└──────────────────────────────────── 카드 148×154, 그림과 이름 ────────────────────────────────────┘

1280×720: 바깥 여백 16, 아래 서랍 184, 카드 116×112(아홉 장), 옆 판 264×310, 조합 판 296×394(1920에서는 380×466), 구도 단추 74
```

- **옆 판은 고른 물건의 반대쪽에 붙는다.** 물건이 화면의 오른쪽 절반에 있으면 왼쪽에 둔다. 처음 그린 틀에서 판이 고른 스탠드를 덮었다.
- **카메라는 아래 서랍만큼 고개를 숙인다**(세로 화각의 10%). 책상 앞쪽이 서랍에 가리지 않게.
- 물건을 드는 동안 서랍은 갈래 줄만 남기고 내려간다. 놓으면 0.28초에 올라온다.
- 구도: "내 자리"는 `seat`, "창가"는 `window`에서 뒤로 물러난 것, "벽"은 고른 벽을 바로 보는 것, "바닥"은 `room`, "위에서"는 책상이나 바닥을 바로 내려다보는 것(천장은 숨김). 갈래를 고르면 그 물건이 놓일 구도로 저절로 옮긴다. 사용자가 손수 돌린 뒤에는 저절로 옮기지 않는다.
- 글자 크기 150%에서는 옆 판의 단추가 한 줄에 하나가 되고, 서랍의 카드는 이름 두 줄을 받는다. 옆 판이 길면 안에서 굴린다.
- **옆 판에 나오는 줄은 물건마다 다르다.** 색(둘 이상일 때), 모양(`choices`), 상태(`states`), 불(`lights`: 저절로, 켬, 끔), 그림 넣기(`pictures`), 쪽지 쓰기(`note`), 돌리기, 하나 더, 치우기의 차례다. 해당하지 않는 줄은 비워 두지 않고 뺀다.
- 카드에는 가격도 "새로움" 딱지도 없다. 놓을 수 없는 물건은 흐리게 하지 않고, 들었을 때 까닭을 말한다.

**마우스와 글쇠.** 꾸미기 화면이 열려 있는 동안만 듣는다. 이야기의 `Space`, `Enter`, `1`~`4`, 모니터의 `M`과 부딪치지 않는다.

| 손짓 | 하는 일 |
| --- | --- |
| 왼쪽 누르기 | 물건 고르기. 고른 물건을 다시 누르면 든다. 든 것을 누른 곳에 놓는다 |
| 왼쪽 끌기 | 들고 옮겨 놓기 |
| 오른쪽 끌기 | 둘러보기. **물건은 움직이지 않는다** |
| 바퀴 | 들고 있으면 15도씩 돌리기, 아니면 다가가기 |

| 글쇠 | 하는 일 |
| --- | --- |
| `B` | 꾸미기 열기, 마치기 |
| `Tab`, `Shift+Tab` | 놓은 물건을 왼쪽부터 차례로 고르기 |
| `Enter` | 들기, 놓기 |
| 화살표 | 고른 물건을 1cm씩. `Shift`와 함께 5cm씩. 화면에서 보이는 방향대로 움직인다 |
| `[`, `]` | 놓을 수 있는 다른 자리로 옮기기 |
| `R`, `Shift+R` | 15도 돌리기, 거꾸로 |
| `C` | 다음 색 |
| `Ctrl+D` | 하나 더 |
| `Delete` | 치우기 |
| `Alt`(누르는 동안), `G` | 붙기 끄기, 붙기 바꾸기 |
| `Ctrl+Z`, `Ctrl+Shift+Z`, `Ctrl+Y` | 되돌리기, 다시 |
| `T` | 서랍으로 가기. 서랍 안에서는 화살표와 `Enter` |
| `H` | 단추를 숨기고 방만 보기 |
| `Esc` | 든 물건을 제자리로 → 고르기 풀기 → 마치기 |

글쇠만으로 모든 일을 할 수 있어야 한다. 끌지 않고도 할 수 있어야 한다.

**글.** 단추는 이름꼴, 안내는 짧은 '-습니다'. 하린의 말이 아닌 곳에 귀여운 말투를 쓰지 않는다.

| 때 | 글 |
| --- | --- |
| 처음 열었을 때 | 조합에서 고르거나, 아래에서 물건을 골라 놓습니다. |
| 자리 밖 | 여기에는 놓을 자리가 모자랍니다. |
| 창턱이 좁음 | 창턱보다 3cm 깊은 물건입니다. |
| 높이 | 위쪽 공간이 모자랍니다. |
| 겹침 | 다른 물건이 있습니다. |
| 비워 둘 곳, 원래 물건 | 2.3장과 2.4장의 "말"에 마침표를 붙여 쓴다 |
| 상태를 바꿀 자리가 없음 | 펼치면 다른 물건에 닿습니다. |
| 가득 참 | 물건을 40개까지 놓을 수 있습니다. 하나를 치우면 놓을 수 있습니다. |
| 삼각형이 많음 | 이 물건은 모양이 복잡해서 더 놓으면 화면이 느려집니다. 다른 물건을 치우면 놓을 수 있습니다. |
| 그림이 큼 | 이 물건은 그림이 커서 더 놓으면 화면이 느려집니다. 다른 물건을 치우면 놓을 수 있습니다. |
| 얹은 것 위에 얹음 | 얹은 물건 위에는 놓을 수 없습니다. |
| 내 조합이 가득 참 | 조합을 12개까지 저장할 수 있습니다. 하나를 지우면 저장할 수 있습니다. |
| 조합 이름이 김 | 이름은 12자까지 쓸 수 있습니다. |
| 쪽지가 김 | 쪽지 한 장에 40자까지 쓸 수 있습니다. |
| 그림을 읽지 못함 | PNG, JPG, WebP 그림만 넣을 수 있습니다. |
| 그림이 너무 큼 | 20MB보다 작은 그림을 넣을 수 있습니다. |
| 의자 자리가 참 | 의자 하나에 방석과 담요를 하나씩 놓을 수 있습니다. |
| 조합의 물건이 없음 | 물건 2개를 찾을 수 없어 빼고 놓았습니다. |
| 조합 적용 | '초록 창가'로 바꿨습니다. [되돌리기] |
| 모두 치움 | 물건 13개를 치웠습니다. [되돌리기] |
| 집중 중에 열려고 할 때 | 집중이 끝나면 꾸밀 수 있습니다. |
| 휴식이 1분 남음 | 1분 뒤에 집중이 시작됩니다. 지금 모습이 저장됩니다. |
| 찾을 수 없음 | 찾을 수 없는 물건이 1개 있습니다. 자리는 남겨 두었습니다. |

### 4.7 집중하는 동안

| 할 수 있다 | 할 수 없다 |
| --- | --- |
| 놓은 방을 그대로 본다 | 꾸미기 화면 열기(`B`, 마켓의 "놓아 보기") |
| 등을 한 번 눌러 켜고 끈다. 판도 소리도 나오지 않는다 | 옮기기, 색 바꾸기, 새로 놓기 |

- 풍경은 울리지 않는다. 덩굴, 커튼, 모빌의 흔들림은 절반이 된다. 레코드와 선풍기는 돌지만 소리가 없다. 알전구는 깜박이지 않는다.
- 휴식이 끝나면 든 물건을 제자리에 두고 꾸미기를 마친다. 하던 것은 잃지 않는다. 휴식을 늘려 주지는 않는다.
- 꾸미기는 상이 아니다. 집중 시간으로 여는 물건도, 집중을 그만두면 사라지는 물건도 없다.

### 4.8 주고받는 말

| 듣는 것 | 내용 |
| --- | --- |
| `market.use` | `{ kind: "decor", id, item, folder, payload, variant, choice, state }`(3.1장) 그 물건을 들고 꾸미기를 연다. 집중 중이면 열지 않고 "집중이 끝나면 꾸밀 수 있습니다."를 보여 준다. 다른 `kind`는 지나친다 |
| `market.ask_providers` | 미리보기를 건넨다 |
| `decor.open`, `decor.close` | 화면을 열고 닫는다 |
| `focus.started` | 꾸미기를 마치고 집중 상태로 들어간다 |
| `focus.finished`, `focus.stopped`, `focus.quit` | 집중 상태를 푼다. 다시 꾸밀 수 있다 |
| `focus.break_ending` `{ seconds }` | **아직 없는 소식이다.** 집중을 맡은 쪽이 보내면 "1분 뒤에 집중이 시작됩니다"를 띄운다. 없으면 `focus.started`에서 바로 저장하고 마친다 |

| 보내는 것 | 내용 |
| --- | --- |
| `market.take` | `{ ids, by: "decor" }` 서랍이나 조합으로 놓은 물건을 마켓이 조용히 연다. **새 소식이다.** 마켓 쪽은 3.1장의 `_on_take()` |
| `market.provide` | `{ provider }` 방 꾸미기의 미리보기(3.5장) |
| `decor.changed` | `{ place, items: [{ uid, id, on, box }], added, removed }` 계절 모듈과 기억이 듣는다 |
| `decor.lamp` | `{ on }` `on`이면 무대의 스탠드 빛을 끈다 |
| `decor.lift` | `{ surface, box, by }` 매트 위의 소품을 두께만큼 올린다 |
| `decor.opened`, `decor.closed` | `{ place, changed }` |
| `decor.failed` | `{ id, reason }` |

하린은 새 물건을 **다음 휴식에 한 번만** 알아본다. 무엇이 어디에 생겼는지만 넘기고, 대사는 `tone-guide.md`를 따라 따로 쓴다. 대사의 말맛은 사용자가 고른다.

시험(`tests/run.gd`)이 볼 것: 조합 셋이 규칙을 모두 지난다. 어느 차례로 놓아도 겹침의 판정이 같다. 50걸음 되돌리면 처음과 같다. 한도마다 정해진 글이 나온다. 열지 않은 물건을 놓으면 `market.take`가 한 번 나가고, 되돌려도 다시 나가지 않는다. 상태를 바꿀 때도 겹침을 살핀다. 저장하고 다시 읽으면 같다. 모르는 id가 남는다. 집중 중에 열리지 않는다. 글쇠만으로 놓고 돌리고 색을 바꾸고 치운다.

## 5. 물건 목록

크기는 가로×높이×깊이(mm)다. 삼각형은 LOD0의 위 끝이다. 색의 첫째가 처음 색이다. "까닭"은 `item.json`의 `summary`를 쓸 때 바탕이 되고, 이 까닭을 지키지 못한 물건은 올리지 않는다.

**움직임의 낱말.** 아래 표들의 "움직임" 칸에는 이 낱말만 쓴다. 낱말마다 `item.json`의 `payload`에서 적는 칸이 다르다. `does`에 들어가는 것은 일곱뿐이다. 나머지를 `does`에 적으면 마켓이 고칠 것으로 알린다.

| 낱말 | `item.json`의 자리 | 하는 일 |
| --- | --- | --- |
| `steam` | `does` | 집중을 시작한 뒤 10분 동안 김이 오른다. 움직임 줄이기에서는 나오지 않는다 |
| `sway` | `does` | 바람과 창 열림에 살짝 흔들린다. 집중 중에는 절반, 움직임 줄이기에서는 멈춘다 |
| `clock` | `does` | 바늘이 컴퓨터의 시각을 가리킨다 |
| `spin` | `does` | 날개나 판이 돈다. 누르면 켜고 끈다 |
| `weather` | `does` | 창밖 날씨를 따른다(비 오는 날 물방울) |
| `music` | `does` | 음악이 나오는 동안 움직이거나 작은 불이 켜진다 |
| `note` | `does` | 빈 쪽지에 직접 적는다(40자, 저장의 `notes`) |
| `mat` | `layer:"mat"` | 책상의 물건 밑에 깔린다. 원래 물건도 그 위로 올라간다 |
| `rug` | `layer:"rug"` | 바닥의 물건과 의자 밑에 깔린다. 사람이 지나는 길에도 놓인다 |
| `slot` | `slot` | 의자의 정해진 자리에 붙는다. 방석은 `pad`, 담요는 `back`. 의자 하나에 하나씩이고, 자리 안에서 옮기지 않는다 |
| `light` | `lights` | 진짜 빛(셋까지). `when`이 `night`면 해가 지면, `day`면 해가 들 때, `always`면 늘. 모빌은 `day`, 나머지 등은 `night` |
| `sound` | `sound` | 소리 파일 하나. 바람이 불 때 울리고 집중 중에는 울리지 않는다 |
| `picture` | `pictures` | 내 그림을 끼우는 자리(이름, 메시, 가로세로 비). 비우면 직접 그린 그림 |
| `choices` | `choices` | 모양을 고른다. 아래 표 |
| `states` | `states` | 상태를 고른다. 상태마다 크기가 다르면 `size`를 적는다. 값은 2.2장의 표 |
| `surface` | `tops` | 위에 물건을 놓는 면. 값은 2.2장의 표 |

| 물건 | 고를 것 |
| --- | --- |
| 유리병 꽃 | `freesia` 프리지어, `hydrangea` 수국, `aster` 들국화, `nandina` 남천 |
| 간식 접시 | `cookie` 버터 쿠키, `tangerine` 귤, `yakgwa` 약과 |
| 종이 포스터 | `path` 숲길, `night` 밤 창가, `wave` 파도, `teacup` 찻잔 |
| 창문 스티커 | `leaf` 잎사귀, `cloud` 구름, `wave` 물결, `snow` 눈송이 |
| 옷걸이 | `scarf` 목도리와 가방, `coat` 겨울 외투, `bare` 비우기 |
| 긴 러그 | `stripe` 가는 줄, `diamond` 마름모, `plain` 테두리만 |

첫째가 처음 모양이다. 모양을 바꾸어도 크기는 같다.

### 5.1 책상(`desk`)

18가지. LOD0의 합 19,760개, 색 58가지.

| 폴더 | 이름 | 크기(mm) | 놓는 곳 | 색 | 삼각형 | 그림 | 재질과 쓴 자국 | 까닭 | 움직임 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| `desk_mug` | 도톰한 머그 | 112×95×84 | desk shelf sill | sky milk brick moss | 900 | 512 | 유약 도자기. 입 닿는 테두리는 유약이 벗겨져 흙색이 보인다 | 집중을 시작할 때 김이 오른다. 처음 하나를 놓기 가장 쉬운 물건 | steam |
| `desk_tumbler` | 보온 텀블러 | 76×192×76 | desk shelf sill | mint ink milk peach | 700 | 512 | 분체 도장한 강철, 실리콘 띠. 뚜껑은 무광 플라스틱 | 키가 있어 낮은 물건들 사이의 세로선이 된다 | 없음 |
| `desk_succulent` | 작은 다육 화분 | 92×108×92 | desk shelf sill | brick milk ink | 1400 | 512 | 초벌 토분과 받침. 잎끝만 붉다 | 창턱 깊이(0.16)에 들어가는 가장 작은 초록 | 없음 |
| `desk_fern` | 고사리 화분 | 260×250×260 | desk shelf | sky milk moss | 1500 | 1024 | 유약 화분. 잎은 양면 카드, 뒷면이 밝다 | 늘어진 잎이 책상 모서리의 딱딱한 선을 끊는다 | sway |
| `desk_vase` | 유리병 꽃 | 120×290×120 | desk shelf sill | sky milk plum | 1500 | 1024 | 물이 든 얇은 유리. 꽃은 천 같은 두께로 짓는다 | 꽃 네 가지(봄 프리지어, 여름 수국, 가을 들국화, 겨울 남천)로 계절이 책상에 온다 | choices |
| `desk_lamp` | 관절 스탠드 | 190×430×380 | desk | mustard milk ink moss | 2500 | 1024 | 도장한 알루미늄, 놋쇠 관절, 천 전선 | 지금은 밤에 빛만 고이고 등이 없다. 그 빛의 주인이 된다 | light |
| `desk_pebble` | 조약돌 무드등 | 130×88×112 | desk shelf sill | peach milk sky | 500 | 512 | 속이 비치는 사기. 안쪽에서 빛이 번진다 | 글로우가 가장 예쁘게 받는 작은 빛. 집중이 끝나면 천천히 밝아진다 | light |
| `desk_clock` | 탁상 시계 | 112×104×48 | desk shelf sill | brick birch ink | 1100 | 512 | 나무 테, 볼록 유리, 돋은 숫자 | 진짜 시각을 가리킨다. 집중 중에 화면을 보지 않아도 된다 | clock |
| `desk_penpot` | 연필꽂이 | 88×196×88 | desk shelf | moss milk navy | 1500 | 512 | 손으로 빚은 자국이 남은 도자기. 연필, 자, 붓 | 책상을 쓰는 사람이 있다는 느낌을 준다 | 없음 |
| `desk_books` | 읽다 만 책 세 권 | 222×96×160 | desk shelf sill | brick navy moss | 600 | 1024 | 천 제본과 종이. 표지는 직접 그린 무늬, 갈피끈 | 다른 물건의 받침이 된다 | surface |
| `desk_badger` | 납작 오소리 인형 | 210×82×132 | desk shelf sill | plum ink sand | 1500 | 1024 | 짧은 털 천(가장자리 빛 쉘), 수놓은 코와 눈 | 엎드려 자는 자세가 휴식을 말한다. 이 앱에만 있는 동물 | 없음 |
| `desk_newt` | 잎우산 도롱뇽 | 62×104×52 | desk shelf sill | mint peach mustard | 1400 | 512 | 유약 바른 작은 도자기 인형. 우산은 연잎 | 모으고 싶은 작은 피규어. 비 오는 날 우산에 물방울이 맺힌다 | weather |
| `desk_headphones` | 헤드폰 거치대 | 150×268×120 | desk shelf | walnut birch | 1500 | 1024 | 휜 나무와 무광 헤드폰, 쿠션의 바느질 | 음악을 켜면 헤드폰의 작은 불이 켜진다. 음악과 방을 잇는다 | music |
| `desk_mat` | 데스크 매트 | 720×2×330 | desk | moss ink sand plum sky | 60 | 1024 | 펠트. 잘린 단면이 한 톤 밝다 | 깔면 흩어진 물건이 한 덩어리로 묶인다 | mat |
| `desk_frame` | 사진 액자 | 138×186×60 | desk shelf sill | walnut birch brass | 300 | 512 | 나무 테와 유리, 받침대 | 내 사진을 넣는다(이 컴퓨터에만 남는다). 넣지 않으면 직접 그린 풍경 | picture |
| `desk_snack` | 간식 접시 | 182×56×182 | desk | sky milk brick | 1500 | 1024 | 넓은 유약 접시. 과자는 부스러기까지 | 셋 중에 고른다(버터 쿠키, 귤, 약과). 쉬는 시간의 말거리 | choices |
| `desk_riser` | 책상 선반 | 560×118×200 | desk | walnut birch ink | 400 | 1024 | 얇은 합판과 휜 철판 다리 | 좁은 책상에 한 층을 더한다. 위와 아래에 놓을 수 있다 | surface |
| `desk_board` | 세우는 펠트 보드 | 440×330×90 | desk shelf | moss sand navy | 900 | 1024 | 두꺼운 펠트와 나무 발. 핀, 쪽지, 끈 | 벽이 보이지 않는 기본 구도에서 벽 노릇을 한다. 그림 한 장을 넣을 수 있다 | picture |

### 5.2 벽과 창(`wall`)

15가지. LOD0의 합 12,352개, 색 48가지.

| 폴더 | 이름 | 크기(mm) | 놓는 곳 | 색 | 삼각형 | 그림 | 재질과 쓴 자국 | 까닭 | 움직임 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| `wall_poster` | 종이 포스터 | 420×594×4 | wall | navy milk brick moss | 40 | 1024 | 무광 종이, 네 귀의 종이테이프. 살짝 들뜬 아래 끝 | 직접 그린 그림 넷 가운데 고르거나 내 그림을 넣는다 | choices picture |
| `wall_frames` | 액자 세 점 | 720×480×22 | wall | walnut birch ink | 500 | 1024 | 나무 테, 여백지, 유리의 약한 비침 | 크기가 다른 셋이 처음부터 간격이 맞아 있다 | picture |
| `wall_photos` | 사진 줄 | 1000×250×20 | wall bar | brass sand ink | 700 | 1024 | 삼끈과 나무 집게, 인화지 여섯 장 | 함께한 날이 늘면 내 사진과 함께 채운다. 창 가로대에도 건다 | picture sway |
| `wall_pennants` | 천 깃발 줄 | 1800×220×12 | wall rail bar | brick milk moss sky | 500 | 1024 | 올이 보이는 광목, 접어 박은 가장자리 | 넓은 벽과 창을 가볍게 잇는다. 창밖을 가리지 않는다 | sway |
| `wall_banner` | 천 걸개 | 2200×600×14 | wall | brick moss navy sand | 700 | 1024 | 굵은 면에 천 조각을 덧댄 무늬. 위아래의 나무 봉 | 칠판 위의 가장 큰 흰 벽을 색으로 채우는 하나뿐인 물건 | sway |
| `wall_bulbs` | 알전구 줄 | 2000×440×40 | wall rail bar | brass ink milk | 1500 | 512 | 유리 전구와 꼰 전선. 필라멘트는 빛나는 선 하나 | 밤 화면을 가장 크게 바꾼다. 곧게 걸거나 늘어뜨린다 | light states |
| `wall_cork` | 코르크 게시판 | 800×540×26 | wall | walnut birch | 900 | 1024 | 코르크 알갱이, 나무 테, 핀과 쪽지, 표 두 장 | 비어 있는 쪽지 세 장에 직접 한 줄씩 적는다 | note picture |
| `wall_clock` | 벽시계 | 300×300×46 | wall | moss milk walnut | 700 | 512 | 법랑 판, 볼록 유리, 돋은 눈금 | 뒷벽과 서쪽 벽에는 시계가 없다. 초침은 흐르듯 간다 | clock |
| `wall_shelf` | 벽 선반 | 600×36×180 | wall | walnut birch | 300 | 1024 | 두꺼운 원목과 놋쇠 까치발 | 벽에 작은 물건을 올릴 자리를 만든다 | surface |
| `wall_curtain` | 커튼 한 폭 | 1000×1480×90 | rail | mint milk sand plum | 2400 | 1024 | 색마다 천이 다르다(5.5장). 주름은 실제 모양 | 창의 테두리를 부드럽게 한다. 묶기, 반쯤, 치기 | states sway |
| `wall_shade` | 접는 천 가리개 | 980×420×50 | rail | sky milk moss brick | 500 | 1024 | 접힌 단이 겹친 두꺼운 면. 줄과 나무 추 | 커튼보다 가볍고, 밝은 낮에 위쪽만 가린다 | states |
| `wall_ivy` | 매단 덩굴 화분 | 280×900×280 | rail bar ceiling | brick milk ink | 2500 | 1024 | 마 끈 매듭(0.34)과 토분, 잎은 두께 있는 카드. 줄기 길이가 저마다 다르다 | 기본 구도의 위쪽 빈 유리를 채운다. 밖이 보이게 성기게 늘어진다 | sway |
| `wall_chime` | 유리 풍경 | 92×330×92 | rail bar ceiling | sky mint peach | 600 | 512 | 손으로 분 얇은 유리, 종이 꼬리표 | 하린이 창을 열거나 바람이 불면 한 번 울린다. 집중 중에는 울리지 않는다 | sound sway |
| `wall_prism` | 햇빛 조각 모빌 | 150×420×60 | rail bar ceiling | brass ink | 500 | 512 | 색유리 조각과 가는 놋쇠 테 | 해가 드는 시간에만 바닥과 책상에 색 조각이 떨어진다 | light sway |
| `wall_decal` | 창문 스티커 | 420×300×1 | glass | sky milk peach mustard | 12 | 1024 | 반투명 비닐. 안쪽에서 보면 빛이 비친다 | 네 벌(잎사귀, 구름, 물결, 눈송이). 창밖을 가리지 않는다 | choices |

### 5.3 바닥과 천(`floor`)

15가지. LOD0의 합 22,300개, 색 50가지.

| 폴더 | 이름 | 크기(mm) | 놓는 곳 | 색 | 삼각형 | 그림 | 재질과 쓴 자국 | 까닭 | 움직임 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| `floor_rug_round` | 둥근 러그 | 1400×14×1400 | rug | moss milk navy brick | 400 | 1024 | 짧은 털과 꼰 테두리. 가까우면 털 카드가 선다 | 회색 바닥 타일의 넓이를 줄이고 발밑을 따뜻하게 한다 | rug |
| `floor_rug_long` | 긴 러그 | 700×8×2400 | rug | brick navy moss sand | 200 | 1024 | 납작하게 짠 천과 술. 무늬는 직접 그린 셋 | 의자 뒤 길에 꼭 맞는 폭. 사람이 그대로 지나간다 | rug choices |
| `floor_lamp` | 장스탠드 | 380×1580×380 | floor | mustard milk moss ink | 1200 | 1024 | 주름 잡은 종이갓, 나무 다리 | 하린 책상 곁에 서서 옆얼굴과 책상에 따뜻한 빛을 준다 | light |
| `floor_figtree` | 떡갈잎고무나무 | 460×1500×460 | floor | brick milk ink | 2500 | 1024 | 큰 잎 스무 장 안팎. 잎맥은 노말맵 | 방에서 가장 큰 초록. 빈 모서리 하나를 혼자 맡는다 | sway |
| `floor_monstera` | 몬스테라 | 640×820×640 | floor | sky sand moss | 2500 | 1024 | 갈라진 잎, 지지대, 넓은 화분 | 무릎 높이의 초록. 칠판을 가리지 않는다 | sway |
| `floor_beanbag` | 빈백 | 820×780×860 | floor | moss sand sky brick | 1200 | 1024 | 두꺼운 옥스퍼드 천. 앉은 자국이 남은 모양 | 회의실 같은 방에 풀어진 덩어리 하나를 넣는다 | 없음 |
| `floor_sidetable` | 협탁 | 400×520×400 | floor | walnut birch ink | 600 | 1024 | 둥근 상판과 세 다리 | 바닥 물건 곁에 컵 하나 놓을 자리를 만든다 | surface |
| `floor_bookcase` | 낮은 책장 | 800×860×300 | floor | walnut birch milk | 2400 | 1024 | 합판 상자, 책과 상자, 비스듬히 기댄 책 한 권 | 위에 물건을 놓는다. 벽 아래의 빈 띠를 채운다 | surface |
| `floor_coatrack` | 옷걸이 | 440×1660×440 | floor | walnut birch ink | 2000 | 1024 | 둥근 나무 봉, 놋쇠 못. 목도리와 천 가방 | 벽 옆의 가는 세로선. 겨울에는 외투가 걸린다 | choices |
| `floor_basket` | 담요 바구니 | 380×360×380 | floor | walnut sand | 1500 | 1024 | 굵게 짠 등나무와 접힌 담요 | 책상 아래와 빈백 옆의 빈 곳 | 없음 |
| `floor_record` | 레코드 스탠드 | 520×780×420 | floor | walnut birch ink | 2500 | 1024 | 원목 장과 턴테이블, 아래칸의 판 다섯 장(직접 그린 표지) | 음악이 나오면 판이 돈다. 쉬는 시간에 누르면 다음 곡 | music |
| `floor_heater` | 작은 전기 난로 | 350×430×210 | floor | brick milk ink | 1200 | 1024 | 법랑 몸통, 금속 살, 붉게 달아오르는 관 | 겨울 저녁 발밑의 붉은 빛 | light |
| `floor_fan` | 선풍기 | 360×880×340 | floor | mint milk sky | 2200 | 1024 | 얇은 살 덮개와 반투명 날개 | 여름의 표시. 커튼, 덩굴, 종이가 바람을 받는다 | spin |
| `floor_cushion` | 의자 방석 | 400×35×400 | seat | moss mustard plum sky | 400 | 1024 | 누빈 면과 묶는 끈 | 하린 의자에도 놓는다. 앉은 자리의 색 하나 | slot |
| `floor_throw` | 의자 담요 | 470×440×130 | seat | brick milk navy moss | 1500 | 1024 | 성긴 뜨개, 술, 등받이에서 접힌 두께 | 등받이를 덮어 딱딱한 플라스틱 의자를 가린다 | slot |

**커튼의 천.** 색마다 천이 다르다. 같은 천에 색만 바꾼 것으로 보이면 안 된다.

| 색 | 천 | 어떻게 보이나 |
| --- | --- | --- |
| `sand` | 왁스 면 | 뻣뻣하고 각진 주름. 접힌 자리에 밝은 금이 간다 |
| `mint` | 거즈 | 두 겹의 얇은 천. 낮의 빛이 비치고 창틀이 어렴풋이 보인다 |
| `plum` | 골덴 | 세로 골. 묵직해서 주름이 크고 적다. 빛이 새지 않는다 |
| `milk` | 리넨 | 굵은 올과 잔구김. 가장자리만 빛난다 |

### 5.4 만드는 차례

기본 구도에 보이는 것부터 만들고, 앞의 것이 심사를 지나야 다음으로 간다.

1. 스탠드, 머그, 펠트 보드, 책 세 권, 고사리, 꽃 / 덩굴, 알전구, 커튼, 천 걸개 / 담요, 러그 둘, 장스탠드. 조합 셋의 뼈대다.
2. 나머지 등과 시계, 오소리와 도롱뇽 / 액자, 선반, 모빌, 풍경 / 레코드, 빈백, 난로, 몬스테라.
3. 남은 것.

4점을 받지 못한 물건은 목록에서 빼고 이 표에 "뺌"과 까닭을 적는다. 수를 채우려고 올리지 않는다.

## 6. 머리: 장신구와 모양

### 6.1 자리

머리뼈(`Head`)에서 잰 거리(m)다. +X는 그 사람의 왼쪽, +Z는 앞이다. 머리카락의 겉면에 선을 쏘아 쟀다.

| 자리 | 뜻 | 쏘는 방향(방위, 높이) | 하린(`hair.bob`) | 차도연 | 기본 구도에서 |
| --- | --- | --- | --- | --- | --- |
| `right` | 오른쪽 앞머리 옆 | −62°, 34° | (−0.079, 0.150, 0.042) | (−0.090, 0.159, 0.048) | **보인다** |
| `left` | 왼쪽 앞머리 옆 | 62°, 34° | (0.079, 0.150, 0.042) | (0.091, 0.159, 0.048) | 안 보인다 |
| `back` | 뒤통수 가운데 | 180°, −4° | (0.000, 0.081, −0.123) | (0.000, 0.082, −0.119) | 거의 안 보인다 |
| `crown` | 정수리 | 0°, 86° | (0.000, 0.204, 0.008) | (0.000, 0.216, 0.009) | 보인다 |

- **처음 다는 자리는 `right`다.** 기본 구도의 카메라는 하린의 오른쪽에 있다. 왼쪽에 단 핀은 사용자가 보지 못한다. 구도에 표시를 붙여 확인했다.
- 재는 법: 머리뼈에서 위로 0.09 올린 점을 가운데로 하고, 0.4m 밖에서 안으로 쏜다. 겉면의 방향은 둘레 다섯 점의 평균을 쓴다(머리카락 가닥 하나의 방향은 들쭉날쭉하다).
- 장신구의 원점은 닿는 면, 앞(+Z)은 머리 바깥, 긴 쪽은 +X다. 핀은 가닥을 가로질러 앞쪽 아래로 35도 기운다. 겉면에서 1~3mm 파묻어 떠 보이지 않게 한다.
- 머리 모양과 인물마다 다르므로 `anchors.json`에 적는다: `{ "slots": { "right": { "bone": "Head", "at": [], "out": [], "along": [] } } }`. 묶은 머리의 `back`은 묶은 자리의 뼈다.
- 핀은 머리뼈에 그대로 붙는다. 리본의 끝과 구슬만 흔들린다(사슬 하나에 뼈 셋, 갈라지지 않게). 고개를 돌리는 것 다음에 흔들림을 셈한다.

### 6.2 머리 장신구 14

`kind: "accessory"`, 폴더 `godot/assets/outfits/<이름>/`. 삼각형은 LOD0의 위 끝이고 로블록스 기준(4천)보다 훨씬 작다. 그림은 512.

| id | 이름 | 처음 자리 | 달 수 있는 자리 | 양쪽(`pair`) | 크기(mm) | 삼각형 | 색 | 재질 | 까닭 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| `accessory.hair-pin-plain` | 민무늬 똑딱핀 | `right` | `right` `left` | 예 | 58×30×6 | 300 | brick mustard navy milk ink | 도장한 금속. 가장자리에 금속이 비친다 | 핀 둘이 나란히 붙은 물건 하나다. 가장 가벼운 시작 |
| `accessory.hair-pin-pearl` | 작은 구슬 실핀 | `right` | `right` `left` | 아니요 | 62×10×8 | 450 | brass ink | 놋쇠 줄과 크기가 다른 유리 구슬 다섯 | 검은 머리에서도 빛이 걸린다 |
| `accessory.hair-barrette-wave` | 물결 머리핀 | `right` | `right` `left` | 아니요 | 72×20×12 | 500 | mint plum brick sand | 속이 비치는 아세테이트의 층무늬 | 옆머리를 넘긴 모양을 잡아 준다 |
| `accessory.hair-barrette-velvet` | 벨벳 리본 핀 | `back` | `back` | 아니요 | 96×42×20 | 700 | plum navy moss ink | 짧은 털이 빛을 먹는 벨벳, 가운데 매듭 | 반묶음의 매듭을 가린다 |
| `accessory.hair-claw-mini` | 작은 집게핀 | `right` | `right` `left` `back` | 예 | 34×28×30 | 900 | brick mint mustard milk | 두꺼운 플라스틱, 살 여섯과 용수철 | 반묶음과 옆머리에 모두 쓴다 |
| `accessory.hair-claw-large` | 큰 집게핀 | `back` | `back` | 아니요 | 104×56×50 | 1400 | walnut ink sand | 호박빛 얼룩무늬 아세테이트 | 당고머리와 함께할 때 가장 좋다 |
| `accessory.hair-ribbon-satin` | 가는 새틴 리본 | `right` | `right` `left` `back` | 예 | 90×75×20 | 800 | navy brick milk moss | 폭 9mm 새틴, 접힌 자리의 빛. 두 끝이 흔들린다 | 움직임이 보이는 유일한 옆머리 장식 |
| `accessory.hair-ribbon-wide` | 넓은 천 리본 | `back` | `back` | 아니요 | 158×116×34 | 1200 | sky brick sand navy | 잔체크 면, 접힌 두께와 바느질 | 뒷모습의 주인공. 묶은 머리와 함께 |
| `accessory.hair-scrunchie` | 곱창 머리끈 | `back` | `back` | 아니요 | 76×76×36 | 900 | plum moss peach ink | 주름 잡힌 벨벳. 주름은 진짜 모양 | 묶은 머리에만 단다(`needs: "tied"`) |
| `accessory.hair-comb-flower` | 잔꽃 머리빗 | `crown` | `crown` `back` | 아니요 | 112×34×30 | 1400 | milk sky peach | 놋쇠 빗과 천으로 만든 들꽃 아홉 송이 | 정수리의 반원. 나들이 옷과 함께 |
| `accessory.hair-season-blossom` | 벚꽃 가지 실핀 | `right` | `right` `left` `crown` | 아니요 | 70×26×18 | 1000 | peach milk | 얇은 천 꽃잎 다섯 송이와 봉오리 | 봄 |
| `accessory.hair-season-bead` | 유리구슬 핀 | `right` | `right` `left` | 아니요 | 58×16×14 | 600 | sky mint mustard | 기포가 든 유리 세 알 | 여름. 창가에서 색이 비친다 |
| `accessory.hair-season-maple` | 단풍잎 핀 | `right` | `right` `left` | 아니요 | 52×44×8 | 700 | brick mustard moss | 잎맥을 새긴 에나멜, 말린 잎끝 | 가을 |
| `accessory.hair-season-camellia` | 동백 핀 | `right` | `right` `back` | 아니요 | 58×54×26 | 1200 | brick milk | 도톰한 펠트 꽃잎과 노란 수술 | 겨울. 한복과 외투에도 어울린다 |

**자리를 고르는 법.** 마켓의 자세히 보기에서 미리보기 아래에 "자리" 단추가 나온다. `accessory_provider`의 `controls()`가 만든다.

| 단추 | 무엇 |
| --- | --- |
| 오른쪽 | `right`. 표의 "처음 자리"가 대개 이것이다. **기본 구도에서 보이는 쪽**이라 "앉았을 때 보입니다"라는 작은 글을 붙인다 |
| 왼쪽 | `left` |
| 양쪽 | `right`와 `left`에 같은 것을 하나씩. "양쪽"이 "예"인 셋에만 나온다 |
| 뒤 | `back` |
| 정수리 | `crown` |

- **단추는 물건과 지금 머리가 모두 허락하는 자리만 나온다.** 자리가 하나면 단추 줄이 없다. 하나도 없으면 "달기"가 꺼지고 "지금 머리에는 달 자리가 없습니다."를 보여 준다. 곱창 머리끈(`needs: "tied"`)은 "묶은 머리에만 답니다."
- 처음에는 표의 "처음 자리"가 골라져 있다. 머리가 그 자리를 허락하지 않으면 물건의 `slots`에서 다음 것.
- 고르면 미리보기의 카메라가 그쪽으로 0.3초에 돈다. 그 자리에 다른 것이 달려 있으면 단추에 점을 찍고 "지금 '작은 구슬 실핀'이 있습니다. 달면 바뀝니다."라고 말한다.
- "달기"를 누르면 마켓이 `use_data()`의 `{ slot, variant }`를 `market.use`에 실어 보낸다. `slot`은 `right`, `left`, `both`, `back`, `crown` 가운데 하나다.
- 이미 달고 있는 물건의 자리나 색을 바꾸면 **바로** 옮긴다. `accessory_provider`가 `join()`으로 받은 옷장의 통로로 `wardrobe.accessory { id, slot, variant }`를 보내고 옷장이 듣는다. 미리보기가 받은 통로로 보내면 옷장에 닿지 않는다(3.5장). 새 소식이고, 듣는 쪽은 `outfit-accessories`가 만든다. "떼기"를 눌렀다 다시 달지 않아도 된다.
- 같은 자리의 앞 것은 떼어진다. "양쪽"은 두 자리를 다 비우고 단다. 양쪽으로 단 뒤 왼쪽에 다른 것을 달면 오른쪽 것은 남는다.

**"양쪽"과 묶음은 다른 말이다.** `pair: true`는 같은 물건을 좌우에 하나씩 달 수 있다는 뜻이다. 민무늬 똑딱핀은 핀 둘이 나란히 붙은 모양이지만 물건은 하나이고, 양쪽에 달면 핀이 넷이 된다. 그래서 이름에 "한 쌍"을 쓰지 않는다.

계절은 꼬리표일 뿐이고 언제나 달 수 있다. 안경, 머리띠, 모자는 `outfit-accessories`가 만든다.

### 6.3 머리 모양 5

`kind: "hair"`, 폴더 `godot/assets/hair/<이름>/`에 `<이름>.glb`, `hair.json`(뼈, 사슬, 자리, 모자 눌림), `item.json`. 지금의 단발은 `hair.bob`이고 `builtin: "bob"`으로 올린다.

| id | 이름 | 윤곽 | 길이 | 묶음 | 장신구 자리 | 모자 | 사슬 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `hair.low-tail` | 낮게 묶은 머리 | 귀 앞 두 가닥, 목덜미에서 묶어 등 가운데까지. 뒤가 가늘다 | medium | 예 | right left back crown | flat | 꼬리 3, 옆 2 |
| `hair.long-straight` | 긴 생머리 | 어깨뼈 아래까지 곧은 면. 앞머리는 눈썹 위에서 가볍게 갈라진다 | long | 아니요 | right left back crown | flat | 뒤 5, 옆 4 |
| `hair.half-up` | 반묶음 | 위쪽 절반만 뒤로 모으고 아래는 어깨에 닿는다. 옆선이 둘로 나뉜다 | medium | 예 | right left back crown | none | 뒤 4, 옆 2, 묶음 1 |
| `hair.loose-bun` | 느슨한 당고머리 | 낮고 조금 비뚠 번. 목덜미와 귀 옆의 잔머리. 목선이 다 보인다 | short | 예 | right left back | none | 잔머리 4 |
| `hair.soft-wave` | 부드러운 웨이브 | 쇄골 아래에서 바깥으로 두 번 굽는다. 다섯 가운데 가장 넓다 | medium | 아니요 | right left back crown | flat | 뒤 4, 옆 4 |

- LOD0 16,000개, LOD1 6,000개까지. 뼈 사슬은 9개까지, 사슬마다 뼈 4개까지. 그림은 가닥 무늬 1024 한 장을 다섯이 함께 쓴다.
- **머리 덩어리가 아니라 가닥의 층으로 짓는다.** 바탕, 겉 가닥, 잔머리의 세 층이다. "옆으로 묶은 덩어리"라는 지적이 있었다(FEEDBACK). 차도연의 머리를 지은 `tools/blender/cast/lib/hair.py`에서 시작한다.
- 앞머리와 얼굴 옆 가닥이 눈을 가리지 않는다. 고개를 숙이고 엎드린 자세에서 어깨와 책상을 뚫지 않는다.
- 하린 모델의 머리 메시를 고쳐 쓰지 않고 새로 짓는다. 하린 모델의 판매 조건은 아직 확인되지 않았다(요청 43).
- 처음에는 하린만 맞춘다. 다른 인물은 `fits`에 더하면서 하나씩 확인한다.

**색 8.** 다섯 모양이 같은 id를 쓴다. 모양을 바꾸어도 색이 남는다. 뿌리, 가운데, 끝의 세 색으로 물들인다.

| id | 이름 | 뿌리 | 가운데 | 끝 | 갈래 |
| --- | --- | --- | --- | --- | --- |
| `auburn` | 적갈색(지금 하린) | `#4a2226` | `#8d4a45` | `#c98a7a` | 자연 |
| `black` | 흑발 | `#17181f` | `#2a2d38` | `#4a5061` | 자연 |
| `choco` | 초콜릿 | `#2e1f1b` | `#573a30` | `#8a6250` | 자연 |
| `milktea` | 밀크티 | `#5b4537` | `#a98468` | `#d9bfa0` | 자연 |
| `ash` | 잿빛 | `#3c3f45` | `#7d828a` | `#b9bcc2` | 자연 |
| `rose` | 장미 | `#4b2733` | `#a65f73` | `#dba3ae` | 재미 |
| `deepsea` | 깊은 바다 | `#17233a` | `#2f5178` | `#6f9cc0` | 재미 |
| `lavender` | 라벤더 | `#3d3450` | `#7f71a3` | `#bdb2d6` | 재미 |

눈썹은 머리색의 가운데 색을 40%만 따라간다. 옷과 겹쳐 보이지 않는지 `cardigan`과 새 옷 두 벌에서 본다.

### 6.4 저장

옷장의 저장을 사람마다 나눈다. 앞의 판은 하린의 것으로 옮긴다. `hair-pins`가 맡는다(8.4장의 다).

```json
{ "version": 2, "people": { "harin": {
  "entry": { "id": "outfit.wear-a-oxford-vest", "folder": "res://assets/outfits/wear_a_oxford_vest", "payload": {}, "variant": "navy" },
  "garments": [], "variants": {},
  "hair": { "id": "hair.low-tail", "folder": "res://assets/hair/low_tail", "variant": "auburn" },
  "accessories": {
    "right": { "id": "accessory.hair-pin-plain", "folder": "res://assets/outfits/hair_pin_plain", "variant": "brick" },
    "left": { "id": "accessory.hair-pin-plain", "folder": "res://assets/outfits/hair_pin_plain", "variant": "brick" },
    "back": { "id": "accessory.hair-scrunchie", "folder": "res://assets/outfits/hair_scrunchie", "variant": "plum" }
  }
} } }
```

`entry.payload`에는 그 옷의 `payload`가 그대로 들어간다(위에서는 비웠다). 자리마다 한 줄이다. 양쪽에 단 것은 `right`와 `left`에 같은 id로 두 줄을 적는다. 마켓의 "쓰는 것"에는 id 하나로만 나온다.

| 앞의 판(1) | 둘째 판 |
| --- | --- |
| 맨 위의 `entry`, `garments`, `variants`, `accessories` | `people.harin` 안의 같은 이름. 맨 위에서는 지운다 |
| `entry`에 `variant`가 없음 | 넣지 않는다. 없으면 첫 색이다 |
| 모르는 이름의 칸 | 있던 자리에 그대로 둔다 |
| `version`이 없거나 1 | 2. 이미 2이면 손대지 않는다 |

## 7. 새 인물 5

하린까지 여섯이다. 모두 지어낸 어른이고, 마켓의 id는 `character.` 뒤에 `_`를 `-`로 바꾼 것이다.

| id | 맡은 일 | 이름 | 나이, 키 | 역할 | 윤곽(허리 위) | 머리 | 색(값은 7.2장) | 분위기 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| (지금) `harin` | | 서하린 | 22, 160 | 문예창작 대학원 준비 | 둥근 단발, 작은 어깨, 늘어진 카디건 | 적갈색 단발 | 흰색, 청록, 적갈 | 장난과 다정함 |
| `cha_doyeon` | `char-base` | 차도연 | 29, 165 | 박사과정 조교 | 긴 재킷의 곧은 세로선, 안경, 앞으로 넘긴 낮은 꼬리 | 남빛 검정, 옆으로 낮게 묶음 | 낙타색, 남색 | 마른 농담, 낮은 목소리 |
| `kudo_miharu` | `char-miharu` | 구도 미하루 | 23, 159 | 옆방 통계 4학년 | 큰 후드로 넓은 위, 가는 다리. 역삼각형 | 높이 묶은 짧은 꼬리, 끝이 밝은 밤색 | 겨자, 청바지 | 들썩임, 밝고 빠름 |
| `im_gaon` | `char-gaon` | 임가온 | 24, 168 | 매점에서 일하는 사진과 석사 | 처진 어깨, 목에 건 카메라, 앞치마의 사다리꼴 | 턱에 닿는 층진 울프컷, 한쪽 눈썹을 덮음 | 이끼, 먹색, 바랜 흰색 | 졸린 다정함 |
| `baek_ideun` | `char-new-a` | 백이든 | 27, 174 | 금속공예 석사, 작업실에서 사는 사람 | 가장 길고 곧다. 드러난 목과 귀, 넓은 깃의 작업 재킷 | 귀가 다 보이는 잿빛 짧은 머리 | 벽돌, 숯, 놋쇠 | 말수가 적고 손이 먼저 간다 |
| `moon_ijae` | `char-new-b` | 문이재 | 28, 178 | 도서관 밤 근무를 하는 번역가 지망생 | 가장 넓은 어깨, 곱슬머리의 둥근 덩어리, 긴 카디건 | 이마를 반쯤 덮는 구리빛 갈색 곱슬 | 소나무색, 귀리색 | 느리고 따뜻함 |

`char_new_a`의 폴더와 id는 `baek_ideun`, `char_new_b`는 `moon_ijae`다. 이름은 2026-12-23에 찾아보아 널리 알려진 같은 이름의 사람이나 작품 속 인물이 나오지 않은 것으로 골랐다.

### 7.1 여섯이 달라 보이게

- 앉은 모습의 검은 그림자 여섯 장을 한 줄에 놓고 누구인지 이름을 맞힌다. 심사자가 여섯을 모두 맞혀야 한다. 머리 모양을 지워도 넷은 맞혀야 한다.
- 피부의 밝기와 붉은 기를 셋으로 나눈다: 밝은 복숭앗빛(하린, 미하루), 중간(도연, 가온, 이재), 햇볕에 탄 황갈색(이든).
- 눈의 모양: 둥근(하린), 좁고 올라간(도연), 크고 끝이 올라간(미하루), 반쯤 감긴(가온), 길고 눈꺼풀이 곧은(이든), 둥글고 처진(이재).
- 가장 센 대비는 가슴 높이(깃, 카메라, 앞치마 끈)에 둔다. 신발은 어둡다.
- 같은 몸짓을 다 함께 쓰지 않는다. 사람마다 자기 자세 하나와 `motion`의 빠르기가 다르다.

### 7.2 한 사람씩

**색.** 한 사람의 피부, 머리, 눈은 두 옷 색에서 같다. 옷은 옷장과 같은 방식으로 물들인다: 옷의 `_tint` 그림이 R, G, B 자리를 나누고, `variants`의 `tints`가 그 차례의 세 색이다. `swatch`는 R의 색이다. 값은 낮 두 시의 흩어진 빛에서 보일 색(sRGB)이다. "같음"은 두 색에서 그대로 쓴다.

| id | 이름 | 피부: 밝은 곳, 그늘, 붉은 기 | 머리: 뿌리, 가운데, 끝 | 눈: 바깥, 안쪽 | 첫째 색 | 둘째 색 |
| --- | --- | --- | --- | --- | --- | --- |
| `cha_doyeon` | 차도연 | `#f1d6c4` `#d8ab95` `#dc968a` | `#1b2030` `#2c3650` `#44567a` | `#4b6a63` `#86a998` | `camel` 낙타 | `navy` 남색 |
| `kudo_miharu` | 구도 미하루 | `#fbe3d4` `#eab9a4` `#ee9c92` | `#4a2c1e` `#7a4a30` `#d39a62` | `#6b3a1f` `#d98a3d` | `mustard` 겨자 | `mint` 박하 |
| `im_gaon` | 임가온 | `#ecd0ba` `#cfa388` `#d58f7f` | `#211d1f` `#3b3435` `#6a5c58` | `#4a5a50` `#8fa190` | `moss` 이끼 | `navy` 남색 |
| `baek_ideun` | 백이든 | `#cf9f7c` `#a87453` `#c27a62` | `#43454a` `#7b7f86` `#b4b6ba` | `#8a5a24` `#d9b066` | `brick` 벽돌 | `charcoal` 숯 |
| `moon_ijae` | 문이재 | `#eccfb8` `#cda084` `#d38d7a` | `#3f2218` `#7d472d` `#b9764a` | `#2c4654` `#7c9db0` | `pine` 소나무 | `oat` 귀리 |

- 머리의 세 색은 6.3장의 색 8과 같은 방식이다. 눈썹은 머리의 가운데 색을 40%만 따라간다.
- 그늘은 셰이더의 그늘색(`shade`)에 넣는다. 피부 그림에 그늘을 그려 넣지 않는다.
- 도연의 지금 `item.json`은 바탕 그림에 색을 곱하는 값(`camel`, `navy`, `olive`)을 쓴다. `char-base`가 바탕을 회색으로 바꾸고 이 표의 색으로 옮긴다. `olive`는 셋째 색으로 남겨도 된다.

| 이름 | 옷 | R / G / B가 칠하는 곳 | 첫째 색 | 둘째 색 |
| --- | --- | --- | --- | --- |
| 차도연 | 목폴라 | 천 / 골 사이 / 목 안쪽 | `#efe6d8` `#d9cbb6` `#efe6d8` | `#dfe3e6` `#c3c9d0` `#dfe3e6` |
| 차도연 | 긴 재킷 | 모직 / 안감 / 단추 | `#a98c6d` `#5d4a3c` `#3a2b22` | `#34435f` `#232c40` `#c4a163` |
| 차도연 | 슬랙스 | 천 / 주머니 안 / 고리 | `#3d3f49` `#2b2d35` `#b9bcc2` | `#a2968a` `#857a6f` `#b9bcc2` |
| 차도연 | 로퍼 | 가죽 / 밑창 / 띠 | `#4a2f26` `#2a1a15` `#6a4836` | 같음 |
| 구도 미하루 | 큰 후드 | 기모 / 골지 / 끈 | `#d3a243` `#b98a34` `#f1eadc` | `#9fcabb` `#84b1a1` `#f1eadc` |
| 구도 미하루 | 일자 바지 | 천 / 접은 단 / 박음질 | `#5f7896` `#8ea5bd` `#c99a5b` | `#80848c` `#656972` `#dfe3e6` |
| 구도 미하루 | 운동화 | 천 / 고무 / 끈 | `#f0ece3` `#d9d2c4` `#d3a243` | `#f0ece3` `#d9d2c4` `#7fb0a0` |
| 구도 미하루 | 손목 보호대 | 천 / 골 / 라벨 | `#3d4a66` `#2e384f` `#f1eadc` | 같음 |
| 임가온 | 긴팔 티 | 천 / 줄 / 목둘레 | `#e9e4d8` `#e9e4d8` `#d6cfbf` | `#efe9dc` `#5a6b86` `#dcd4c3` |
| 임가온 | 매점 앞치마 | 캔버스 / 덧댄 단 / 고리 | `#6f7d57` `#566244` `#c4a163` | `#3a4a6c` `#2b3852` `#c4a163` |
| 임가온 | 통바지 | 천 / 주머니 안 / 박음질 | `#3b3d45` `#2b2d34` `#565963` | `#a3937a` `#87795f` `#c9bda4` |
| 임가온 | 필름 카메라 | 몸통 / 금속 / 끈 | `#2b2c31` `#b9bcc2` `#8a5f45` | 같음 |
| 백이든 | 작업 재킷 | 캔버스 / 안감 / 단추 | `#a8583f` `#7e3f2d` `#c4a163` | `#45474e` `#33353b` `#c4a163` |
| 백이든 | 목 넓은 티 | 천 / 골지 / 박음질 | `#3e4046` `#2f3136` `#56585f` | `#e8dfcf` `#cfc3ac` `#f3ecdf` |
| 백이든 | 목수 바지 | 천 / 무릎 덧단 / 박음질 | `#6a5f52` `#574d42` `#c4a163` | `#b3966a` `#997e55` `#e8dfcf` |
| 백이든 | 작업화 | 가죽 / 밑창 / 끈 | `#5c3b2a` `#2a1c16` `#c4a163` | 같음 |
| 문이재 | 긴 카디건 | 뜨개 / 골지 / 단추 | `#3f5f52` `#2f4a40` `#8a5f45` | `#d3c09c` `#b8a47f` `#8a5f45` |
| 문이재 | 셔츠 | 천 / 깃 안쪽 / 단추 | `#ddceb2` `#c6b492` `#efe6d8` | `#3c4d70` `#2d3b57` `#d9d0bf` |
| 문이재 | 면바지 | 천 / 주머니 안 / 박음질 | `#5b5148` `#48403a` `#75695e` | 같음 |
| 문이재 | 스웨이드 구두 | 스웨이드 / 밑창 / 끈 | `#7b5a41` `#4a3527` `#5b4130` | 같음 |

"만들기"의 숫자는 `tools/blender/cast/lib/warp.py`에 넣을 출발점이다. **도연 말고는 아직 지어 보지 않았다.** 지은 뒤에 7.1장으로 고친다. 가온의 폴더는 지금 `_im_gaon`이라 목록에서 숨어 있다. 모델이 생기면 밑줄을 뗀다.

**차도연** `cha_doyeon`
- 성격: 남의 마감은 다 외우면서 자기 논문은 석 달째 같은 문단에 있다. 고맙다는 말을 들으면 안경부터 올린다.
- 기본 옷: 상아색 목폴라, 낙타색 긴 재킷, 먹색 슬랙스, 로퍼. 둘째 색: 남색 재킷에 회베이지 슬랙스.
- 자기 자세 `stand_doyeon`: 서류철을 한 팔에 안고 다른 손으로 안경다리를 민다. 앉아서는 빨간 펜을 손가락에 끼운다.
- 만들기: 이미 있는 `people/doyeon.py`. `char-base`가 손, 옷 두께, 머리 층을 상점에 올릴 만큼 높인다.

**구도 미하루** `kudo_miharu`
- 성격: 프린터를 핑계로 와서 꼭 한마디 하고 간다. 조용해지면 먼저 말하고, 그 말이 늘 속마음이다.
- 기본 옷: 겨자색 큰 후드, 일자 청바지, 흰 운동화, 손목 보호대. 둘째 색: 박하색 후드에 회색 바지.
- 자기 자세 `sit_miharu`: 의자를 돌려 등받이에 두 팔을 걸고 앉는다. 서서는 라켓 가방 끈을 양손으로 잡는다.
- 만들기: `body(leg=0.99, torso=0.98, arm=1.0, shoulder=1.03, head=1.0)`, `face(eye_h=1.06, eye_w=1.04, eye_tilt=3, cheek=0.05, mouth_w=1.12)`. 눈은 밤색에 주황빛(`#6b3a1f`, `#d98a3d`).

**임가온** `im_gaon`
- 성격: 손님의 저녁 메뉴를 다 안다. 자기가 찍은 사진 이야기가 나오면 물건 이야기로 도망간다.
- 기본 옷: 바랜 흰 긴팔 티, 이끼색 매점 앞치마, 먹색 통바지, 목에 건 필름 카메라(지어낸 모양). 둘째 색: 남색 앞치마에 줄무늬 티.
- 자기 자세 `stand_gaon`: 계산대에 팔꿈치를 대고 카메라를 두 손으로 감싼다. 고개가 조금 기울어 있다.
- 만들기: `body(leg=1.04, torso=1.03, arm=1.03, shoulder=0.99, bust=0.8, head=0.985)`, `face(eye_h=0.72, eye_w=1.05, eye_tilt=-3, long=0.003, brow_up=-0.001)`. 눈은 회녹색(`#4a5a50`, `#8fa190`).

**백이든** `baek_ideun`
- 성격: 삐걱거리는 의자를 보면 인사보다 먼저 뒤집어 본다. 칭찬은 짧게 하고, 다음 날 고친 물건을 말없이 두고 간다.
- 기본 옷: 벽돌색 캔버스 작업 재킷(넓은 깃, 놋쇠 단추), 숯색 목 넓은 티, 통 넓은 목수 바지, 가죽 작업화. 귀에 연필. 둘째 색: 숯색 재킷에 모래색 바지.
- 자기 자세 `stand_ideun`: 한 손은 주머니에, 다른 손으로 작은 쇠붙이를 굴린다. 체중을 한쪽 다리에 싣는다. 앉아서는 두 팔꿈치를 무릎에 얹는다.
- 만들기: `body(leg=1.13, torso=1.04, arm=1.07, shoulder=1.06, bust=0.7, waist=1.03, hip=0.95, head=0.965)`, `face(eye_h=0.76, eye_w=1.06, eye_tilt=1, long=0.007, jaw=0.02, nose=0.0014, mouth_w=1.05, brow_tilt=3)`. 눈은 옅은 호박색(`#8a5a24`, `#d9b066`). 손톱이 짧고 손가락에 반창고 하나.

**문이재** `moon_ijae`
- 성격: 밤 열한 시의 도서관에서 가장 다정하다. 모르는 단어를 만나면 뜻보다 소리를 먼저 좋아한다.
- 기본 옷: 소나무색 긴 카디건, 귀리색 셔츠, 진한 회갈색 면바지, 낡은 스웨이드 구두. 둘째 색: 귀리색 카디건에 남색 셔츠.
- 자기 자세 `sit_ijae`: 책을 가슴 높이에 세워 들고 넘기던 손을 멈춘 채 눈만 든다. 서서는 책 두 권을 한 팔에 안고 고개를 조금 숙인다.
- 만들기: `body(leg=1.12, torso=1.07, arm=1.08, shoulder=1.20, bust=0.25, waist=1.10, hip=0.90, head=0.975)`, `face(eye_h=0.84, eye_w=1.0, eye_tilt=-4, long=0.008, jaw=-0.06, chin=0.0015, nose=0.0018, mouth_w=1.06, brow_up=-0.001)`. 바탕 몸이 여성형이라 목과 손의 두께를 키우는 값(`neck`, `hand`)을 `warp.body`에 더해야 한다. **어깨와 목이 어색하면 억지로 올리지 않고 알린다.**
- 눈은 깊은 청회색(`#2c4654`, `#7c9db0`).
- 안경은 씌우지 않는다. 안경은 도연의 표시다.

### 7.3 함께 지킬 것

- 바탕 몸은 `tools/blender/cast/sources`의 것(VRM Public License 1.0)이다. 얼굴의 비율을 실제 사람이나 다른 작품에 맞추지 않는다.
- 삼각형은 옷까지 LOD0 55,000개, LOD1 22,000개. 그림은 인물마다 VRAM 60MB까지.
- 표정 열 가지, 입 모양 다섯, 눈 깜박임, 앉아 듣기·쓰기·타자·생각, 자기 자세, 기뻐하기를 모두 찍어 본다.
- 하린의 옷은 몸 치수가 달라 그대로 입지 못한다. 처음에는 자기 옷 두 색과 `head`, `face`, 머리 자리의 장신구만 받는다. 옷장에는 까닭을 적는다: "이 옷은 하린의 치수로 만들었습니다."
- 하린 말고 다른 사람을 고르면 옆자리의 사람이 바뀐다. 하린의 기억과 할 일은 지우지 않고 그대로 둔다. 관계와 말투는 사람마다 따로 쌓인다.
- 목소리는 정하지 않는다. 사용자가 듣고 고르기 전까지 글로만 말한다.
- `intro`와 대사는 초안이다. 말맛은 사용자가 고른다.

## 8. 일상복 10벌

하린의 옷이다. 이미 정해진 옷(메이드, 카페 유니폼과 앞치마, 유카타, 생활한복, 졸업 가운, 후드, 트렌치, 비옷, 잠옷, 운동복, 산타)과 `varsity_jacket` 차림은 겹치지 않는다.
한 벌은 옷 여러 개의 묶음이다. **대표 옷**의 `item.json`이 `x-with`로 나머지를 부른다. 폴더는 표의 이름이고 `wear.json`의 `id`와 같다. 마켓의 id는 `outfit.` 뒤에 `_`를 `-`로 바꾼 것이다. **`wear.json`의 `id`에는 `-`를 쓰지 못한다**(`Closet.check()`가 받지 않는다). 그래서 일의 이름은 `wear-a`이지만 폴더는 `wear_a_`로 시작한다.

- 색 단추는 **한 벌을 통째로** 바꾼다. 지금은 대표 옷만 바뀐다. 고치는 일은 8.4장의 가다.
- 나머지 옷도 main의 다섯 벌처럼 저마다 마켓에 올릴 수 있다. 하나만 고르면 그 옷과 그 옷의 `x-with`만 입고, 나머지 자리는 기본 옷이다. 여러 벌을 섞어 입는 화면은 아직 없다.
- 목도리와 가방은 따로 올리지 않는다. 혼자 고르면 입던 한 벌이 벗겨진다.

**자리(`slot`)는 옷장에 이미 있는 것만 쓴다.** `modules/wardrobe/core/closet.gd`의 `SLOTS`는 `top`, `bottom`, `dress`, `outer`, `socks`, `shoes`, `head`, `face`, `neck`, `hands`, `bag`이다. 새 자리를 더하지 않는다.

| 옷 | 자리, 겹 | 까닭과 함께 적을 것 |
| --- | --- | --- |
| 니트 조끼 | `outer` 4 | 이 한 벌에는 다른 겉옷이 없다. 겹 4라 셔츠(2) 위에 온다 |
| 점퍼스커트 | `dress` 4 | `"replaces": ["bottom"]`. 안에 골지 티(`top`)를 입으므로 원래 아래옷만 숨긴다. `x-with`에 바지나 치마를 넣지 않는다 |
| 잔꽃 원피스 | `dress` 3 | `"replaces": ["top", "bottom"]`. 원래 위아래를 모두 숨긴다. `replaces`를 빼면 원래 옷이 밑에 남는다 |
| 목도리 | `neck` 8 | |
| 가방 | `bag` 9 | 겹은 9여야 한다. 겹이 높은 옷이 덮은 칸에서는 낮은 옷의 면이 잘린다. 가방 대신 몸통 메시를 `bag`에 넣고 점퍼 위에 입혀 보니, 겹 0에서는 5,760면 가운데 1,202면만 남았고 9에서는 다 남았다 |

`cover`는 비울 수 없다. 목도리와 가방처럼 살을 가리지 않는 것은 `{ "torso": "0"이 160개 }`로 적는다. 지금 `build.py`는 이런 옷에 빈 표를 낸다. 고치는 곳은 8.4장의 가에 있다.

**가방은 앉으면 책상 옆 고리에 걸린다.** 고리는 이미 있다(`assets/desk/layout.json`의 `harin_bag_hook`). 끈이 얹히는 곳은 방 좌표 (0.107, 0.691, −0.620)이다. 서 있을 때만 어깨에 멘다. 만드는 일은 8.4장의 나다.

| # | 한 벌 | 때 | 윤곽 | 색(바탕 / 받침 / 강조) | 둘째 색 |
| --- | --- | --- | --- | --- | --- |
| 1 | 조끼와 옥스퍼드 | 강의가 있는 날 | 짧고 네모난 조끼, 밑으로 퍼지는 치마 | 귀리 / 하늘 / 밤색 | 남색 조끼에 흰 셔츠 |
| 2 | 럭비 셔츠와 배럴 바지 | 시험 주간 | 넓은 위, 둥글게 부푼 다리 | 남색과 우유 줄 / 모래 / 벽돌 | 이끼와 우유 줄 |
| 3 | 발표하는 날 | 세미나 발표 | 허리에서 끊은 짧은 재킷, 길고 넓은 바지 | 짙은 남색 / 우유 / 놋쇠 | 회갈색 재킷에 먹색 바지 |
| 4 | 비 갠 오후 | 봄가을 산책 | 큰 셔츠 재킷, 발목까지 긴 주름치마 | 바랜 청 / 세이지 / 흰색 | 검은 청에 모래색 치마 |
| 5 | 여름 창가 | 여름 | 바람이 드는 반소매, 무릎 위 반바지 | 박하 줄 / 남색 / 우유 | 복숭아 줄에 흰 반바지 |
| 6 | 가을 도서관 | 늦가을 | 가는 위, A자로 떨어지는 점퍼스커트 | 벽돌 골덴 / 우유 / 먹 | 이끼 골덴에 겨자 |
| 7 | 겨울 등굣길 | 겨울 | 무릎까지 오는 곧은 외투, 두꺼운 목도리 | 감색 / 귀리 / 붉은 체크 | 낙타색 외투에 초록 체크 |
| 8 | 저녁 전시회 | 저녁 약속 | 몸에 붙는 깃 있는 니트, 높은 허리의 긴 바지 | 먹 / 짙은 먹 / 은색 | 자두색 니트에 회색 바지 |
| 9 | 주말 시장 | 초여름 주말 | 짧은 뜨개 카디건, 흔들리는 긴 원피스 | 남색 바탕 잔꽃 / 우유 / 짚 | 우유 바탕 잔꽃에 이끼색 카디건 |
| 10 | 집 앞 산책 | 쉬는 날 | 둥글고 도톰한 위, 발목에서 모이는 바지 | 우유 / 회청 / 겨자. 안에는 먹색 티 | 벽돌색 겉옷에 먹색 바지. 안에는 흰 티 |

### 8.1 옷 하나하나

"있음"은 main에 있는 옷(`assets/outfits`의 `stripe_tee`, `crew_socks`, `court_sneakers`)을 그대로 쓴다. 삼각형은 LOD0의 위 끝이다. 한 벌의 합은 32,000개까지.

| # | 폴더 | 이름 | 자리, 겹 | 삼각형 | 모양과 재질에서 놓치지 말 것 |
| --- | --- | --- | --- | --- | --- |
| 1 | **`wear_a_oxford_vest`** | 케이블 니트 조끼 | outer 4 | 6000 | 꽈배기는 노말맵이 아니라 진짜 높이. 골지 밑단과 진동 둘레 |
| 1 | `wear_a_oxford_shirt` | 옥스퍼드 셔츠 | top 2 | 6000 | 깃 끝 단추, 소매를 두 번 접은 두께, 조끼 밑으로 나온 자락 |
| 1 | `wear_a_wool_skirt` | 모직 A라인 치마 | bottom 2 | 4000 | 무릎 아래까지. 앉으면 허벅지에서 접힌다. 안감 |
| 1 | `wear_a_loafers` | 가죽 로퍼 | shoes 1 | 3500 | 발등의 띠, 굽의 층. 상표 모양 장식 없음 |
| 2 | **`wear_a_rugby_shirt`** | 럭비 셔츠 | top 3 | 6000 | 두꺼운 저지, 흰 깃, 고무 단추. 넓은 가로줄 |
| 2 | `wear_a_barrel_pants` | 배럴 바지 | bottom 2 | 5000 | 바깥으로 둥근 옆선. 접은 밑단 |
| 3 | **`wear_a_short_blazer`** | 짧은 재킷 | outer 6 | 9000 | 깃의 두께와 꺾임, 두 줄 놋쇠 단추, 안감 |
| 3 | `wear_a_stripe_shirt` | 가는 줄 셔츠 | top 2 | 6000 | 스탠드칼라. 소맷단이 재킷 밖으로 1cm |
| 3 | `wear_a_wide_slacks` | 넓은 슬랙스 | bottom 2 | 5000 | 앞주름 두 개, 신발등에서 한 번 꺾임 |
| 3 | `wear_a_derby` | 더비 구두 | shoes 1 | 3500 | 끈과 끈구멍, 얇은 밑창 |
| 4 | **`wear_a_denim_overshirt`** | 청 셔츠 재킷 | outer 6 | 9000 | 바랜 솔기, 가슴 주머니 둘. 안에는 `stripe_tee`(white, 있음) |
| 4 | `wear_a_pleats_skirt` | 긴 주름치마 | bottom 2 | 6000 | 폭 2cm 주름. 흔들림 사슬 여섯. 앉은 자세의 뚫림 |
| 4 | `wear_a_hightop` | 목 높은 천 운동화 | shoes 1 | 4000 | 천의 올, 고무 앞코. 상표의 별과 줄 없음 |
| 5 | **`wear_a_camp_shirt`** | 리넨 반소매 셔츠 | top 3 | 6000 | 열린 깃, 리넨의 굵은 올과 구김. 안에 우유색 민소매가 비친다 |
| 5 | `wear_a_bermuda` | 버뮤다 반바지 | bottom 2 | 4000 | 무릎 위 3cm. 앉으면 허벅지에서 뜬다 |
| 5 | `wear_a_sandals` | 끈 샌들 | shoes 1 | 3500 | 발가락이 있어야 한다. 없으면 앞이 막힌 샌들로 짓는다 |
| 6 | **`wear_b_cord_pinafore`** | 골덴 점퍼스커트 | dress 4 | 8000 | 골의 방향, 어깨끈의 단추, 무릎 아래까지 |
| 6 | `wear_b_rib_tee` | 골지 긴팔 | top 2 | 5000 | 목이 반쯤 올라온다. 골이 몸을 따라 벌어진다 |
| 6 | `wear_b_tights` | 도톰한 타이츠 | socks 0 | 1500 | 무릎에서 살빛이 조금 비친다 |
| 6 | `wear_b_mary_janes` | 메리제인 구두 | shoes 1 | 3500 | 낮은 굽, 발등의 끈과 버클 |
| 7 | **`wear_b_duffle_coat`** | 더플코트 | outer 7 | 12000 | 나무 단추와 끈은 진짜 모양. 모자의 두께, 어깨의 덧단 |
| 7 | `wear_b_fisher_knit` | 어부 니트 | top 3 | 7000 | 굵은 무늬뜨기. 소매 끝이 손등에 닿는다 |
| 7 | `wear_b_cord_pants` | 골덴 바지 | bottom 2 | 4500 | 무릎의 골이 닳아 밝다 |
| 7 | `wear_b_chelsea` | 첼시 부츠 | shoes 1 | 3500 | 옆의 고무 띠, 뒤의 고리 |
| 7 | `wear_b_check_muffler` | 체크 목도리 | neck 8 | 3000 | 두 번 감아 턱 밑에 뜬다. 술. 끝이 흔들린다. 실제 상표의 체크를 쓰지 않는다 |
| 8 | **`wear_b_polo_knit`** | 깃 있는 얇은 니트 | top 3 | 6000 | 몸에 붙지만 주름이 있다. 속이 비치지 않는다 |
| 8 | `wear_b_high_jeans` | 높은 허리 통바지 | bottom 2 | 5000 | 짙은 생지. 가는 허리띠와 은색 버클 |
| 8 | `wear_b_flats` | 앞이 좁은 단화 | shoes 1 | 3000 | 얇은 가죽의 주름, 발등이 보인다 |
| 8 | `wear_b_shoulder_bag` | 작은 어깨 가방 | bag 9 | 2500 | 반달 모양, 닳은 모서리. 고리에 걸었을 때 끈이 접힌다 |
| 9 | **`wear_b_flower_dress`** | 잔꽃 긴 원피스 | dress 3 | 9000 | 꽃무늬는 직접 그린다. 치마 사슬 여섯. 무릎 아래까지 |
| 9 | `wear_b_crochet_cardigan` | 뜨개 카디건 | outer 5 | 9000 | 구멍은 잘라 낸 그림(알파)이 아니라 노말과 색으로. 가장자리만 진짜 모양 |
| 9 | `wear_b_espadrilles` | 삼끈 밑창 신 | shoes 1 | 3500 | 꼰 삼끈의 옆면 |
| 9 | `wear_b_straw_tote` | 짚 가방 | bag 9 | 2500 | 짠 무늬와 삐져나온 올. 고리에 걸린다 |
| 10 | **`wear_b_boa_fleece`** | 보아 겉옷 | outer 6 | 11000 | 털은 껍질 네 겹. 덧댄 천, 지퍼는 진짜 모양. 안에는 `stripe_tee`(첫째 색에 black, 둘째 색에 white, 있음) |
| 10 | `wear_b_joggers` | 조거 바지 | bottom 2 | 4500 | 발목 골지, 허리끈 |
| 10 | `wear_b_clogs` | 두꺼운 클로그 | shoes 1 | 3000 | 양말(`crew_socks`, 있음)이 보인다 |

표에 없는 양말과 신발은 `crew_socks`와 `court_sneakers`를 쓴다. 한 벌마다 무엇이 들어가는지는 8.3장의 표가 모두 적는다.

- 몸에 붙어 그려 놓은 것처럼 보이면 떨어진다("몸에 칠한 옷" 지적). 겉옷과 바지는 살에서 8~25mm 떨어지고, 접히는 곳에 진짜 주름이 있다.
- 앉아 타자, 엎드려 잠, 두 팔 들기, 서서 앞뒤를 `fitting.ps1`로 찍는다. 앉은 치마에서 살과 의자가 뚫리지 않아야 한다.
- 두 색은 색만 바꾼 것이 아니라 **배색이 바뀐 것**이다. 값은 8.2장에 옷마다 있다.
- 치마와 원피스는 모두 무릎 근처나 그 아래다. 상점의 자세도 점잖게 한다.

### 8.2 색의 값

`wear.json`의 `variants`에 그대로 넣는다: `{ "oat": { "name": "귀리", "swatch": "#d9c6a3", "tints": ["#d9c6a3", "#c7b18b", "#7a4e38"] } }`. 세 색은 R, G, B의 차례이고 견본(`swatch`)은 R이다. 대표 옷의 둘째 색을 고르면 한 벌이 모두 둘째 색으로 간다(8.3장).

| # | 폴더 | R / G / B가 칠하는 곳 | 첫째 색 | 둘째 색 |
| --- | --- | --- | --- | --- |
| 1 | `wear_a_oxford_vest` | 몸판 / 골지 단 / 가슴의 줄 | `oat` 귀리 `#d9c6a3` `#c7b18b` `#7a4e38` | `navy` 남색 `#33415f` `#263250` `#d9c6a3` |
| 1 | `wear_a_oxford_shirt` | 천 / 깃과 소맷단 안쪽 / 단추 | `sky` 하늘 `#b3cce2` `#9db9d3` `#f3efe6` | `white` 흰색 `#f2efe8` `#e2ded4` `#cfc6b4` |
| 1 | `wear_a_wool_skirt` | 모직 / 안감 / 단추 | `chestnut` 밤색 `#6d4434` `#4b2e25` `#b08a5a` | `gray` 회색 `#7d7f86` `#5a5c64` `#33415f` |
| 1 | `wear_a_loafers` | 가죽 / 밑창 / 발등 띠 | `brown` 갈색 `#5a3526` `#2b1c17` `#7a4e38` | `ink` 먹 `#2b2a2e` `#17171a` `#45434a` |
| 2 | `wear_a_rugby_shirt` | 굵은 줄 / 사이 줄 / 깃 | `navy` 남색 `#33456e` `#efe6d4` `#f5f1e8` | `moss` 이끼 `#66764f` `#efe6d4` `#f5f1e8` |
| 2 | `wear_a_barrel_pants` | 천 / 접은 단 / 박음질 | `sand` 모래 `#cdb892` `#b39d78` `#b5674e` | `ink` 먹 `#4a4d57` `#363841` `#d6a94c` |
| 3 | `wear_a_short_blazer` | 모직 / 안감 / 단추 | `navy` 짙은 남색 `#2c3550` `#8c8fa6` `#c4a163` | `greige` 회갈색 `#8f8377` `#5d534b` `#3a332e` |
| 3 | `wear_a_stripe_shirt` | 바탕 / 가는 줄 / 단추 | `milk` 우유 `#f1ebdf` `#9fb2c8` `#d9d0bf` | `sky` 하늘 `#b4cade` `#6383a4` `#f1ebdf` |
| 3 | `wear_a_wide_slacks` | 천 / 허리 안쪽 / 고리 | `cream` 크림 `#d8c9ac` `#bba98a` `#c4a163` | `ink` 먹 `#3a3d47` `#2a2c34` `#b9bcc2` |
| 3 | `wear_a_derby` | 가죽 / 밑창 / 끈 | `brown` 갈색 `#7d5136` `#2a1d17` `#4f3324` | `wine` 와인 `#4b2522` `#1c1213` `#2e1819` |
| 4 | `wear_a_denim_overshirt` | 청 / 바랜 솔기 / 박음질 | `faded` 바랜 청 `#7f9cb8` `#a9c0d4` `#e8dcc2` | `black` 검은 청 `#3b3f48` `#5a5f6a` `#9a8f7c` |
| 4 | `wear_a_pleats_skirt` | 천 / 주름 안쪽 / 허리띠 | `sage` 세이지 `#a3b097` `#82917a` `#f1eadc` | `sand` 모래 `#cfae82` `#b39468` `#3b3f48` |
| 4 | `wear_a_hightop` | 천 / 고무 / 끈 | `white` 흰색 `#f0ece3` `#dcd5c6` `#f7f4ec` | `ink` 먹 `#3b3f48` `#efe8da` `#f0ece3` |
| 5 | `wear_a_camp_shirt` | 굵은 줄 / 바탕 / 단추 | `mint` 박하 `#86bba9` `#f0ebdd` `#d8c5a3` | `peach` 복숭아 `#e6a68c` `#f3ecdf` `#d8c5a3` |
| 5 | `wear_a_bermuda` | 천 / 접은 단 / 고리 | `navy` 남색 `#3b4a6b` `#2b3750` `#c4a163` | `white` 흰색 `#ece6d9` `#d6cdbb` `#c4a163` |
| 5 | `wear_a_sandals` | 가죽 / 밑창 / 버클 | `brown` 갈색 `#6b4632` `#3a2720` `#c4a163` | `tan` 황갈 `#b98a62` `#4b3428` `#c4a163` |
| 6 | `wear_b_cord_pinafore` | 골덴 / 골 사이 / 단추 | `brick` 벽돌 `#9c5540` `#7b4030` `#c4a163` | `moss` 이끼 `#66704b` `#4c5537` `#c4a163` |
| 6 | `wear_b_rib_tee` | 천 / 골 사이 / 목둘레 | `milk` 우유 `#f0e8d8` `#dfd3bd` `#f0e8d8` | `mustard` 겨자 `#c99a3f` `#a97d2c` `#c99a3f` |
| 6 | `wear_b_tights` | 천 / 무릎의 비침 / 발끝 | `ink` 먹 `#33353e` `#5b5357` `#25272e` | `cocoa` 짙은 갈색 `#654633` `#8f6a55` `#432d22` |
| 6 | `wear_b_mary_janes` | 가죽 / 밑창 / 버클 | `ink` 먹 `#2a2629` `#161417` `#b9bcc2` | `tan` 황갈 `#9c6544` `#3a2720` `#c4a163` |
| 7 | `wear_b_duffle_coat` | 모직 / 안감의 체크 바탕 / 나무 단추 | `navy` 감색 `#2e3a55` `#7a3a3b` `#a9794f` | `camel` 낙타 `#b98f62` `#4f6b4e` `#4a3225` |
| 7 | `wear_b_fisher_knit` | 굵은 실 / 무늬 사이 / 골지 | `oat` 귀리 `#ddceb2` `#c6b492` `#d2c19f` | `cocoa` 짙은 갈색 `#6b4c3b` `#523829` `#604334` |
| 7 | `wear_b_cord_pants` | 골덴 / 닳은 무릎 / 단추 | `umber` 고동 `#6b523f` `#8c705a` `#35281f` | `ink` 먹 `#3d4148` `#5b606a` `#25272c` |
| 7 | `wear_b_chelsea` | 가죽 / 밑창 / 고무 띠 | `tan` 황갈 `#a0704a` `#2e1f18` `#4a3225` | `ink` 먹 `#1b1b1f` `#121214` `#3a3a41` |
| 7 | `wear_b_check_muffler` | 바탕 / 굵은 줄 / 가는 줄 | `red` 붉은 체크 `#a8443f` `#2e3a55` `#e9ddc6` | `green` 초록 체크 `#4f6b4e` `#ddceb2` `#c99a3f` |
| 8 | `wear_b_polo_knit` | 니트 / 골지 / 단추 | `ink` 먹 `#4f5361` `#3d404c` `#b9bcc2` | `plum` 자두 `#7f5468` `#643f50` `#b9bcc2` |
| 8 | `wear_b_high_jeans` | 데님 / 박음질 자리 / 버클 | `raw` 생지 `#23262f` `#3a3e4a` `#b9bcc2` | `gray` 회색 `#9698a0` `#75777f` `#b9bcc2` |
| 8 | `wear_b_flats` | 가죽 / 밑창 / 테두리 | `ink` 먹 `#1d1e23` `#121316` `#34363e` | `plum` 짙은 자두 `#573949` `#2f2026` `#6d4a5b` |
| 8 | `wear_b_shoulder_bag` | 가죽 / 옆면 / 고리 | `silver` 은색 `#b4b6bc` `#8b8e96` `#d9dbdf` | `ink` 먹 `#2b2d36` `#1c1d23` `#b9bcc2` |
| 9 | `wear_b_flower_dress` | 바탕 / 꽃 / 잎 | `navy` 남색 `#34425f` `#f0e3c9` `#8d9b72` | `milk` 우유 `#efe6d6` `#c98a7a` `#7c8c62` |
| 9 | `wear_b_crochet_cardigan` | 뜨개 / 구멍의 그늘 / 단추 | `milk` 우유 `#efe7d8` `#cfc0a6` `#c4a163` | `moss` 이끼 `#7c8a5e` `#5f6b46` `#d8c5a3` |
| 9 | `wear_b_espadrilles` | 천 / 삼끈 밑창 / 끈 | `straw` 짚 `#d9c49b` `#bfa678` `#34425f` | `moss` 이끼 `#7c8a5e` `#c9b184` `#efe6d6` |
| 9 | `wear_b_straw_tote` | 짚 / 짚의 그늘 / 손잡이 | `straw` 짚 `#d2b37c` `#b08f58` `#5a3a2a` | `walnut` 호두 `#8a6242` `#65452d` `#efe6d6` |
| 10 | `wear_b_boa_fleece` | 보아 털 / 덧댄 천 / 지퍼 끈 | `milk` 우유 `#efe6d5` `#6f89a3` `#d6a94c` | `brick` 벽돌 `#b0644c` `#3a3d47` `#efe6d5` |
| 10 | `wear_b_joggers` | 저지 / 발목 골지 / 허리끈 | `slate` 회청 `#71879d` `#5b7086` `#efe6d5` | `ink` 먹 `#40434e` `#30323b` `#b0644c` |
| 10 | `wear_b_clogs` | 겉 / 밑창 / 버클 | `mustard` 겨자 `#c9963f` `#5a4030` `#c4a163` | `brown` 갈색 `#7b5138` `#33241d` `#c4a163` |

- "있음" 셋(`stripe_tee`, `crew_socks`, `court_sneakers`)은 지금 가진 색을 쓴다. 어느 색인지는 8.3장의 표에 있다.
- 줄무늬와 꽃무늬는 R, G, B 자리를 무늬대로 나눈 `_tint` 그림 하나로 두 색을 모두 낸다.
- **셈으로 살핀 것:** 옷마다 두 색의 차이(CIE76, R 자리)가 20 이상이다. 몸에서 맞닿는 쌍은 **신발, 양말, 가방까지** 모두 44쌍을 두 색에서 쟀다. 아래 넷은 일부러 가깝게 두었고 나머지는 15 이상이다. 다섯 인물의 옷(7.2장)은 신발까지 21쌍이고 모두 15 이상이다.

| 일부러 가까운 쌍 | 첫째 색 | 둘째 색 | 까닭 |
| --- | --- | --- | --- |
| 2번 `crew_socks` - `court_sneakers` | 0.6 | 0.6 | 흰 양말에 흰 운동화. main의 옷이 이미 이렇다. 골지와 가죽이 다르고 신목에 그늘이 진다 |
| 4번 `crew_socks` - `wear_a_hightop` | 2.6 | 69.6 | 첫째 색만 흰 양말에 흰 운동화다. 고무 앞코와 끈이 나눈다 |
| 6번 `wear_b_tights` - `wear_b_mary_janes` | 8.1 | 20.4 | 첫째 색은 먹색 타이츠와 먹색 구두로 다리를 길게 잇는다. 광택과 은색 버클이 나눈다 |
| 8번 `wear_b_high_jeans` - `wear_b_flats` | 4.8 | 38.1 | 첫째 색은 허리부터 발끝까지 먹색 한 줄이다. 은색 가방과 버클이 강조다 |

종이 인형에 칠해 눈으로도 보았다. 천의 결과 빛이 들어간 모습은 아직 보지 않았다. 지은 뒤 방에서 다르게 보이면 이 표를 고친다.

### 8.3 한 벌에 드는 것

대표 옷의 `tools/blender/outfits/items/<폴더>.py`에 적는 `MARKET`의 값이다. `goes`는 첫째 색의 것, `goes_by`는 둘째 색의 것이다. `옷:색`으로 적는다. **`옷:색`은 main의 옷장이 이미 읽는다**(`plans.gd`의 `of_garments()`). `goes_by`는 8.4장의 가에서 생긴다.

| # | 대표 옷 | 첫째 색(`goes`) | 둘째 색(`goes_by`) |
| --- | --- | --- | --- |
| 1 | `wear_a_oxford_vest` | `wear_a_oxford_shirt:sky` `wear_a_wool_skirt:chestnut` `crew_socks:white` `wear_a_loafers:brown` | `navy`: `wear_a_oxford_shirt:white` `wear_a_wool_skirt:gray` `crew_socks:white` `wear_a_loafers:ink` |
| 2 | `wear_a_rugby_shirt` | `wear_a_barrel_pants:sand` `crew_socks:white` `court_sneakers:white` | `moss`: `wear_a_barrel_pants:ink` `crew_socks:white` `court_sneakers:white` |
| 3 | `wear_a_short_blazer` | `wear_a_stripe_shirt:milk` `wear_a_wide_slacks:cream` `crew_socks:white` `wear_a_derby:brown` | `greige`: `wear_a_stripe_shirt:sky` `wear_a_wide_slacks:ink` `crew_socks:white` `wear_a_derby:wine` |
| 4 | `wear_a_denim_overshirt` | `stripe_tee:white` `wear_a_pleats_skirt:sage` `crew_socks:white` `wear_a_hightop:white` | `black`: `stripe_tee:white` `wear_a_pleats_skirt:sand` `crew_socks:white` `wear_a_hightop:ink` |
| 5 | `wear_a_camp_shirt` | `wear_a_bermuda:navy` `wear_a_sandals:brown` | `peach`: `wear_a_bermuda:white` `wear_a_sandals:tan` |
| 6 | `wear_b_cord_pinafore` | `wear_b_rib_tee:milk` `wear_b_tights:ink` `wear_b_mary_janes:ink` | `moss`: `wear_b_rib_tee:mustard` `wear_b_tights:cocoa` `wear_b_mary_janes:tan` |
| 7 | `wear_b_duffle_coat` | `wear_b_fisher_knit:oat` `wear_b_cord_pants:umber` `crew_socks:white` `wear_b_chelsea:tan` `wear_b_check_muffler:red` | `camel`: `wear_b_fisher_knit:cocoa` `wear_b_cord_pants:ink` `crew_socks:white` `wear_b_chelsea:ink` `wear_b_check_muffler:green` |
| 8 | `wear_b_polo_knit` | `wear_b_high_jeans:raw` `wear_b_flats:ink` `wear_b_shoulder_bag:silver` | `plum`: `wear_b_high_jeans:gray` `wear_b_flats:plum` `wear_b_shoulder_bag:ink` |
| 9 | `wear_b_flower_dress` | `wear_b_crochet_cardigan:milk` `wear_b_espadrilles:straw` `wear_b_straw_tote:straw` | `milk`: `wear_b_crochet_cardigan:moss` `wear_b_espadrilles:moss` `wear_b_straw_tote:walnut` |
| 10 | `wear_b_boa_fleece` | `stripe_tee:black` `wear_b_joggers:slate` `crew_socks:white` `wear_b_clogs:mustard` | `brick`: `stripe_tee:white` `wear_b_joggers:ink` `crew_socks:white` `wear_b_clogs:brown` |

`item.json`에는 이렇게 나온다(1번). 색의 줄에 `x-with`가 없으면 `payload`의 것을 쓴다. 그래서 지금 있는 옷은 그대로다.

```json
"variants": [
  { "id": "oat", "name": "귀리", "swatch": "#d9c6a3" },
  { "id": "navy", "name": "남색", "swatch": "#33415f",
    "x-with": ["wear_a_oxford_shirt:white", "wear_a_wool_skirt:gray", "crew_socks:white", "wear_a_loafers:ink"] }
],
"x-with": ["wear_a_oxford_shirt:sky", "wear_a_wool_skirt:chestnut", "crew_socks:white", "wear_a_loafers:brown"]
```

### 8.4 옷장을 고치는 일 넷

넷 모두 맡은 일이 하나씩이다. 파일은 `godot/modules/wardrobe/`에서부터의 이름이다.

| | 무엇 | 맡은 일 | 고치는 파일 |
| --- | --- | --- | --- |
| 가 | 대표 옷의 색을 고르면 한 벌이 모두 바뀐다 | `wear-a` | `core/plans.gd`, `wardrobe_module.gd`, `market/outfit_provider.gd`, `market/fitting_preview.gd`, `tests/run.gd`, `README.md`, 그리고 `godot/tools/blender/outfits/build.py` |
| 나 | 앉으면 가방이 고리에 걸린다 | `wear-b` | `core/bag.gd`(새 파일), `core/dresser.gd`, `tests/run_bag.gd`(새 파일) |
| 다 | 저장을 사람마다 나눈다(둘째 판) | `hair-pins` | `wardrobe_module.gd`, `module.json`(`data_version` 2), `tests/run.gd`, `README.md` |
| 라 | 안경, 머리띠, 모자가 `outfit`에서 `accessory`로 간다 | `outfit-accessories` | 그 일이 지금 짓고 있는 것: `core/closet.gd`, `core/plans.gd`, `core/dresser.gd`, `wardrobe_module.gd`, `hair/`, `godot/tools/blender/outfits/build.py` |

**같은 파일을 고치는 차례.** 앞의 PR이 main에 들어간 뒤에 다음 PR을 연다. 기다리는 동안에는 자기 폴더의 옷과 그림을 먼저 짓는다. 이 네 가지는 옷과 섞지 않고 코드만 담은 작은 PR로 낸다.

| 파일 | 차례 |
| --- | --- |
| `godot/modules/market/schema/kinds.json`, `item.schema.json` | `deco-module`(갈래 셋과 `$defs`만 담은 첫 PR) → 그 갈래의 `item.json`을 올리는 모든 일 |
| `wardrobe_module.gd` | `outfit-accessories` → `wear-a`(가) → `hair-pins`(다) → `hair-styles`(`hair` 갈래) |
| `core/plans.gd` | `outfit-accessories` → `wear-a`(가) |
| `core/dresser.gd` | `outfit-accessories` → `wear-b`(나) |
| `godot/tools/blender/outfits/build.py` | `outfit-accessories` → `wear-a`(가) |
| `tests/run.gd`, `README.md` | `outfit-accessories` → `wear-a` → `hair-pins` → `hair-styles` |

- `santa-christmas`도 `core/plans.gd`와 `core/dresser.gd`를 고치고 있다. `outfit-accessories`와 둘 가운데 늦은 쪽이 main을 받아 맞춘다. `wear-a`와 `wear-b`는 둘이 다 들어간 뒤에 연다.
- `outfit-dresses`, `santa-christmas`, `music-player`도 마켓의 틀(`schema/`)을 고친다. `deco-module`은 합치기 직전에 main을 받아 자기 줄만 더한다. 옷의 `covers`에 `dress`를 쓸 수 있게 하는 한 단어는 `outfit-dresses`가 더해 두었다. 그 일이 늦으면 `deco-module`의 첫 PR이 더한다. 틀만 먼저 넣어도 안전하다. 사본에 `kinds.json`과 `$defs`만 넣고 마켓과 옷장의 시험을 돌리니 넣기 전과 같았다.
- 한 벌의 둘째 색(`goes_by`)은 `wear-a`의 PR이 들어간 뒤에 나온다. `wear-b`의 한 벌도 그 뒤에 올린다. 가방이 있는 8번과 9번은 (나)까지 들어간 뒤에 올린다.

**가. 색이 한 벌을 바꾼다**

- 고른 색의 줄(`payload.variants`)에 `x-with`가 있으면 그것을, 없으면 `payload`의 `x-with`를 입힌다.
- 미리보기에서 고른 색은 "입기"를 누를 때 `use_data()`의 `{ variant }`로 나간다. **입고 있는 옷이면 바로** 갈아입는다. 안 입은 옷의 색을 골라도 하린은 그대로다.
- 고른 색은 `entry.variant`로 저장하고, 다시 켜도 그 색이다. 다시 열면 입은 색이 골라져 있다. 다른 옷을 입었다가 마켓의 "되돌리기"를 눌러도 그 색으로 돌아온다.
- `build.py`는 두 곳을 고친다. `MARKET`의 `goes_by`(`{ 색: [옷:색, ...] }`)를 색의 줄에 적고, 가리는 살이 없는 옷의 `cover`를 빈 표 대신 `torso`의 0 160개로 적는다.
- 시험: 첫 색의 차림이 지금과 같다, 둘째 색이 모든 옷에 간다, 미리보기의 인형도 같다, 저장과 되돌리기, 안 입은 옷의 색을 골라도 입지 않는다.

**나. 가방이 고리에 걸린다**

- GLB 하나에 모양이 둘이다. 어깨에 멘 것(`<id>_LOD0`, `_LOD1`)과 고리에 건 것(`<id>_hung_LOD0`, `_hung_LOD1`, 끈이 접힌 모양). 건 것의 원점은 **고리에 닿는 끈의 안쪽**이다. 넓은 면이 +Z를 보고, 끈은 x 쪽으로 철사를 가로지른다. 건 것도 뼈대에 묶어 내보낸다(묶이지 않은 메시가 있으면 옷장이 옷을 받지 않는다). 걸 때 `bag.gd`가 묶음을 풀고, 살과 겹의 셈에서도 뺀다. 두 모양의 삼각형을 더해 표의 값 안이다.
- 어느 쪽인지는 GLB 안의 이름으로 정해 둔다. 옷을 갈아입는 동안에는 Godot이 새 노드의 이름을 바꾸므로, 놓인 노드의 이름을 보지 않는다.

| 하린 | 고리 | 보이는 것 |
| --- | --- | --- |
| 서 있다 | 상관없음 | 어깨에 멘 것 |
| 앉아 있다 | 같은 방(`World3D`)에 `harin_bag_hook` 노드가 있다 | 고리에 건 것 |
| 앉아 있다 | 없다(마켓의 앉은 미리보기, 고리가 없는 장소) | 아무것도 |

- 앉았는지는 엉덩이의 높이로 안다. 선 높이의 0.8보다 낮으면 앉은 것이다. 옷장의 자세 일곱에서 재니 선 셋은 1.00, 앉은 넷은 0.68이다. 0.25초마다 보고, 책상이 나중에 와도 그때 건다.
- 끈이 얹히는 곳은 고리 노드에서 (0, −0.054, −0.007)이다. `bag_hook.glb`의 굽은 철사에서 쟀다.
- 시험: 일곱 자세, 고리가 있고 없을 때, 고리가 다른 방(`World3D`)에만 있을 때, 책상이 나중에 올 때, 일어설 때, 벗을 때 두 모양이 다 사라지는지.

**다. 저장의 둘째 판**

- 모양과 옮기는 법은 6.4장의 보기와 표다. `_upgrade()`가 읽으면서 옮기고, `_save()`와 장신구의 저장이 `people` 안의 그 사람 자리에 쓴다. 누구인지는 `attach(model, who)`의 `who`다.
- `tests/run.gd`의 `test_store_roundtrip`에서 `saved.entry`와 `old.entry`를 읽는 두 줄이 `people.harin.entry`로 바뀐다. 저장의 모양이 바뀌는 것이라 시험도 바뀐다. 장신구의 저장을 읽는 줄이 그사이 생겼으면 그것도 같다. PR에 그렇게 적는다. `keep_me`가 남는지 보는 줄은 그대로 지난다.

**라. 안경, 머리띠, 모자**

- `item.json`의 `kind`가 `accessory`이고 id가 `accessory.`로 시작한다. 이 셋 가운데 하나라도 `outfit`이면 그 일은 끝난 것이 아니다. `outfit`이면 안경을 쓰는 순간 입던 옷이 벗겨진다(3.2장).
- main의 틀은 아직 `accessory`를 모른다. `deco-module`의 첫 PR이 늦으면, 이 일이 3.1장의 `accessory` 한 줄과 3.3장의 `$defs.accessory`를 **글자 그대로** 먼저 넣고 PR에 적는다. `deco-module`은 이미 있는 것을 건너뛴다.

**사본에서 돌려 본 것(2026-12-23, main 6f91059).** 8.1장의 옷 36벌은 `wear.json`을 표대로 만들어 `Closet.check()`에 넣으니 모두 지났다. 8.3장의 열 벌은 두 색에서 표의 옷과 색이 그대로 나왔다. 가와 나를 만들어 붙이고 위의 시험 목록을 모두 돌려 틀린 것이 없었다. 가방은 아직 없어서, 줄무늬 티의 모양에 `_hung` 메시를 하나 더한 것으로 보았다. 두 가지를 붙인 채로 옷장의 시험은 통과 419, 실패 0으로 붙이기 전과 같다. 다와 라는 만들어 보지 않았다.

## 9. 심사

### 9.1 재는 것

| 무엇 | 기준 | 지금 블록아웃(새벽, 초록, 겨울) |
| --- | --- | --- |
| 조합을 놓은 기본 구도에서 달라진 화면, 낮 두 시 | 8~25% | 13.5, 10.7, 9.8 |
| 같은 것을 방 전체(`room`)에서, 낮 두 시 | 4% 이상 | 4.5, 4.7, 4.5 |
| 기본 구도에서 눈에 보이는 놓은 물건 | 조합마다 7개 이상 | 9, 10, 7(사진을 보고 셈) |
| 밤에 완전히 흰 화소 | 1% 이하 | 만든 뒤에 잰다 |
| 물건 40개일 때 늘어난 시간 | 1920×1080에서 2ms 이하 | 덩어리 40개로 0.2ms 안쪽(4.4장). 만든 뒤에 다시 잰다 |
| 물건 하나 놓기, 되돌리기 | 한 프레임을 33ms 넘기지 않음 | 만든 뒤에 잰다 |

셋 다 두 기준을 지난다. 재는 법은 조합을 놓기 전과 뒤의 사진(1920×1080)을 480×270으로 줄여 한 색이라도 36(255 가운데)보다 달라진 화소를 세는 것이다. 방 전체는 여유가 0.5뿐이다. 칠판 위의 걸개와 둥근 러그가 대부분을 만든다. 둘 가운데 하나를 빼거나 줄이면 다시 센다.

블록아웃은 단순한 덩어리라 물건의 품질을 말해 주지 않는다. 자리, 크기, 색만 본 것이다.

### 9.2 보는 것

1. 기본, 앞, 넓게, 방 전체, 창가 구도를 낮 두 시와 밤 아홉 시에 1920×1080으로 찍어, 값을 받는 꾸미기 게임의 상점 그림과 나란히 놓는다. 물건 하나라도 "상자에 색을 칠한 것"으로 보이면 3점 이하다.
2. 처음 보는 사람이 설명 없이 물건 셋을 놓고, 돌리고, 색을 바꾸고, 되돌린다. 1분 안에.
3. 마우스를 치우고 글쇠만으로 같은 일을 한다.
4. 앱을 껐다 켠다. 집중을 시작한다. 크리스마스 묶음을 켠다. 셋 모두에서 방이 그대로다.
5. 1280×720과 글자 150%에서 글이 잘리지 않고, 하린의 얼굴과 고른 물건이 가리지 않는다.
6. 머리핀이 떠 있거나 파묻히지 않는지 `close` 구도에서 고개를 돌리고 숙이며 본다.
7. 여섯 사람의 그림자 맞히기(7.1장).
8. 마켓에서 아무것도 열지 않은 새 저장으로 시작해 4.5장의 다섯 걸음을 그대로 밟는다.
9. 핀 하나를 왼쪽, 오른쪽, 양쪽으로 옮겨 달고, 껐다 켜도 그 자리인지 본다.

## 10. 사용자가 정할 것

만드는 일은 기본값으로 나아간다. 바꾸고 싶으면 그 줄만 바꾸면 된다.

| 무엇 | 기본값 | 다른 길 | 어디서 보나 |
| --- | --- | --- | --- |
| 새 인물에 남자를 넣을지 | 다섯 가운데 하나(문이재) | 다섯 모두 여자 / 둘 이상 | 7장. 만든 뒤 상점 사진 |
| 새 인물의 이름, 성격, 첫마디 | 이 문서의 초안 | 고쳐 쓰기 | 7.2장 |
| 인물과 옷의 색 | 7.2장과 8.2장의 값 | 표에서 값만 바꾸기 | 종이 인형에 칠한 그림(PR에 붙인다), 만든 뒤 상점 사진 |
| 재미있는 머리색 셋 | 넣는다 | 자연스러운 색만 | 6.3장의 색표 |
| 처음 켰을 때의 방 | 비어 있고, 꾸미기를 열면 조합을 권한다 | '새벽 작업실'을 놓고 시작 | 4.5장 |
| 하린이 새 물건을 알아보는 말 | 휴식에 한 번 | 말하지 않기 | 대사 초안이 나온 뒤 |

## 11. 아직 모르는 것

- 의자의 크기는 2.4장에 쟀다. 앉는 면이 0.45~0.48로 휘어 있으니 방석을 만드는 사람이 `seat.hers`의 높이를 맞춘다. 방석의 두께만큼 하린의 엉덩이가 파묻히는지도 본다.
- 본 앱은 아직 이 방을 쓰지 않는다(`r1-campus-room`, `r4-host-wiring`). 좌표는 `assets/campus/layout.json`으로 조립한 시험용 방에서 확인했다.
- 비워 둘 곳은 하린의 자세로 정했다. 키 178cm인 문이재가 앉으면 팔과 머리의 상자가 커진다. `char-new-b`가 앉은 자세에서 재어 `KEEP`에 사람마다의 값을 더한다.
- 다른 장소(메이드 카페, 도서관)의 자리표는 없다. 자리표가 없는 장소에서는 꾸미기 단추가 나오지 않는다.

# 옷장 (wardrobe)

마켓에서 고른 옷을 하린에게 입힌다. 옷은 Blender 스크립트(`tools/blender/outfits`)로 만든 진짜 모양의 옷이고,
폴더 하나가 옷 한 벌이다. 폴더에 `item.json`이 있어서 마켓에 저절로 나온다.

- 마켓에서 "입기"를 누르면(`market.use`) 그 옷과 함께 입는 옷까지 입는다.
- 다른 옷으로 바꾸면 앞의 옷을 뼈대에서 떼어 놓는다.
- 옷을 불러오지 못하면 기본 옷(카디건)으로 돌아가고 까닭을 알린다(`wardrobe.failed`, `market.current`).
- 그림만 바꾸는 옷(대학생룩, 오피스룩)과 기본 옷(카디건)도 그대로 입는다.
- 마켓의 옷 미리보기도 이 모듈이 맡는다. 미리보기의 인형에게 같은 방법으로 입힌다.

## 한 번에 보기

```powershell
# 탈의실: 점퍼 차림을 네 자세(앉아 타자, 엎드려 잠, 두 팔 들기, 서서 앞뒤)로 1920x1080 사진을 찍는다
powershell -ExecutionPolicy Bypass -File godot/modules/wardrobe/dev/fitting.ps1 -Item outfit.varsity-jacket -Shots C:/temp/shots

# 옷 id로 골라 입기. "id:색"으로 색을 고른다
powershell -ExecutionPolicy Bypass -File godot/modules/wardrobe/dev/fitting.ps1 -Wear stripe_tee:red,straight_jeans:black,court_sneakers -Shots C:/temp/shots

# 옷마다 파는 색을 하나도 빼지 않고 한 장씩. 새 옷이나 새 색을 올리기 전에 꼭 본다(고르려면 -Colors "stripe_tee,crew_socks")
powershell -ExecutionPolicy Bypass -File godot/modules/wardrobe/dev/fitting.ps1 -Colors all -Shots C:/temp/shots

# 시험
powershell -ExecutionPolicy Bypass -File godot/modules/wardrobe/dev/fitting.ps1 -Test
```

`fitting.ps1`은 `dev/link.ps1`로 시험 프로젝트를 채우고(처음 한 번은 1분쯤 그림을 들여온다) 창을 띄워 찍은 뒤 닫는다.
옷을 다시 지었으면(GLB나 PNG가 바뀌었으면) 찍기 전에 바뀐 것만 다시 들여온다.
고도 위치가 다르면 `-Godot <godot.exe 경로>`를 주거나 `GODOT` 환경 변수를 둔다.

찍는 구도(`-Views a,b`로 고른다. 빼면 앞의 여섯):

| 이름 | 자세 |
|---|---|
| `typing` | 책상 앞 의자에 앉아 타자 |
| `typing_side` | 같은 자세를 옆에서 |
| `asleep` | 책상에 팔을 포개고 엎드려 잠 |
| `raised` | 두 팔을 위로 |
| `front`, `back` | 서서 앞, 뒤 |
| `hands`, `neck`, `shoes`, `feet` | 손목, 목둘레, 신발 가까이 |
| `shoes_side` | 신발을 옆에서(밑창과 앞코의 옆모습) |
| `sit_front`, `sit_back` | 책상을 치우고 앉은 다리, 앉은 등 |

그림 이름은 `<항목 id 또는 옷 id들>_<구도>.png`이다. `-Colors`로 찍은 것은 `<옷 id>_<색>_<구도>.png`이고, 구도는 옷의 자리에 맞춘다
(윗옷과 겉옷은 타자, 바지는 앞, 양말과 신발은 발 가까이. `-Views`를 주면 그 구도). `-Shots`를 빼면 창을 띄워 둔다(1~6 구도, Q/W/E/R/T 옷 하나씩 입고 벗기, 0 기본 옷).
책상과 의자는 본 앱의 세미나실(`game/scripts/stage/stage.gd`)과 같은 자리, 앉는 높이는 `game/scripts/character/character.gd`의 `SEAT_HEIGHT`와 같다.

## 폴더

| 파일 | 하는 일 |
|---|---|
| `module.json` | 모듈 약속(`docs/MODULE-CONTRACT.md`) |
| `wardrobe_module.gd` | 입구. `setup(ctx)`, `teardown()`, `attach(model)`, `wear_entry()`, `wear()`, `reset()` |
| `core/closet.gd` | 옷 폴더를 찾고 읽고 살핀다(`check()`가 빠진 것을 쉬운 말로 돌려준다) |
| `core/plans.gd` | 마켓 항목 → 입을 것, 불러올 파일, 불러온 것을 묶기. 모듈과 미리보기가 함께 쓴다 |
| `core/dresser.gd` | 옷을 뼈대에 붙이고, 옷에 덮인 살과 안쪽 옷의 면을 뺀다 |
| `core/painter.gd` | 그림만 바꾸는 옷을 칠하고 되돌린다 |
| `core/poser.gd`, `data/poses.json` | 탈의실의 자세(Blender `tools/blender/outfits/poses.py`가 만든다). 저장소 맨 위의 `.gitignore`가 `data`를 빼므로 이 모듈의 `.gitignore`가 다시 넣는다 |
| `market/outfit_provider.gd`, `market/fitting_preview.gd` | 마켓의 옷 미리보기 |
| `demo.tscn`, `demo.gd` | 시연이자 탈의실 |
| `dev/` | 이 모듈만 여는 시험 프로젝트(`link.ps1`, `fitting.ps1`) |
| `tests/run.gd`, `tests/fake_ctx.gd` | 시험 |

## 통로

| 듣는 것 | 내용 |
|---|---|
| `market.use` | `{ kind: "outfit", id, folder, payload }` 마켓의 옷을 입는다 |
| `market.ask_providers` | 마켓이 열릴 때 옷 미리보기를 건넨다 |
| `wardrobe.wear` | `{ garments: ["stripe_tee", ...], variants: { 옷 id: 색 } }` |
| `wardrobe.reset` | 기본 옷으로 |

| 보내는 것 | 내용 |
|---|---|
| `wardrobe.changed` | `{ id, garments, look }` 다 입었다(look: default, garments, textures) |
| `wardrobe.failed` | `{ id, reason }` 입지 못해 기본 옷으로 돌아갔다 |
| `market.current` | `{ kind: "outfit", id: "outfit.cardigan" }` 마켓의 "입는 중"을 기본 옷으로 돌린다 |
| `market.provide` | `{ provider }` 옷 미리보기 |

저장(`ctx.store`의 `wardrobe`): `{ version: 1, entry: { id, folder, payload }, garments, variants }`. 다시 켜면 입던 옷을 입는다.

## 본 앱에 잇기

```gdscript
var closet = load("res://modules/wardrobe/wardrobe_module.gd").new()
add_child(closet)
closet.setup({ bus = bus, store = store, avatar = harin_model }) # avatar는 godot-vrm이 읽은 하린
```

`avatar`를 나중에 주려면 `closet.attach(model)`을 부른다. 옷 파일은 `ResourceLoader.load_threaded_request`로 따로 부르고,
다 불러온 뒤 한 번에 갈아입힌다. 부르는 도중에 다른 옷을 고르면 앞의 것은 다 불러온 뒤 버린다.

## 옷 폴더

`godot/assets/outfits/<id>/`(앱에 든 옷) 또는 `user://market/<아무 이름>/`(사용자가 넣은 옷).

| 파일 | 내용 |
|---|---|
| `<id>.glb` | 사람 뼈대(Godot Humanoid 이름)에 묶인 옷. 앞 +Z, 왼쪽 +X |
| `<id>_albedo.png`, `_normal.png`, `_orm.png`, `_tint.png` | 그림 네 장. tint는 R, G, B가 물들일 자리(주색, 보조색, 강조색) |
| `*.png.import` | 고도가 GPU용으로 눌러 담고 밉맵을 만들게 하는 설정 |
| `wear.json` | `id, name, slot, layer, variants{이름: {name, swatch, tints}}, cover{부위: 16진수 160글자}, size{triangles,...}, look, springs` |
| `item.json` | 마켓 항목. `payload.manifest`가 `wear.json`을, `payload.x-with`가 함께 입는 옷 id를 가리킨다 |
| `thumb.webp` | 마켓 카드의 대표 그림(480x600) |

tint의 R+G+B는 옷 겉면 어디서나 1(255)이어야 한다. 0인 자리는 색을 바꾸어도 그린 색 그대로 남는다. 놋쇠 단추처럼 일부러 남기는
자리가 있으면 그 넓이의 몫을 `wear.json`의 `undyed`(예: 0.02)에 적는다. 적지 않은 옷은 0.5%를 넘으면 시험이 막는다.
GPU용으로 눌러 담으면 두 색이 만나는 자리의 합이 1에 조금 못 미치는데, 셰이더(`cloth.gdshader`의 `TINT_LEAK`)가 그 틈을 메운다.

`slot`은 같은 자리에 하나만 입는 자리(top, bottom, outer, socks, shoes 등), `layer`는 안쪽부터 0~9다.
`cover`는 부위(torso, arm_l, arm_r, leg_l, leg_r)마다 40줄 x 16칸의 덮는 칸이다. 덮인 칸의 살과 더 안쪽 옷의 면은 그리지 않아서,
앉거나 팔을 들어도 살이 옷을 뚫고 나오지 않는다. 겉옷(outer)은 `cover_inner`도 둔다. 안에 입은 옷을 지울 때 쓰는 칸으로,
앞섶에서 더 깊은 곳까지 남겨서 비스듬히 보아도 안쪽 옷이 끊겨 보이지 않는다. 없으면 `cover`를 쓴다.
덮인 칸과 드러난 칸에 걸친 면은 덮인 쪽의 점을 4mm 안으로 넣는다(`dresser.gd`의 `TUCK`).

## 옷 만들기

```powershell
cd godot/tools/blender/outfits
$env:SEATMATE_VRM = "<저장소>/godot/game/assets/character/character.vrm"
& "C:/Program Files/Blender Foundation/Blender 5.2/blender.exe" --background --factory-startup --python-exit-code 1 --python build.py -- ../../../assets/outfits tee jeans varsity sneakers socks
# 대표 그림을 다시 찍은 뒤 item.json만 다시 쓰기(옷은 다시 짓지 않는다)
& "C:/Program Files/Blender Foundation/Blender 5.2/blender.exe" --background --factory-startup --python build.py -- ../../../assets/outfits --item tee
```

옷 하나가 `items/<이름>.py` 하나다. `ITEM`(이름, 자리, 겹, 색), `build()`(뼈대에 맞춰 짓고 천을 늘어뜨린다), `dress()`(그림),
마켓에 올릴 것이면 `MARKET`(한 줄 소개, 꼬리표, 모음, `goes`=함께 입는 옷)을 둔다. 여러 벌을 동시에 지어도 된다(옷마다 Blender 하나).
소매 끝과 바짓단은 손과 발의 뼈를 따르지 않는다(`build.py`의 `LET_GO`). 손목을 꺾어도 소매가 따라 꺾이지 않는다.

대표 그림: `fitting.ps1 -Item outfit.<id> -Thumb res://assets/outfits/<id>/thumb.webp`. 함께 입는 옷까지 입혀 찍으므로 마켓의 카드와 미리보기가 같은 차림이다.
찍는 틀은 자리마다 다르다(`demo.gd`의 `THUMBS`).

`build.py`가 쓰는 `credits`와 `license`의 글은 마켓 화면에 그대로 나온다. 폴더 경로, 파일 이름, 도구 이름은 적지 않는다(그것은 `godot/assets/outfits/CREDITS.md`에 적는다).

## 지금 있는 옷

| 마켓 id | 자리 | 함께 입는 옷 | 색 |
|---|---|---|---|
| `outfit.stripe-tee` 줄무늬 티셔츠 | top | 청바지, 양말, 운동화 | 남색 줄무늬, 벽돌색 줄무늬, 민무늬 흰색, 민무늬 먹색 |
| `outfit.straight-jeans` 일자 청바지 | bottom | 티셔츠, 양말, 운동화 | 진청, 연청, 검정, 크림 |
| `outfit.varsity-jacket` 야구 점퍼 | outer | 티셔츠, 청바지, 양말, 운동화 | 남색, 숲색, 포도주색 |
| `outfit.court-sneakers` 가죽 운동화 | shoes | 양말 | 흰색, 남색 포인트, 검정 |
| `outfit.crew-socks` 골지 양말 | socks | 운동화 | 흰색, 회색 줄, 남색 |

## 시험

```
godot_console --headless --path godot/modules/wardrobe/dev -s res://modules/wardrobe/tests/run.gd
```

옷 폴더마다 wear.json의 칸, GLB를 불러오는지, 뼈가 하린의 뼈대에 있는지, 그림 크기(2048 이하)와 GPU 압축, item.json이 마켓 규칙에 맞는지,
덮는 부위를 살핀다. 마켓에서 입기, 갈아입기(앞의 옷을 놓는지), 깨진 옷에서 기본 옷으로 돌아가기, 그림 옷과 기본 옷, 저장과 다시 켜기,
끝낼 때 모두 놓기, 마켓의 미리보기도 본다. 천의 그늘이 얼룩질 만큼 어둡지 않은지(ORM의 R), 덮는 칸에 외톨이 구멍이 없는지,
점퍼 안의 티셔츠가 점퍼를 뚫고 나오지 않는지, 신발과 양말의 두 짝이 이어지지 않는지도 잰다.
색을 고르면 겉면이 모두 물드는지(tint), 색마다 쓰는 물감이 다 있는지, 눌러 담은 그림의 틈을 셰이더가 메우는지,
마켓에 나오는 글에 폴더 경로나 파일 이름이 없는지도 본다.

## 알려진 한계

- 옷은 하린의 뼈대와 몸에 맞춰 지었다. `payload.fits`가 `character.harin`이다.
- 흔들리는 천(치마, 긴 머리끈)은 아직 없다(`core/follower.gd`, `core/shapes.gd`는 자리만 있다).
- 엎드린 자세에서 머리카락이 책상으로 흘러내리지 않고 머리 모양대로 눕는다. 모델의 머리카락 스프링 설정이고 옷과는 상관없다.
  탈의실은 자세를 바꿀 때마다 스프링을 처음으로 돌리므로 앞 자세의 머리카락이 남지 않는다.

## 저작권

이 폴더의 코드와 `godot/assets/outfits`의 옷(모양, 그림, 대표 그림)은 SeatMate가 `tools/blender/outfits`의 스크립트로 처음부터 만들었다.
실제 상표, 남의 의상, 다른 게임의 캐릭터를 본뜨지 않았다. 상업 이용, 수정, 재배포를 모두 허락한다(`godot/assets/outfits/CREDITS.md`).
하린 모델은 `game/assets/character`의 것을 쓴다(그 출처는 본 앱의 문서를 따른다).

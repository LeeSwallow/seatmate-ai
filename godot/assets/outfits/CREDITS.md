# 옷의 출처와 이용 조건

이 폴더의 옷은 모두 SeatMate가 직접 만들었다. 남의 파일을 가져오지 않았다.

| 폴더 | 이름 | 만든 곳 |
|---|---|---|
| `stripe_tee/` | 줄무늬 티셔츠 | `godot/tools/blender/outfits/items/tee.py` |
| `straight_jeans/` | 일자 청바지 | `godot/tools/blender/outfits/items/jeans.py` |
| `varsity_jacket/` | 야구 점퍼 | `godot/tools/blender/outfits/items/varsity.py` |
| `court_sneakers/` | 가죽 운동화 | `godot/tools/blender/outfits/items/sneakers.py` |
| `crew_socks/` | 골지 양말 | `godot/tools/blender/outfits/items/socks.py` |

- 모양: Blender 5.2에서 스크립트로 하린의 몸에 맞춰 짓고 천을 늘어뜨렸다(`godot/tools/blender/outfits/build.py`).
- 그림(albedo, normal, orm, tint): 같은 스크립트가 무늬, 바늘땀, 골지, 주름을 수식으로 그렸다. 사진이나 남의 그림을 쓰지 않았다.
- 대표 그림(`thumb.webp`): 옷장 모듈의 탈의실(`godot/modules/wardrobe/demo.tscn`)에서 하린에게 입혀 찍었다.
- 흔한 옷의 꼴(줄무늬 티셔츠, 청바지, 야구 점퍼, 흰 운동화, 양말)만 따랐다. 실제 상표, 로고, 글자, 남의 의상이나 다른 게임의 캐릭터 옷을 본뜨지 않았다.
  야구 점퍼 가슴의 펠트 글자는 하린의 머리글자 H이고, 실제 학교나 팀의 마크가 아니다.

## 이용 조건

SeatMate 안팎에서 상업적으로 써도 되고, 고쳐도 되고, 다시 나눠도 된다. 각 폴더의 `item.json`의 `license`에도 같은 내용을 적었다.
하린 모델(`godot/game/assets/character/character.vrm`)은 이 조건에 들지 않는다. 모델의 조건은 그 모델의 문서를 따른다.

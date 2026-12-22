# 마켓

> 만드는 중. 항목을 적는 방법(아래)은 정해졌으니 이대로 넣어도 된다. 화면과 시험 결과는 다 만든 뒤에 채운다.

## 항목 넣기

폴더 하나에 `item.json` 하나를 넣으면 마켓에 나타난다. 따로 등록하지 않는다.

- 찾는 곳: `modules/*/`와 `assets/*/` 아래 5단계까지, 그리고 사용자가 직접 넣는 `user://market/`
- 이름이 `.`으로 시작하는 폴더와 `dev`, `tests`, `tools`, `addons`, `project.godot`이 든 폴더는 건너뛴다.
- 규칙의 원본: `modules/market/schema/item.schema.json`, 갈래: `kinds.json`, 모음: `collections.json`

```json
{
  "schema": "seatmate.item/1",
  "id": "outfit.santa-coat",
  "kind": "outfit",
  "version": "1.0.0",
  "name": "눈 오는 날 코트",
  "summary": "카드에 나오는 한 줄 (60자까지)",
  "description": "자세히 보기에 나오는 글",
  "price": 0,
  "released": "2026-12-22",
  "tags": ["크리스마스", "겨울"],
  "collections": ["christmas"],
  "thumbnail": "thumb.webp",
  "credits": [{ "name": "SeatMate", "role": "모델링" }],
  "license": { "name": "직접 만듦", "commercial": true, "modify": true, "redistribute": true },
  "goes_with": ["room_pack.christmas"],
  "size": { "vram_mb": 24, "triangles": 21000 },
  "payload": { "scene": "coat.glb", "fits": ["*"], "hides": ["Tops", "Bottoms"], "covers": ["top", "bottom"] }
}
```

| 갈래 | `payload`에 적는 것 |
|---|---|
| `outfit` | `scene`(사람 뼈대에 맞춘 GLB), `textures`(그림만 바꾸는 옷), `builtin`, `manifest` 가운데 하나. `fits`, `hides`, `covers`, `variants` |
| `character` | `age`(22 이상), `original: true`, `scene`이나 `manifest`, `outfit`(처음 입는 옷), `height_cm`, `intro` |
| `motion_pack` | `motions: [{ id, name, file, loop }]` |
| `expression_pack` | `expressions: [{ id, name, shapes }]` |
| `minigame` | `game`(`minigame.start`로 보낼 id), `demo`(짧은 시연 장면), `minutes`, `controls` |
| `note_template` | `template`, `file`, `paper` |
| `theme` | `colors`, `file`, `options` 가운데 하나 |
| `room_pack` | `scene`, `manifest`, `builtin` 가운데 하나. `camera`, `light` |
| `voice` | `voice`, `origin`, `sample`(소리 파일), `sample_text` |

살피기:

```powershell
& C:/Applications/Godot_v4.8-stable_win64/godot_console.exe --headless --path modules/market/dev -s res://modules/market/schema/validate.gd -- D:/폴더/경로
```

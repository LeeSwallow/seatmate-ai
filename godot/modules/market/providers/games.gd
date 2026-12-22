extends "builtin.gd"
## 미니게임 모듈의 게임을 마켓 항목으로 보여 준다. 게임 폴더에 manifest.json만 있으면 여기에도 저절로 나온다.
## 앱과 함께 온 게임만 올린다. 사용자가 넣은 게임은 코드가 들어 있어 미니게임 화면에서만 다룬다.

const REGISTRY := "res://modules/minigames/core/registry.gd"
const HOME := "res://modules/minigames/games"


func discover(catalog: RefCounted) -> void:
	if not ResourceLoader.exists(REGISTRY):
		return
	var games: RefCounted = load(REGISTRY).new()
	games.scan([HOME])
	for id: String in games.games:
		var m: Dictionary = games.games[id]
		var item := {
			"schema": "seatmate.item/1", "id": "minigame." + id, "kind": "minigame", "version": m.get("version", "1.0.0"),
			"name": m.name, "summary": m.about, "description": "\n".join(m.how), "price": 0,
			"tags": ["%d분" % ceili(m.minutes)] + m.controls.map(func(c: String) -> String: return games.CONTROLS[c]),
			"collections": ["rest"],
			"credits": [{"name": "SeatMate", "role": "만듦"}],
			"license": {"name": str(m.get("license", "직접 만듦")), "commercial": true, "modify": true, "redistribute": true},
			"payload": {"game": id, "minutes": m.minutes, "controls": m.controls},
		}
		if m.has("released"):
			item.released = m.released
		if m.get("keys", "") != "":
			item.description += "\n키보드: " + m.keys
		catalog.add(item, m.folder)

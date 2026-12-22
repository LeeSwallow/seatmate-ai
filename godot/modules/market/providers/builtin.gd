extends "provider.gd"
## 마켓이 처음부터 가진 갈래별 미리보기. 모듈이 자기 것을 건네면 그것으로 바뀐다.

const VIEWS := {
	"outfit": "../preview/doll_preview.gd", "character": "../preview/doll_preview.gd",
	"motion_pack": "../preview/doll_preview.gd", "expression_pack": "../preview/doll_preview.gd",
	"minigame": "../preview/game_preview.gd", "note_template": "../preview/note_preview.gd",
	"theme": "../preview/theme_preview.gd", "room_pack": "../preview/room_preview.gd", "voice": "../preview/voice_preview.gd",
}


# 다른 모듈의 자료를 읽어 항목으로 바꾸는 것
const FEEDS := {"minigame": "games.gd", "note_template": "notes.gd"}


static func all(feeds := true) -> Array:
	var out := []
	for k: String in VIEWS:
		var p: RefCounted = load("res://modules/market/providers/" + FEEDS[k]).new() if feeds and FEEDS.has(k) else new()
		p.kind = k
		out.append(p)
	return out


func preview(_entry: Dictionary) -> Preview:
	var home := (get_script() as Script).resource_path.get_base_dir()
	return (load(home.path_join(VIEWS[kind]).simplify_path()) as Script).new()


func facts(entry: Dictionary) -> Array:
	var p: Dictionary = entry.item.payload
	match kind:
		"character":
			return [["나이", "%d살" % p.age], ["키", "%dcm" % p.height_cm if p.has("height_cm") else ""]]
		"motion_pack":
			return [["동작", "%d가지" % p.motions.size()]]
		"expression_pack":
			return [["표정", "%d가지" % p.expressions.size()]]
		"minigame":
			var names := {"mouse": "마우스", "keyboard": "키보드", "pen": "펜"}
			return [["걸리는 시간", "%s분쯤" % String.num(p.minutes, 1).trim_suffix(".0") if p.has("minutes") else ""], ["조작", ", ".join(p.get("controls", []).map(func(c: String) -> String: return names[c]))]]
	return []

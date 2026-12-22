extends "res://modules/market/providers/provider.gd"
## 마켓의 "옷" 갈래를 옷장에 잇는다. 옷장 모듈이 마켓이 있을 때만 불러 bus로 건넨다(wardrobe_module.gd의 _provide).
## wear.json으로 만든 옷은 옷장의 dresser로 입혀 보이고, 그림만 바꾸는 옷과 기본 옷은 마켓의 인형이 그대로 보인다.

const Plans := preload("../core/plans.gd")
const Closet := preload("../core/closet.gd")
const FITTING := "fitting_preview.gd"
const PARTS := { torso = "몸통", arm_l = "왼팔", arm_r = "오른팔", leg_l = "왼다리", leg_r = "오른다리" }


func _init() -> void:
	kind = "outfit"


func preview(_entry: Dictionary) -> Preview:
	var home := (get_script() as Script).resource_path.get_base_dir()
	return (load(home.path_join(FITTING)) as Script).new()


## 자세히 보기에 덮는 부위와 함께 입는 옷을 보여 준다
func facts(entry: Dictionary) -> Array:
	var payload := Plans.payload_of(entry)
	if not payload.has("manifest"):
		return []
	var wear := Closet.read(Plans.resolve(str(entry.get("folder", "")), str(payload.manifest)).get_base_dir())
	if wear.is_empty():
		return []
	var parts := Closet.covered_parts(wear).map(func(p: String) -> String: return PARTS.get(p, p))
	var out := [["덮는 곳", ", ".join(parts)]]
	var with: Array = payload.get("x-with", [])
	if not with.is_empty():
		out.append(["함께 입는 옷", "%d벌" % with.size()])
	if wear.get("size") is Dictionary and wear.size.has("triangles"):
		out.append(["면", "%d개" % int(wear.size.triangles)])
	return out

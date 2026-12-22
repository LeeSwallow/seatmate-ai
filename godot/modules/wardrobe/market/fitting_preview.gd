extends "res://modules/market/preview/doll_preview.gd"
## 마켓의 옷 미리보기. wear.json으로 만든 옷은 옷장의 dresser로 입히고, 함께 입는 옷(x-with)도 같이 입는다.
## 마켓의 인형(doll.gd)은 옷 GLB를 뼈대에 그냥 옮겨 붙여서, 쉼 자세가 돌아간 VRM 뼈대에서는 옷이 틀어진다.
## 그림만 바꾸는 옷, 기본 옷, "지금 옷과 비교"에서 고른 옷이 그런 옷이 아니면 인형이 그대로 입힌다.
## 닫으면(end) 입힌 것을 모두 놓는다. 본 앱의 하린은 건드리지 않는다(인형은 따로 만든 사본이다).

const Plans := preload("../core/plans.gd")
const Dresser := preload("../core/dresser.gd")

var plans := Plans.new()
var dresser: Dresser
var plan: Dictionary = {}


## 옷장이 입히는 옷인가
static func fits_wardrobe(outfit: Dictionary) -> bool:
	return not outfit.is_empty() and Plans.payload_of(outfit).has("manifest")


func _outfit() -> Dictionary:
	var o := super._outfit()
	return {} if fits_wardrobe(o) else o


func _paths() -> Array:
	var out := super._paths()
	if fits_wardrobe(entry):
		plan = _plan_of(entry, _variant)
		if not plan.has("error"):
			out.append_array(Plans.paths(plan))
	return out


func _build(found: Dictionary) -> String:
	var wrong := super._build(found)
	if wrong != "" or not fits_wardrobe(entry):
		return wrong
	if plan.has("error"):
		return plan.error
	dresser = Dresser.new()
	dresser.name = "Dresser"
	doll.add_child(dresser)
	if not dresser.setup(doll.skeleton):
		return "옷을 입힐 몸을 찾지 못했습니다"
	return _dress(plan, found)


func put(id: String, value: Variant) -> void:
	if dresser == null or not id in ["variant", "compare"]:
		super.put(id, value)
		return
	match id:
		"variant":
			_variant = value
			if not _compare:
				_wear_any(entry, value)
		"compare":
			_compare = value
			_wear_any(kit.outfit if value else entry, "" if value else _variant)
	controls_changed.emit()


# 갈아입을 파일이 이미 있으면 바로, 없으면 불러온 뒤 입힌다. 부르는 동안에는 입던 옷을 그대로 둔다
func _wear_any(outfit: Dictionary, variant: String) -> void:
	if _side:
		_side.cancel()
		_side = null
	if not fits_wardrobe(outfit):
		dresser.dress({})
		_wear(outfit, variant)
		return
	var next := _plan_of(outfit, variant)
	if next.has("error"):
		push_warning("옷장 미리보기: " + str(next.error))
		return
	var need := Plans.paths(next)
	if need.all(func(p: String) -> bool: return _found.has(p)):
		doll.dress({}, _found)
		_dress(next, _found)
		return
	_side = kit.loader.load_all(need)
	_side.done.connect(func(more: Dictionary) -> void:
		_side = null
		if ended:
			return
		_found.merge(more)
		doll.dress({}, _found)
		_dress(next, _found))
	_side.failed.connect(func(_m: String) -> void: _side = null)


func _dress(what: Dictionary, found: Dictionary) -> String:
	var made := Plans.assemble(what, found)
	if made.has("error"):
		dresser.dress({})
		return made.error
	dresser.dress(made.set)
	return ""


func _plan_of(outfit: Dictionary, variant: String) -> Dictionary:
	return plans.of_entry({ id = outfit.id, folder = outfit.get("folder", ""), payload = Plans.payload_of(outfit), variant = variant })


func _release() -> void:
	if dresser:
		dresser.release()
	super._release()

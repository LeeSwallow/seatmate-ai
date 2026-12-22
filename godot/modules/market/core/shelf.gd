extends RefCounted
## 연 것, 쓰는 것, 찜한 것, 포인트를 기억한다. 저장은 ctx.store의 "market" 한 칸만 쓴다.
## { version, owned: { id: { at, price } }, used: { 갈래: id 또는 [id] }, seen: { id: at }, liked: [id], points }

const ID := "market"
const VERSION := 1
## 예전 웹 앱의 설정(companion-ui)에 있던 옷 이름
const OLD_OUTFITS := {"cardigan": "outfit.cardigan", "office": "outfit.office", "campus": "outfit.campus"}

var data: Dictionary = {}
var _store: Variant
var _kinds: Dictionary


func _init(store: Variant, kinds: Dictionary) -> void:
	_store = store
	_kinds = kinds
	var saved: Variant = store.read(ID) if store else null
	data = upgrade(saved if saved is Dictionary else {})


## 어떤 판이든 지금 판으로 바꾼다. 모르는 값은 남긴다.
static func upgrade(saved: Dictionary) -> Dictionary:
	var out := saved.duplicate(true)
	var from: int = int(saved.version) if saved.get("version") is float or saved.get("version") is int else 0
	if from == 0:
		out = _from_web(out)
	# 더 새로운 판이 저장한 것이면 판 번호를 낮추지 않는다. 아는 값만 읽고 나머지는 그대로 돌려놓는다
	out.version = maxi(from, VERSION)
	out.owned = _owned(out.get("owned"))
	out.used = out.get("used") if out.get("used") is Dictionary else {}
	out.seen = out.get("seen") if out.get("seen") is Dictionary else {}
	out.liked = out.get("liked") if out.get("liked") is Array else []
	out.points = maxi(0, int(out.get("points", 0))) if out.get("points", 0) is float or out.get("points", 0) is int else 0
	return out


# 웹 앱의 설정 { outfit: "campus", hair: "brown", ... }에서 입던 옷을 이어받는다
static func _from_web(old: Dictionary) -> Dictionary:
	var name: Variant = old.get("outfit")
	if name is String and OLD_OUTFITS.has(name):
		var owned: Dictionary = _owned(old.get("owned"))
		for id: String in OLD_OUTFITS.values():
			if not owned.has(id):
				owned[id] = {"at": 0, "price": 0}
		old.owned = owned
		var used: Dictionary = old.get("used") if old.get("used") is Dictionary else {}
		used["outfit"] = OLD_OUTFITS[name]
		old.used = used
	return old


static func _owned(value: Variant) -> Dictionary:
	var out := {}
	if value is Dictionary:
		for id: String in value:
			out[id] = value[id] if value[id] is Dictionary else {"at": 0, "price": 0}
	elif value is Array: # 손으로 적은 목록도 읽는다
		for id: Variant in value:
			if id is String:
				out[id] = {"at": 0, "price": 0}
	return out


func save() -> void:
	if _store:
		_store.write(ID, data)


# ── 연 것 ──
func owns(id: String) -> bool:
	return data.owned.has(id) or id in defaults()


## 처음부터 열려 있는 것
func defaults() -> Array:
	return _kinds.values().map(func(k: Dictionary) -> String: return k.get("default", "")).filter(func(id: String) -> bool: return id != "")


# ── 쓰는 것 ──
func used(kind: String) -> Array:
	var now: Variant = data.used.get(kind)
	if now is Array:
		return now.duplicate()
	if now is String and now != "":
		return [now]
	var base: String = _kinds.get(kind, {}).get("default", "")
	return [base] if base != "" else []


func uses(kind: String, id: String) -> bool:
	return id in used(kind)


func set_used(kind: String, ids: Array) -> void:
	if _kinds.get(kind, {}).get("mode") == "many":
		data.used[kind] = ids.duplicate()
	else:
		data.used[kind] = ids[0] if not ids.is_empty() else ""


# ── 찜과 본 것 ──
func likes(id: String) -> bool:
	return id in data.liked


func toggle_like(id: String) -> bool:
	if id in data.liked:
		data.liked.erase(id)
	else:
		data.liked.append(id)
	save()
	return id in data.liked


func saw(id: String, at: int) -> void:
	if not data.seen.has(id):
		data.seen[id] = at
		save()

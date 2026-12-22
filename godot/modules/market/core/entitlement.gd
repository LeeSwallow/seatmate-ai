extends RefCounted
## 열 수 있는지 정하는 곳은 여기 하나뿐이다. 화면도 모듈도 값과 free_mode를 직접 보지 않는다.
## 호감도, 단계, 날짜로 잠그지 않는다. 실제 돈을 받지 않는다.

const Korean := preload("korean.gd")

var free_mode := true
var _catalog: RefCounted
var _shelf: RefCounted
var _now: Callable


func _init(catalog: RefCounted, shelf: RefCounted, free: bool, now: Callable) -> void:
	_catalog = catalog
	_shelf = shelf
	free_mode = free
	_now = now


## state: owned(연 것), open(바로 열 수 있음), short(포인트 모자람), missing(없는 항목)
func check(id: String) -> Dictionary:
	var entry: Dictionary = _catalog.get_entry(id)
	if entry.is_empty():
		return {"state": "missing", "price": 0, "label": "없는 항목", "can_open": false}
	if _shelf.owns(id):
		return {"state": "owned", "price": 0, "label": "연 항목", "can_open": false}
	var price := 0 if free_mode else int(entry.item.get("price", 0))
	if price > int(_shelf.data.points):
		return {"state": "short", "price": price, "label": "%d포인트" % price, "can_open": false, "short_by": price - int(_shelf.data.points)}
	return {"state": "open", "price": price, "label": "무료" if price == 0 else "%d포인트" % price, "can_open": true}


func open(id: String) -> Dictionary:
	var now := check(id)
	match now.state:
		"owned":
			return {"ok": true, "message": "이미 연 항목입니다", "fresh": false}
		"open":
			_shelf.data.points = int(_shelf.data.points) - int(now.price)
			_shelf.data.owned[id] = {"at": _now.call(), "price": now.price}
			_shelf.save()
			return {"ok": true, "message": "%s 열었습니다" % Korean.with(_catalog.get_entry(id).item.name, "을", "를"), "fresh": true}
		"short":
			return {"ok": false, "message": "포인트가 %d점 모자랍니다" % now.short_by, "fresh": false}
	return {"ok": false, "message": "없는 항목입니다", "fresh": false}


## 방금 연 것을 되돌린다. 낸 포인트도 돌려준다.
func take_back(id: String) -> bool:
	if not _shelf.data.owned.has(id):
		return false
	_shelf.data.points = int(_shelf.data.points) + int(_shelf.data.owned[id].get("price", 0))
	_shelf.data.owned.erase(id)
	_shelf.save()
	return true

extends RefCounted
## 어느 날 어떤 게임을 할지 정한다. 모두 한 번씩 돌고 나서 다시 섞고, 이틀 이어서 같은 게임이 나오지 않는다.
## 날짜와 게임 목록만으로 정해지므로 저장하지 않아도 같은 답이 나온다.

const Day := preload("day_kit.gd")
const Seed := preload("seed_kit.gd")


static func game_for(day: String, ids: Array) -> String:
	if ids.is_empty():
		return ""
	var list := ids.duplicate()
	list.sort() # 폴더를 읽는 순서가 달라져도 같게
	var n := list.size()
	var at := Day.ordinal(day)
	if n <= 2:
		return list[posmod(at, n)]
	return _order(floori(at / float(n)), list)[posmod(at, n)]


static func _order(cycle: int, list: Array) -> Array:
	var now := _shuffle(cycle, list)
	if now[0] == _shuffle(cycle - 1, list).back(): # 바꾸는 것은 앞의 둘뿐이라 마지막은 그대로다
		var keep: Variant = now[0]
		now[0] = now[1]
		now[1] = keep
	return now


static func _shuffle(cycle: int, list: Array) -> Array:
	return Seed.new(Seed.hash_of("%d %s" % [cycle, ",".join(list)])).shuffled(list)


## 다음 난이도. 두 번 이어서 아주 잘하면 하나 올리고, 어려워하면 하나 내린다. 사용자가 직접 고르면 그것을 따른다
static func next_level(level: int, outcome: String, last: String) -> int:
	if outcome == "great" and last == "great":
		return mini(3, level + 1)
	return maxi(1, level - 1) if outcome == "done" else level

extends RefCounted
## 펼친 페이지 하나. 획과 글상자를 들고, 되돌리기를 맡는다. 저장과 화면은 모른다.
## 획은 고치지 않고 통째로 바꾼다. 그래서 되돌리기는 바꾼 것을 거꾸로 바꾸는 일이다.

const Stroke := preload("stroke.gd")
const InkMath := preload("ink_math.gd")
const Codec := preload("ink_codec.gd")

## 묶음 하나에 담는 획의 수. 그리기, 저장, 지우기가 모두 이 단위로 일어난다.
const GROUP := 64
const CELL := 160.0
const HISTORY := 200

signal ink_changed(removed: Array[Stroke], added: Array[Stroke]) ## 화면이 듣는다
signal ink_logged(removed: Array[Stroke], added: Array[Stroke]) ## 저장이 듣는다. 지우개질은 손을 뗄 때 한 번만 난다
signal blocks_changed
signal history_changed


## 이어서 쓴 획의 묶음.
class Group extends RefCounted:
	var strokes: Array[Stroke] = []
	var marker := false
	var blob := PackedByteArray() # 저장할 모양. 비어 있으면 다시 만든다
	var box := Rect2()
	var fresh := false # 그릴 모양이 최신인가

	func touch() -> void:
		blob = PackedByteArray()
		fresh = false
		box = Rect2()
		for s in strokes:
			box = s.box if box.size == Vector2.ZERO else box.merge(s.box)


var id := ""
var size := Vector2(2100, 2970)
var template := "ruled"
var strokes: Dictionary[int, Stroke] = {}
var blocks: Array[Dictionary] = []
var groups: Array[Group] = []
var unknown: Array[Dictionary] = [] # 뜻을 모르는 저장 묶음
var extra := {}
var damaged := false

var _home: Dictionary[int, Group] = {}
var _grid: Dictionary[Vector2i, Array] = {}
var _next_id := 1
var _next_order := 1
var _undo: Array[Dictionary] = []
var _redo: Array[Dictionary] = []
var _stamp := 0


func new_id() -> int:
	_next_id += 1
	return _next_id - 1


func next_order() -> int:
	return _next_order


## 새 획을 더한다. 그릴 모양은 미리 만들어져 있어야 한다.
func add(list: Array[Stroke], label := "획") -> void:
	for s in list:
		s.id = new_id()
		if s.order == 0:
			s.order = _next_order
			_next_order += 1
	replace([], list, label)


func remove(list: Array[Stroke], label := "지우기") -> void:
	replace(list, [], label)


## 지운 것과 더한 것을 한 번에 바꾸고 되돌리기에 남긴다.
func replace(gone: Array[Stroke], came: Array[Stroke], label: String) -> void:
	if gone.is_empty() and came.is_empty():
		return
	for s in came:
		if s.id == 0:
			s.id = new_id()
	_swap(gone, came)
	remember(gone, came, label)


## 지우개처럼 여러 번에 나눠 바꾸는 일을 되돌리기 한 번으로 묶는다.
func replace_quietly(gone: Array[Stroke], came: Array[Stroke]) -> void:
	for s in came:
		if s.id == 0:
			s.id = new_id()
	_swap(gone, came)


func remember(gone: Array[Stroke], came: Array[Stroke], label: String) -> void:
	if not gone.is_empty() or not came.is_empty():
		ink_logged.emit(gone, came)
		_remember({"label": label, "gone": gone, "came": came})


func set_blocks(next: Array[Dictionary], label := "글") -> void:
	var was := blocks
	blocks = next
	blocks_changed.emit()
	# 글을 이어서 칠 때는 되돌리기 하나로 모은다
	if label == "입력" and not _undo.is_empty() and _undo[-1].label == "입력":
		_undo[-1].blocks_after = next
		_redo.clear()
		history_changed.emit()
		return
	_remember({"label": label, "gone": [] as Array[Stroke], "came": [] as Array[Stroke], "blocks_before": was, "blocks_after": next})


## 글상자와 획을 한 번에 바꾼다(올가미로 함께 옮길 때).
func replace_all(gone: Array[Stroke], came: Array[Stroke], next: Array[Dictionary], label: String) -> void:
	for s in came:
		if s.id == 0:
			s.id = new_id()
	var was := blocks
	blocks = next
	_swap(gone, came)
	if not gone.is_empty() or not came.is_empty():
		ink_logged.emit(gone, came)
	blocks_changed.emit()
	_remember({"label": label, "gone": gone, "came": came, "blocks_before": was, "blocks_after": next})


func _remember(step: Dictionary) -> void:
	_undo.append(step)
	if _undo.size() > HISTORY:
		_undo.pop_front()
	_redo.clear()
	history_changed.emit()


## 이어 치던 글을 여기서 끊는다.
func seal() -> void:
	if not _undo.is_empty() and _undo[-1].label == "입력":
		_undo[-1].label = "글"


func can_undo() -> bool:
	return not _undo.is_empty()


func can_redo() -> bool:
	return not _redo.is_empty()


func undo() -> void:
	if _undo.is_empty():
		return
	var step: Dictionary = _undo.pop_back()
	_redo.append(step)
	_swap(step.came, step.gone)
	if not step.gone.is_empty() or not step.came.is_empty():
		ink_logged.emit(step.came, step.gone)
	if step.has("blocks_before"):
		blocks = step.blocks_before
		blocks_changed.emit()
	history_changed.emit()


func redo() -> void:
	if _redo.is_empty():
		return
	var step: Dictionary = _redo.pop_back()
	_undo.append(step)
	_swap(step.gone, step.came)
	if not step.gone.is_empty() or not step.came.is_empty():
		ink_logged.emit(step.gone, step.came)
	if step.has("blocks_after"):
		blocks = step.blocks_after
		blocks_changed.emit()
	history_changed.emit()


func _swap(gone: Array[Stroke], came: Array[Stroke]) -> void:
	if gone.is_empty() and came.is_empty():
		return
	var touched: Dictionary[Group, bool] = {}
	for s in gone:
		var g: Group = _home.get(s.id)
		if g == null:
			continue
		g.strokes.remove_at(_find(g, s.id))
		touched[g] = true
		_home.erase(s.id)
		_index(strokes[s.id], false)
		strokes.erase(s.id)
	for s in came:
		var g := _group_for(s)
		g.strokes.insert(g.strokes.bsearch_custom(s, _before), s)
		touched[g] = true
		_place(s, g)
	for g in touched:
		if g.strokes.is_empty():
			groups.erase(g)
		elif g.strokes.size() > GROUP * 2:
			_halve(g)
		g.touch()
	ink_changed.emit(gone, came)


func _find(g: Group, want: int) -> int:
	for i in g.strokes.size():
		if g.strokes[i].id == want:
			return i
	return -1


func _place(s: Stroke, g: Group) -> void:
	strokes[s.id] = s
	_home[s.id] = g
	_index(s, true)
	_next_id = maxi(_next_id, s.id + 1)
	_next_order = maxi(_next_order, s.order + 1)


static func _before(a: Stroke, b: Stroke) -> bool:
	return a.order < b.order or (a.order == b.order and a.id < b.id)


func _group_for(s: Stroke) -> Group:
	var marker := s.is_marker()
	var at := groups.size()
	for i in range(groups.size() - 1, -1, -1):
		var g := groups[i]
		if g.marker != marker:
			continue
		if g.strokes.is_empty() or not _before(s, g.strokes[0]):
			if g.strokes.size() >= GROUP and not g.strokes.is_empty() and _before(g.strokes[-1], s):
				break # 가득 찬 마지막 묶음 뒤에는 새 묶음을 만든다
			return g
		at = i
	var made := Group.new()
	made.marker = marker
	groups.insert(at, made)
	return made


func _halve(g: Group) -> void:
	@warning_ignore("integer_division")
	var half := g.strokes.size() / 2
	var tail := Group.new()
	tail.marker = g.marker
	tail.strokes = g.strokes.slice(half)
	g.strokes = g.strokes.slice(0, half)
	for s in tail.strokes:
		_home[s.id] = tail
	groups.insert(groups.find(g) + 1, tail)
	tail.touch()


# 획이 놓인 칸. 지우개와 올가미가 가까운 획만 보게 한다
func _index(s: Stroke, add_it: bool) -> void:
	var from := Vector2i((s.box.position / CELL).floor())
	var to := Vector2i((s.box.end / CELL).floor())
	for y in range(from.y, to.y + 1):
		for x in range(from.x, to.x + 1):
			var at := Vector2i(x, y)
			if add_it:
				if not _grid.has(at):
					_grid[at] = []
				_grid[at].append(s)
			elif _grid.has(at):
				_grid[at].erase(s)


func near(area: Rect2) -> Array[Stroke]:
	_stamp += 1
	var out: Array[Stroke] = []
	var from := Vector2i((area.position / CELL).floor())
	var to := Vector2i((area.end / CELL).floor())
	for y in range(from.y, to.y + 1):
		for x in range(from.x, to.x + 1):
			for s: Stroke in _grid.get(Vector2i(x, y), []):
				if s.stamp != _stamp and s.box.intersects(area, true):
					s.stamp = _stamp
					out.append(s)
	return out


## 저장본의 묶음 하나를 그대로 넣는다. 저장할 모양(blob)도 그대로 두어 다시 만들지 않는다.
func take_group(list: Array[Stroke], blob: PackedByteArray) -> void:
	if list.is_empty():
		return
	for s in list:
		if strokes.has(s.id):
			take(list)
			return
	var g := Group.new()
	g.marker = list[0].is_marker()
	g.strokes = list
	groups.append(g)
	for s in list:
		_place(s, g)
	g.touch()
	g.blob = blob


## 저장본에서 읽은 획을 낱개로 넣는다. 되돌리기에 남기지 않는다.
func take(list: Array[Stroke]) -> void:
	list.sort_custom(_before)
	for s in list:
		if strokes.has(s.id):
			continue
		var g := _group_for(s)
		g.strokes.insert(g.strokes.bsearch_custom(s, _before), s)
		_place(s, g)
		g.touch()


func drop(ids: Array) -> void:
	for raw: Variant in ids:
		var s: Stroke = strokes.get(int(raw))
		if s == null:
			continue
		var g := _home[s.id]
		g.strokes.remove_at(_find(g, s.id))
		_home.erase(s.id)
		_index(s, false)
		strokes.erase(s.id)
		if g.strokes.is_empty():
			groups.erase(g)
		else:
			g.touch()


func bounds() -> Rect2:
	var out := Rect2()
	for g in groups:
		if g.box.size != Vector2.ZERO:
			out = g.box if out.size == Vector2.ZERO else out.merge(g.box)
	return out


func plain_text() -> String:
	return "\n".join(blocks.map(func(b: Dictionary) -> String: return b.get("text", "")))

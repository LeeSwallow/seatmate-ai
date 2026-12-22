extends Control
## 미리보기 하나. 순서는 begin → (shown 또는 failed) → end이고, end 뒤에는 아무것도 들고 있지 않는다.
## kit: { loader, ctx(사본만 읽히는 가짜), catalog, character(지금 캐릭터 entry), outfit(지금 옷 entry), motion(움직여도 되는지), one_bytes }

signal shown
signal failed(message: String)
signal controls_changed

const Memory := preload("../core/memory.gd")
const Validator := preload("../schema/validator.gd")

var entry: Dictionary = {}
var kit: Dictionary = {}
var ready_now := false
var ended := false
var _ticket: RefCounted


## 이을 때 고칠 곳 1: 불러올 파일의 경로
func _paths() -> Array:
	return []


## 이을 때 고칠 곳 2: 불러온 것으로 화면을 만든다. 틀리면 까닭을 글로 돌려준다
func _build(_found: Dictionary) -> String:
	return ""


## 이을 때 고칠 곳 3: 놓을 것이 더 있으면 여기에서 놓는다
func _release() -> void:
	pass


## 고를 수 있는 것. [{ id, label, type: "choice"|"action"|"toggle", items: [{ id, label, swatch }], value }]
func controls() -> Array[Dictionary]:
	return []


func put(_id: String, _value: Variant) -> void:
	pass


func begin(the_entry: Dictionary, the_kit: Dictionary) -> void:
	entry = the_entry
	kit = the_kit
	var paths := _paths()
	if paths.is_empty():
		_finish.call_deferred({})
		return
	_ticket = kit.loader.load_all(paths)
	_ticket.done.connect(_finish)
	_ticket.failed.connect(func(m: String) -> void:
		if not ended:
			failed.emit(m))


func progress() -> float:
	return _ticket.progress if _ticket else 1.0


func _finish(found: Dictionary) -> void:
	if ended:
		return
	var wrong := _build(found)
	_ticket = null
	if wrong != "":
		failed.emit(wrong)
		return
	ready_now = true
	shown.emit()


func bytes() -> int:
	return Memory.of_node(self)


## 항목에 적힌 파일의 온전한 경로
func file(name: String) -> String:
	return Validator.resolve(entry.folder, name)


func end() -> void:
	if ended:
		return
	ended = true
	ready_now = false
	if _ticket:
		_ticket.cancel()
		_ticket = null
	_release()
	kit = {}
	queue_free()

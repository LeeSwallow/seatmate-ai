extends RefCounted
## 대답을 만드는 곳의 약속. 준비된 대사, 내 컴퓨터의 AI, Claude API가 모두 이것을 지킨다.
## 새로운 곳을 더하려면 이 파일을 잇고 chat_module.gd의 PROVIDERS에 한 줄을 더한다.

const Words := preload("../core/words.gd")

var options: Dictionary = {} # 설정의 chat 칸과 { place, level }
var host: Node # 통신에 쓸 노드를 붙일 곳


## 지금 쓸 수 없는 까닭. 쓸 수 있으면 &""
func missing() -> StringName:
	return &""


## turns: [{ role: "user"|"assistant", text }]. 마지막은 사용자의 말이다
## { ok = true, safety, beats } 또는 { ok = false, error }
func reply(_turns: Array, _state: String) -> Dictionary:
	return { ok = false, error = &"no_reply" }


## 연결만 확인한다. 돈이 들지 않아야 한다. 되면 &"", 안 되면 까닭
func test() -> StringName:
	return missing()


func cancel() -> void:
	pass

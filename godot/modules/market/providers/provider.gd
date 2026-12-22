extends RefCounted
## 갈래 하나를 마켓에 잇는 약속. 모듈은 이 파일을 이어 만들고 bus로 건넨다.
##   ctx.bus.publish(&"market.provide", { provider = MyProvider.new() })
## 마켓을 여는 때에 맞추려면 "market.ask_providers"를 듣고 그때 건넨다.

const Preview := preload("../preview/preview.gd")

var kind := ""


## 모듈이 가진 것을 항목으로 바꿔 catalog.add(item, folder)로 넣는다. item.json이 따로 있으면 하지 않아도 된다.
func discover(_catalog: RefCounted) -> void:
	pass


## 미리보기 하나를 만든다. 아직 아무것도 불러오지 않는다. 불러오기는 preview.begin()에서 한다.
func preview(_entry: Dictionary) -> Preview:
	return null


## 쓸 때 bus로 보낼 추가 내용. 보내는 일은 마켓이 한다.
func use_data(_entry: Dictionary) -> Dictionary:
	return {}


## 자세히 보기에 더 보여 줄 줄. [[이름, 내용], ...]
func facts(_entry: Dictionary) -> Array:
	return []

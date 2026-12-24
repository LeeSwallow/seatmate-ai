extends Node
## 켜고 끄는 값들을 기억한다. 바꾸는 쪽은 settings.set을, 쓰는 쪽은 settings.changed나 ctx.settings를 본다.
##   bus.publish(&"settings.set", { voice = { on = false } })   준 칸만 바꾼다
## API 키는 여기에 두지 않는다. 화면이 Platform.Secrets에 따로 넣고, 이 파일과 소식에는 나타나지 않는다.

const ID := "settings"
const VERSION := 1
const DEFAULTS := {
	chat = { provider = "scripted", local_url = "http://127.0.0.1:8080", local_model = "", claude_model = "claude-opus-5-6" },
	voice = { on = true, volume = 0.8 },
	view = { quality = "auto" },
}
## 정해진 값만 되는 칸
const CHOICES := {
	"chat.provider": ["scripted", "local", "claude"],
	"chat.claude_model": ["claude-opus-5-6", "claude-sonnet-5-6", "claude-haiku-5-5"],
	"view.quality": ["auto", "high", "low"],
}

var values := {}
var _ctx: Dictionary = {}


func setup(ctx: Dictionary) -> void:
	_ctx = ctx
	var saved: Variant = ctx.store.read(ID) if ctx.get("store") else {}
	values = clean(saved if saved is Dictionary else {})
	_share()
	ctx.bus.subscribe(&"settings.set", _on_set)


func teardown() -> void:
	if _ctx:
		_ctx.bus.unsubscribe(&"settings.set", _on_set)
	_ctx = {}


## 저장된 값에서 쓸 수 있는 것만 고르고, 모르는 값은 그대로 남긴다. 더 새로운 앱에서 쓰던 파일도 잃지 않는다
static func clean(saved: Dictionary) -> Dictionary:
	var out := saved.duplicate(true)
	out.version = maxi(VERSION, int(saved.version)) if saved.get("version") is float or saved.get("version") is int else VERSION
	for part: String in DEFAULTS:
		var given: Dictionary = saved[part] if saved.get(part) is Dictionary else {}
		var box: Dictionary = given.duplicate(true)
		for key: String in DEFAULTS[part]:
			var basic: Variant = DEFAULTS[part][key]
			var value: Variant = given.get(key)
			var allowed: Array = CHOICES.get("%s.%s" % [part, key], [])
			if basic is float:
				box[key] = clampf(value, 0.0, 1.0) if (value is float or value is int) and is_finite(value) else basic
			elif typeof(value) != typeof(basic) or (allowed and value not in allowed):
				box[key] = basic
			elif value is String:
				box[key] = value.strip_edges().left(300)
		out[part] = box
	return out


func _on_set(patch: Dictionary) -> void:
	var next := values.duplicate(true)
	for part: String in patch:
		if DEFAULTS.has(part) and patch[part] is Dictionary:
			next[part].merge(patch[part], true)
	next = clean(next)
	if next == values:
		return
	values = next
	if _ctx.get("store"):
		_ctx.store.write(ID, values)
	_share()
	_ctx.bus.publish(&"settings.changed", values.duplicate(true))


## ctx.settings는 모듈이 함께 보는 사전 하나다. 통째로 바꾸지 않고 안을 채운다
func _share() -> void:
	if _ctx.get("settings") is Dictionary:
		_ctx.settings.merge(values.duplicate(true), true)

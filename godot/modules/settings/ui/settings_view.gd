extends VBoxContainer
## 설정 화면. 바꾸면 바로 적용되고 저장된다. 앱은 이것을 옆에서 나오는 판에 넣는다.

const UI := preload("../../theme/ui.gd")
const Platform := preload("../../platform/platform.gd")

const PROVIDERS := ["scripted", "local", "claude"]
const ABOUT := {
	"scripted": "AI 없이 미리 적어 둔 말로 대답해요. 인터넷을 쓰지 않아요.",
	"local": "내 컴퓨터에 켜 둔 AI가 대답해요. llama.cpp, Ollama, LM Studio를 쓸 수 있고, 대화가 밖으로 나가지 않아요.",
	"claude": "Anthropic의 AI가 대답해요. 대화와 할 일 목록이 Anthropic으로 가고, 요금은 내 API 계정에서 나가요.",
}
const MODELS := { "claude-opus-5-6": "Opus 5.6", "claude-sonnet-5-6": "Sonnet 5.6", "claude-haiku-5-5": "Haiku 5.5" }
const QUALITIES := ["auto", "high", "low"]
const SECRET := "claude"

var _ctx: Dictionary
var _about: Label
var _local: Control
var _claude: Control
var _key: LineEdit
var _key_state: Label
var _forget: Button
var _try: Button
var _result: Label
var _volume: Control


func start(ctx: Dictionary) -> Control:
	_ctx = ctx
	add_theme_constant_override("separation", 22)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_talk(ctx.settings.chat)
	_voice(ctx.settings.voice)
	_view(ctx.settings.view)
	ctx.bus.subscribe(&"chat.tested", _on_tested)
	return self


func _exit_tree() -> void:
	if _ctx:
		_ctx.bus.unsubscribe(&"chat.tested", _on_tested)


func _put(part: String, patch: Dictionary) -> void:
	_ctx.bus.publish(&"settings.set", { part: patch })


# ---------- 대화 ----------
func _talk(chat: Dictionary) -> void:
	add_child(UI.label("하린과 대화", &"Heading"))
	var pick := UI.Segmented.new(["AI 끄기", "내 컴퓨터 AI", "Claude API"], PROVIDERS.find(chat.provider))
	pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pick.chosen.connect(func(i: int) -> void:
		_put("chat", { provider = PROVIDERS[i] })
		_result.text = ""
		_show(PROVIDERS[i]))
	add_child(pick)
	_about = UI.label("", &"Small", true)
	add_child(_about)

	_local = UI.column(8)
	var url := UI.field("예: http://127.0.0.1:8080" if Platform.here().can(Platform.SERVERS) else "예: http://192.168.0.10:8080", chat.local_url)
	url.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_URL
	_keep(url, "local_url")
	var model := UI.field("Ollama는 꼭 적어요. 예: gemma3:12b", chat.local_model)
	_keep(model, "local_model")
	for one: Array in [["주소", url], ["모델 이름", model]]:
		one[1].accessibility_name = one[0]
		_local.add_child(UI.label(one[0], &"Strong"))
		_local.add_child(one[1])
	if not Platform.here().can(Platform.SERVERS):
		_local.add_child(UI.label("이 기기에서는 AI를 직접 켤 수 없어요. 같은 와이파이에 있는 컴퓨터의 주소를 적어 주세요.", &"Small", true))
	add_child(_local)

	_claude = UI.column(8)
	var names := MODELS.keys()
	var which := UI.Segmented.new(MODELS.values(), names.find(chat.claude_model))
	which.chosen.connect(func(i: int) -> void: _put("chat", { claude_model = names[i] }))
	_claude.add_child(UI.label("모델", &"Strong"))
	_claude.add_child(which)
	_claude.add_child(UI.label("Opus가 말을 가장 잘하고, Haiku가 가장 싸고 빨라요.", &"Small", true))
	_claude.add_child(UI.pad(UI.label("API 키", &"Strong"), 0, 10, 0, 0))
	_key = UI.field("sk-ant-…")
	_key.accessibility_name = "API 키"
	_key.secret = true
	_key.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_PASSWORD
	_key.text_submitted.connect(func(_t: String) -> void: _keep_key())
	_forget = UI.button("지우기", &"Danger", func() -> void:
		Platform.Secrets.keep(SECRET, "")
		_show_key())
	_claude.add_child(UI.row(8, [_key, UI.button("저장", &"Tonal", _keep_key), _forget]))
	_key_state = UI.label("", &"Small", true)
	_claude.add_child(_key_state)
	add_child(_claude)

	_result = UI.label("", &"Small", true)
	_result.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_result.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_try = UI.button("연결 확인", &"Quiet", func() -> void:
		get_viewport().gui_release_focus() # 적던 주소를 먼저 저장한다
		_keep_key()
		_try.disabled = true
		_result.text = "확인하는 중…"
		_ctx.bus.publish(&"chat.test", {}))
	add_child(UI.row(12, [_try, _result]))
	_show(chat.provider)
	_show_key()


func _keep(field: LineEdit, name: String) -> void:
	var put := func() -> void: _put("chat", { name: field.text })
	field.text_submitted.connect(func(_t: String) -> void: put.call())
	field.focus_exited.connect(put)


func _show(provider: String) -> void:
	_about.text = ABOUT[provider]
	_local.visible = provider == "local"
	_claude.visible = provider == "claude"
	_try.get_parent().visible = provider != "scripted"


## 키는 설정 파일이나 통로를 거치지 않는다. 적은 칸도 바로 비운다
func _keep_key() -> void:
	var typed := _key.text.strip_edges()
	_key.clear()
	if typed != "" and not Platform.Secrets.keep(SECRET, typed):
		_key_state.text = "키를 저장하지 못했어요. 저장 공간을 확인해 주세요."
		return
	_show_key()


func _show_key() -> void:
	var has := Platform.Secrets.recall(SECRET) != ""
	_forget.visible = has
	_key_state.text = "키가 이 기기에 저장돼 있어요. 바꾸려면 새로 적어 주세요." if has else "Claude Console(platform.claude.com)에서 만든 키를 넣어 주세요. 이 기기에만 저장돼요."


func _on_tested(data: Dictionary) -> void:
	_try.disabled = false
	_result.text = str(data.get("text", ""))


# ---------- 목소리 ----------
func _voice(voice: Dictionary) -> void:
	add_child(HSeparator.new())
	add_child(UI.label("목소리", &"Heading"))
	var turn := UI.Switch.new("목소리", voice.on)
	add_child(UI.setting("소리로 말하기", "인사와 응원처럼 정해진 말만 소리가 나요. 대화는 글로만 나와요.", turn))
	var level := UI.Stepper.new("목소리 크기", roundi(voice.volume * 10), 1, 10)
	level.stepped.connect(func(v: int) -> void: _put("voice", { volume = v / 10.0 }))
	_volume = UI.setting("크기", "", level)
	_volume.visible = voice.on
	add_child(_volume)
	turn.toggled.connect(func(on: bool) -> void:
		_put("voice", { on = on })
		_volume.visible = on)
	add_child(UI.label("AI(Supertonic 3)로 만든 목소리예요.", &"Caption", true))


# ---------- 화면 ----------
func _view(view: Dictionary) -> void:
	add_child(HSeparator.new())
	add_child(UI.label("화면", &"Heading"))
	var quality := UI.Segmented.new(["자동", "높음", "낮음"], QUALITIES.find(view.quality))
	quality.chosen.connect(func(i: int) -> void: _put("view", { quality = QUALITIES[i] }))
	add_child(UI.setting("그래픽", "자동은 이 기기에 맞춰요.", quality))

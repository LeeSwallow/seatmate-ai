extends Node
## 글자 크기, 밝기, 고대비 설정을 기억하고 그에 맞는 Theme을 알린다.
##   bus.publish(&"theme.set", {scale = 1.25})       바꾸고 저장한다
##   bus.subscribe(&"theme.changed", func(d): root.theme = d.theme)
##   market.use { kind = "theme", payload }         마켓에서 고른 색을 입힌다

const Tokens := preload("tokens.gd")
const Builder := preload("theme_builder.gd")
const Icons := preload("icons.gd")
const Recolor := preload("recolor.gd")
const ID := "theme"
const VERSION := 1
const MODES := ["auto", "light", "dark"]
const DEFAULTS := {version = VERSION, mode = "auto", scale = 1.0, contrast = false, motion = true}
## 자동일 때 어두운 화면을 쓰는 때(시)
const NIGHT := [19, 7]

var theme: Theme
var options: Dictionary = DEFAULTS.duplicate()
var _base: Theme # 색을 바꾸기 전의 것
var _colors: Dictionary = {} # 마켓에서 고른 색
var _ctx: Dictionary = {}
var _wait := 0.0


func setup(ctx: Dictionary) -> void:
	_ctx = ctx
	var saved: Variant = ctx.store.read(ID) if ctx.get("store") else null
	options = clean(saved if saved is Dictionary else {})
	if ctx.get("bus"):
		ctx.bus.subscribe(&"theme.set", _on_set)
		ctx.bus.subscribe(&"market.use", _on_use)
	_apply()


func teardown() -> void:
	if _ctx.get("bus") and _ctx.bus.has_method("unsubscribe"):
		_ctx.bus.unsubscribe(&"theme.set", _on_set)
		_ctx.bus.unsubscribe(&"market.use", _on_use)
	_ctx = {}
	theme = null
	_base = null
	Builder.release()
	Icons.release()


## 저장된 값에서 쓸 수 있는 것만 고르고, 모르는 값은 그대로 남긴다
static func clean(saved: Dictionary) -> Dictionary:
	var out := saved.duplicate(true)
	out.version = VERSION
	out.mode = saved.get("mode") if saved.get("mode") in MODES else DEFAULTS.mode
	var scale: Variant = saved.get("scale")
	out.scale = snappedf(clampf(scale, 1.0, 1.5), 0.05) if scale is float or scale is int else DEFAULTS.scale
	for key: String in ["contrast", "motion"]:
		out[key] = saved.get(key) if saved.get(key) is bool else DEFAULTS[key]
	if not saved.get("skin") is Dictionary:
		out.erase("skin")
	return out


func set_options(patch: Dictionary) -> void:
	var next := options.duplicate(true)
	next.merge(patch, true)
	options = clean(next)
	if _ctx.get("store"):
		_ctx.store.write(ID, options)
	_apply()


func is_dark() -> bool:
	if options.mode != "auto":
		return options.mode == "dark"
	var hour := _hour()
	return hour >= NIGHT[0] or hour < NIGHT[1]


func _on_set(data: Dictionary) -> void:
	set_options(data)


func _process(delta: float) -> void:
	_wait += delta
	if _wait > 60.0 and options.mode == "auto" and not _ctx.is_empty():
		_wait = 0.0
		_apply()


## 마켓에서 고른 테마는 색만 바꾼다. 밝기, 글자 크기, 대비는 쓰던 그대로다
func _on_use(data: Dictionary) -> void:
	if data.get("kind") == "theme":
		var p: Dictionary = data.get("payload", {})
		set_options({skin = {id = data.get("id", ""), colors = p.get("colors", {}), dark_colors = p.get("dark_colors", {})}})


func _apply() -> void:
	var base := Builder.build({dark = is_dark(), contrast = options.contrast, scale = options.scale, motion = options.motion})
	var colors: Variant = options.get("skin", {}).get("dark_colors" if is_dark() else "colors")
	if not colors is Dictionary or options.contrast: # 대비를 높였으면 읽기 좋은 색이 먼저다
		colors = {}
	if base == _base and colors == _colors:
		return
	_base = base
	_colors = colors
	theme = Recolor.apply(base, colors) if colors else base
	tell()


## 지금 테마를 알린다. 나중에 붙은 모듈에도 알려야 하면 본 앱이 한 번 더 부른다
func tell() -> void:
	if _ctx.get("bus"):
		_ctx.bus.publish(&"theme.changed", {theme = theme, dark = is_dark(), scale = options.scale, contrast = options.contrast})


func _hour() -> int:
	var clock: Variant = _ctx.get("clock")
	if clock is Object:
		if clock.has_method("local"):
			return int(clock.local().hour)
		for name in ["now_unix", "now"]:
			if clock.has_method(name):
				var now: Variant = clock.call(name)
				if now is Dictionary:
					return int(now.get("hour", 12))
				return int(Time.get_datetime_dict_from_unix_time(int(now) + Time.get_time_zone_from_system().bias * 60).hour)
	return int(Time.get_time_dict_from_system().hour)

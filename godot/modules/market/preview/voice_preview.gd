extends "preview.gd"
## 목소리 미리 듣기. 누르기 전에는 소리를 내지 않는다.

const BARS := 72

var _player := AudioStreamPlayer.new()
var _stream: AudioStream
var _wave: PackedFloat32Array = []
var _live := false
var _speaking := false
var _started := 0.0
var _draw_box: Control


func _paths() -> Array:
	return [file(entry.item.payload.sample)] if entry.item.payload.has("sample") else []


func _build(found: Dictionary) -> String:
	_live = not entry.item.payload.has("sample")
	if _live:
		if _os_voice() == "":
			return "이 컴퓨터에 한국어 음성이 없습니다. 윈도우 설정의 '음성'에서 추가할 수 있습니다"
	else:
		_stream = found.values()[0]
		_player.stream = _stream
		_wave = _shape(_stream)
	add_child(_player)
	_player.finished.connect(func() -> void: controls_changed.emit())
	_draw_box = Control.new()
	_draw_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_draw_box.draw.connect(_paint)
	_draw_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_draw_box)
	return ""


static func _os_voice() -> String:
	if not DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
		return ""
	var list := DisplayServer.tts_get_voices_for_language("ko")
	return list[0] if not list.is_empty() else ""


# 소리의 크기를 막대 수만큼 모은다. 풀어 볼 수 없는 형식이면 고른 막대로 둔다
static func _shape(s: AudioStream) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(BARS)
	if s is AudioStreamWAV and s.format == AudioStreamWAV.FORMAT_16_BITS:
		var data: PackedByteArray = s.data
		var step := maxi(2, (data.size() / BARS) & ~1)
		var top := 0.001
		for i in BARS:
			var loud := 0.0
			for k in range(0, step - 1, maxi(2, (step / 200) & ~1)):
				var at := i * step + k
				if at + 1 < data.size():
					loud = maxf(loud, absf(data.decode_s16(at) / 32768.0))
			out[i] = loud
			top = maxf(top, loud)
		for i in BARS:
			out[i] /= top
	else:
		out.fill(0.35)
	return out


func _on_now() -> bool:
	return _speaking and DisplayServer.tts_is_speaking() if _live else _player.playing


func _process(_dt: float) -> void:
	if not ready_now:
		return
	if _live and _speaking and not DisplayServer.tts_is_speaking() and Time.get_ticks_msec() / 1000.0 - _started > 0.7:
		_speaking = false
		controls_changed.emit()
	_draw_box.queue_redraw()


func _paint() -> void:
	var s := _draw_box.size
	var accent := get_theme_color("accent", "Seat")
	var quiet := get_theme_color("outline", "Seat")
	var text := get_theme_color("text", "Seat")
	var on := _on_now()
	var part := 0.0
	if on and not _live and _stream.get_length() > 0.0:
		part = _player.get_playback_position() / _stream.get_length()
	var wide := minf(s.x - 64.0, 640.0)
	var gap := wide / BARS
	var t := Time.get_ticks_msec() / 1000.0
	for i in BARS:
		var h := _wave[i] if not _live else (0.18 + 0.5 * absf(sin(i * 0.55 + t * 5.0)) * absf(sin(i * 0.13 + t * 2.0)) if on else 0.14)
		var tall := maxf(4.0, h * minf(s.y * 0.34, 170.0))
		var x := (s.x - wide) / 2.0 + i * gap
		var bar := Rect2(x, s.y * 0.4 - tall / 2.0, maxf(2.0, gap * 0.56), tall)
		_draw_box.draw_rect(bar, accent if (on and _live) or float(i) / BARS < part else Color(quiet, 0.5))
	var font := get_theme_font("font", "Heading")
	var size_ := get_theme_font_size("font_size", "Heading")
	_draw_box.draw_multiline_string(font, Vector2(32, s.y * 0.7), "“%s”" % entry.item.payload.sample_text, HORIZONTAL_ALIGNMENT_CENTER, s.x - 64, size_, 3, text)


func controls() -> Array[Dictionary]:
	if not ready_now:
		return []
	return [{"id": "stop" if _on_now() else "hear", "label": "멈춤" if _on_now() else "들어 보기", "type": "action", "main": true}]


func put(id: String, _value: Variant) -> void:
	if id == "hear":
		if _live:
			_speaking = true
			_started = Time.get_ticks_msec() / 1000.0
			DisplayServer.tts_speak(entry.item.payload.sample_text, _os_voice(), 80, 1.1, 1.0)
		else:
			_player.play()
	else:
		_quiet()
	controls_changed.emit()


func _quiet() -> void:
	_player.stop()
	if _speaking:
		DisplayServer.tts_stop()
		_speaking = false


func _release() -> void:
	_quiet()


func _notification(what: int) -> void:
	if what == NOTIFICATION_DISABLED: # 자세히 보기를 떠나면 소리도 멈춘다
		_quiet()

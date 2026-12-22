extends SceneTree
## 테마 시험. 하나라도 틀리면 1로 끝난다.

const UI := preload("../ui.gd")
const Tokens := preload("../tokens.gd")
const Builder := preload("../theme_builder.gd")
const Module := preload("../theme_module.gd")
const Fake := preload("fake_ctx.gd")
const Catch := preload("catch.gd")

var _catch := Catch.new()
var _bad := 0
var _count := 0


func ok(yes: bool, what: String) -> void:
	_count += 1
	if not yes:
		_bad += 1
		printerr("  틀림: ", what)


func _initialize() -> void:
	OS.add_logger(_catch)
	_run.call_deferred()


func _run() -> void:
	_contrast()
	_scale()
	_fonts()
	_breaking()
	_settings()
	await _components()
	ok(_catch.errors.is_empty(), "실행 중 오류: %s" % [_catch.errors.slice(0, 5)])
	print("테마 시험 %d개 중 %d개 틀림" % [_count, _bad])
	quit(1 if _bad else 0)


# 글자가 놓이는 짝마다 대비를 잰다. 보통은 4.5, 고대비는 7
func _contrast() -> void:
	for dark: bool in [false, true]:
		for strong: bool in [false, true]:
			var c := {}
			var raw := Tokens.palette(dark, strong)
			for k: String in raw:
				c[k] = Color.html(raw[k])
			var need := 7.0 if strong else 4.5
			for pair: Array in [["text", "bg"], ["text", "surface"], ["text", "inset"], ["muted", "bg"], ["muted", "surface"], ["muted", "inset"], ["accent_text", "surface"], ["accent_text", "accent_soft"], ["on_accent", "accent"], ["danger", "surface"], ["danger", "danger_soft"], ["good", "surface"], ["harin", "surface"], ["harin", "bg"], ["surface", "text"]]:
				var got := Tokens.contrast_of(c[pair[0]], c[pair[1]])
				var want := need if pair[1] not in ["accent_soft", "danger_soft"] else 4.5
				ok(got >= want, "%s 위의 %s 대비 %.2f (어둡게 %s, 고대비 %s)" % [pair[1], pair[0], got, dark, strong])
			# 테두리와 초점 표시는 글자가 아니라서 3을 넘기면 된다
			for pair: Array in [["outline", "surface"], ["outline", "inset"], ["focus", "surface"], ["focus", "bg"], ["accent", "surface"], ["now", "surface"]]:
				ok(Tokens.contrast_of(c[pair[0]], c[pair[1]]) >= 3.0, "%s 위의 %s (어둡게 %s, 고대비 %s)" % [pair[1], pair[0], dark, strong])
		for ink: StringName in Tokens.INKS:
			var p: Array = Tokens.INKS[ink][1 if dark else 0]
			ok(Tokens.contrast_of(Color.html(p[0]), Color.html(p[1])) >= 4.5, "펜 색 %s (어둡게 %s)" % [ink, dark])


func _scale() -> void:
	var small := Builder.build({scale = 1.0})
	var big := Builder.build({scale = 1.5})
	ok(small.get_font_size("font_size", "Caption") >= 13, "가장 작은 글자는 13 이상")
	ok(big.get_font_size("font_size", "Body") == roundi(17 * 1.5), "본문은 그대로 1.5배")
	ok(big.get_font_size("font_size", "Title") < roundi(28 * 1.5), "제목은 덜 키운다")
	ok(Builder.build({scale = 9.0}) == big, "150%를 넘지 않는다")
	ok(Builder.build({scale = 1.5}) == big, "같은 설정은 다시 만들지 않는다")
	for kind in ["Primary", "Tonal", "Quiet", "Plain", "Danger", "OnToast"]:
		for t: Theme in [small, big]:
			var h := t.get_font_size("font_size", kind) * 1.19 + t.get_stylebox("normal", kind).get_minimum_size().y
			ok(h >= 43.5, "%s 버튼 높이 %.1f" % [kind, h])


func _fonts() -> void:
	var f := Builder.font(450)
	ok(f is FontVariation and (f as FontVariation).base_font != null, "본문 글꼴")
	for ch in "가힣뷁쀍똠AZ09→·…“”–①★㎡":
		ok(f.has_char(ch.unicode_at(0)), "본문 글꼴에 '%s'가 있다" % ch)
	var hand := Builder.hand()
	ok(not (hand as FontVariation).fallbacks.is_empty(), "손글씨에 넘어갈 글꼴이 있다")
	# 표 숫자는 폭이 모두 같다
	var w := {}
	for d in "0123456789":
		w[snappedf(Builder.font(560, true).get_string_size(d.repeat(10), HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x, 0.5)] = true
	ok(w.size() == 1, "숫자 폭이 같다: %s" % [w.keys()])
	for name in ["Pretendard-LICENSE.txt", "NanumPenScript-OFL.txt"]:
		var text := FileAccess.get_file_as_string((Tokens as Script).resource_path.get_base_dir().path_join("fonts").path_join(name))
		ok(text.contains("SIL OPEN FONT LICENSE Version 1.1"), "%s 사용 조건" % name)


# 한국어는 띄어 쓴 자리에서만 줄을 바꾼다
func _breaking() -> void:
	var text := "내일까지 선행연구 정리를 끝내고 교수님께 메일을 보내야 합니다. 참고문헌(APA 7판)은 초고 다음에 맞춥니다."
	for width in [150, 210, 330]:
		var p := TextParagraph.new()
		p.width = width
		p.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
		p.add_string(text, Builder.font(450), 17, Tokens.KOREAN)
		ok(p.get_line_count() > 1, "여러 줄이 된다")
		for i in range(1, p.get_line_count()):
			var at := p.get_line_range(i).x
			ok(text[at - 1] == " ", "%d폭 %d째 줄이 낱말 가운데서 시작한다: …%s" % [width, i + 1, text.substr(at, 6)])


func _settings() -> void:
	var ctx := Fake.make("2026-12-22 22:00")
	ctx.store.write("theme", {mode = "이상한 값", scale = 9, contrast = "예", later = {kept = 1}})
	var m := Module.new()
	root.add_child(m)
	m.setup(ctx)
	ok(m.options.mode == "auto" and m.options.scale == 1.5 and m.options.contrast == false, "읽을 수 없는 값은 기본값")
	ok(m.options.later == {kept = 1.0}, "모르는 값은 버리지 않는다")
	ok(m.is_dark(), "밤 열 시에는 어두운 화면")
	ok(ctx.bus.names() == [&"theme.changed"], "처음 한 번 알린다")
	ctx.bus.publish(&"theme.set", {mode = "light", scale = 1.25})
	ok(not m.is_dark() and ctx.bus.names().count(&"theme.changed") == 2, "바꾸면 알린다")
	ok(ctx.store.read("theme").scale == 1.25 and ctx.store.read("theme").later.kept == 1, "저장한다")
	m.teardown()
	ctx.bus.publish(&"theme.set", {mode = "dark"})
	ok(m.theme == null, "내린 뒤에는 듣지 않는다")
	m.queue_free()


func _components() -> void:
	var host := Control.new()
	host.size = Vector2(1280, 720)
	host.theme = Builder.build({motion = false})
	root.add_child(host)
	var first := UI.button("뒤에 있는 것")
	host.add_child(first)
	var seg := UI.Segmented.new(["하나", "둘", "셋"])
	host.add_child(seg)
	var picked := []
	seg.chosen.connect(func(i: int) -> void: picked.append(i))
	await process_frame
	seg.get_child(0).get_child(0).grab_focus()
	for key in [KEY_RIGHT, KEY_RIGHT, KEY_RIGHT, KEY_LEFT]:
		_press(key)
	ok(picked == [1, 2, 0, 2], "나눠 고르기를 화살표로 옮긴다: %s" % [picked])

	first.grab_focus()
	var inside := UI.button("안에 있는 것")
	var sheet := UI.sheet(host, "판", UI.column(8, [inside, UI.field("칸")]))
	await process_frame
	ok(inside.has_focus(), "판을 열면 안으로 초점이 간다")
	var seen := {}
	for i in 8:
		_press(KEY_TAB)
		seen[root.gui_get_focus_owner()] = true
	ok(not seen.has(first), "판이 열려 있으면 뒤로 초점이 새지 않는다")
	_press(KEY_ESCAPE)
	await process_frame
	await process_frame
	ok(first.has_focus() and not is_instance_valid(sheet), "Esc로 닫으면 있던 자리로 돌아간다")

	var step := UI.Stepper.new("예상", 1, 0, 2, "회")
	host.add_child(step)
	step.put(5)
	ok(step.value == 2, "수는 한도를 넘지 않는다")
	var toasts := UI.Toasts.new()
	host.add_child(toasts)
	for i in 5:
		toasts.say("알림 %d" % i, "실행 취소", func() -> void: pass)
	ok(toasts.get_child_count() == 2, "알림은 두 개까지")
	var icon := UI.icon_button(&"trash", "삭제")
	ok(icon.accessibility_name == "삭제" and icon.get_combined_minimum_size().x >= 44, "그림 버튼은 이름이 있고 44보다 작지 않다")
	icon.free()
	for name: String in UI.Icons.names():
		ok(UI.Icons.get_icon(name).get_size() == Vector2(22, 22), "그림 %s" % name)
	host.queue_free()


func _press(key: Key) -> void:
	for down: bool in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = key
		ev.physical_keycode = key
		ev.pressed = down
		root.push_input(ev)

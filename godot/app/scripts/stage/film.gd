## 렌즈와 색. 흐림과 번짐은 엔진 기능을 쓰고, 색 보정은 웹의 print 셰이더 식을 3D LUT로 굽는다. (웹 stage/film.ts, config/film.ts)

const Data := preload("../core/data.gd")

const SIZE := 25 # LUT 한 변. 어두운 곳은 sRGB로 고르게 나뉜다
const BLUR := 0.28 # 웹의 radius 0.017 × 1080 / 64
const RANGE := 2.0 # LUT가 담는 밝기. 1을 넘는 빛을 부드럽게 누르려면 필요하다

var environment: Environment
var lens := CameraAttributesPractical.new()
var veil: ColorRect # 비네트
var _film: Dictionary = Data.of("film").film
var _night := -1.0

func _init(env: Environment, overlay: ColorRect) -> void:
	environment = env
	veil = overlay
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.tonemap_exposure = 1.0 / RANGE
	env.glow_enabled = true
	env.glow_normalized = true
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.glow_hdr_threshold = _film.bloom.floor
	env.glow_hdr_scale = 1.0
	env.glow_bloom = 0.0
	for i in 7:
		env.set_glow_level(i, 1.0 if i >= 1 and i <= 5 else 0.0)
	env.adjustment_enabled = true
	lens.dof_blur_far_enabled = true

func focus(distance: float, blur: float) -> void:
	lens.dof_blur_far_enabled = blur > 0
	lens.dof_blur_far_distance = distance * _film.focus.start
	lens.dof_blur_far_transition = _film.focus.range
	# 고도의 흐림 크기는 화소 수라서(값 1 = 64화소) 화면 높이에 맞춰 늘린다
	lens.dof_blur_amount = BLUR * blur * veil.get_viewport_rect().size.y / 1080.0

func grade(night: float) -> void:
	environment.glow_intensity = lerpf(_film.bloom.day, _film.bloom.night, night) * 6.0
	(veil.material as ShaderMaterial).set_shader_parameter("strength", lerpf(_film.grade.vignette.day, _film.grade.vignette.night, night))
	if absf(night - _night) < 0.02:
		return
	_night = night
	var slices: Array[Image] = []
	for b in SIZE:
		var data := PackedByteArray()
		data.resize(SIZE * SIZE * 3)
		for g in SIZE:
			for r in SIZE:
				var c := _print(Color(r, g, b) / (SIZE - 1), night)
				var at := (g * SIZE + r) * 3
				data[at] = c.r8
				data[at + 1] = c.g8
				data[at + 2] = c.b8
		slices.append(Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_RGB8, data))
	var lut := ImageTexture3D.new()
	lut.create(Image.FORMAT_RGB8, SIZE, SIZE, SIZE, false, slices)
	environment.adjustment_color_correction = lut

## 웹 print 셰이더의 색 부분을 그대로 옮긴 것. 들어오고 나가는 값은 sRGB다
func _print(shown: Color, night: float) -> Color:
	var l := shown.srgb_to_linear() * RANGE
	var c := Vector3(l.r, l.g, l.b)
	var luma := c.dot(Vector3(0.2126, 0.7152, 0.0722))
	c = Vector3.ONE * luma + (c - Vector3.ONE * luma) * float(_film.grade.saturation)
	var low := c.clampf(0, 1)
	c += (low * low * (Vector3.ONE * 3 - low * 2) - low) * lerpf(_film.grade.contrast, 0.12, night)
	c *= Vector3.ONE.lerp(Vector3(0.93, 0.97, 1.1), night).lerp(Vector3(1.03, 1.0, 0.965), smoothstep(0.02, 0.55, luma))
	for i in 3:
		if c[i] > 0.78:
			c[i] = 0.78 + 0.22 * (1 - exp(-(c[i] - 0.78) / 0.22))
	return Color(maxf(c.x, 0), maxf(c.y, 0), maxf(c.z, 0)).linear_to_srgb()

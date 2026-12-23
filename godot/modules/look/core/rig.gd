extends Node3D
## 인물의 빛 한 벌. 방의 해는 하린의 등 뒤 창에서 들어와 얼굴이 늘 제 머리 그림자에 잠긴다.
## 그래서 창 쪽 옆 앞에서 드는 부드러운 빛(key) 하나를 인물에게만 비추고, 등 뒤의 해는 머리칼과 어깨의 테두리만 맡는다.
##   rig.cover(가운데, 반지름)          빛과 그림자가 닿을 곳. 인물이 모두 들어가야 한다
##   rig.light(하루의 빛, 보는 쪽)       빛을 맞춘다. 그 뒤 rig.air를 coat.expose에 넣는다
##
## key가 SpotLight3D인 까닭: 해처럼 카메라에 맞춰 그림자 판을 다시 짜지 않아서 카메라가 움직여도 그림자 가장자리가 기지 않고,
## 해의 그림자 판을 나눠 갖지 않아서 방의 그림자가 흐려지지 않는다. 책상에 비치는 작은 그림에서도 그림자를 다시 그리지 않는다.

const Tone := preload("tone.gd")
const DESK := 2 # 책상이 놓인 층(본 앱의 Stage.BELOW). 무릎에 책상 그림자가 진다

var key := SpotLight3D.new()
var air := Tone.still() # 재질에 넣을 값. coat.expose가 받는다
var back := Vector3.ZERO # 등 뒤의 해가 오는 방향. 0이면 그런 빛이 없다

var center := Vector3(0, 0.95, 0) # 빛이 비추는 곳의 가운데. cover로 바꾼다
var _set: Dictionary = Tone.data().key


func _init() -> void:
	name = "LookRig"
	key.name = "Key"
	key.light_cull_mask = Tone.LAYER
	key.shadow_caster_mask = Tone.LAYER | DESK
	key.light_specular = 0.0
	key.spot_attenuation = 0.0
	key.spot_angle_attenuation = 0.05 # 엔진은 이 값의 역수를 쓴다. 작아야 원뿔 안이 고르다
	key.spot_range = _set.reach
	key.shadow_enabled = true
	key.shadow_bias = _set.bias # 깊이는 멀수록 성기다. 0.02만 되어도 10cm를 건너뛰어 턱 그림자가 목에 닿지 않는다
	key.shadow_normal_bias = _set.normal_bias
	key.shadow_blur = _set.blur
	add_child(key)
	cover(center, _set.radius)


## 그림자를 그릴 판을 마련한다. SubViewport는 처음에 0이라 그대로 두면 그림자가 아예 없다
func _enter_tree() -> void:
	var view := get_viewport()
	view.positional_shadow_atlas_size = int(_set.atlas)
	view.positional_shadow_atlas_16_bits = false # 16비트는 5m 앞에서 6mm씩 끊겨 얼굴에 줄무늬가 진다
	view.positional_shadow_atlas_quad_0 = Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_1
	RenderingServer.positional_soft_shadow_filter_set_quality(int(_set.filter) as RenderingServer.ShadowQuality)


func cover(at: Vector3, radius: float) -> void:
	center = at
	key.spot_angle = rad_to_deg(asin(clampf(radius / float(_set.away), 0.01, 0.9)))


## 무대의 밝기에 맞춘 노출. 만화풍 재질은 밝은 빛에서 하얗게 날아가므로, 빛이 셀수록 사진기처럼 줄인다
static func exposure_of(light: Dictionary) -> float:
	var e: Dictionary = Tone.data().exposure
	return minf(e.top, e.target / (light.sunPower * e.sun + light.roomPower * e.room + light.fill * e.fill + light.lamp * e.lamp))


## light: 하루의 빛 하나(app/data/light.json의 한 줄). view: 인물에서 보는 사람 쪽으로 가는 방위(도. 0은 -Z, 90은 +X)
## 해가 낮고 옆에 있을수록 얼굴이 반으로 갈리고, 한낮에는 앞쪽 위에서 고르게 든다. 밤에는 스탠드의 빛이 된다
func light(day: Dictionary, view: float) -> void:
	var night: float = day.night
	var at: float = view + lerpf(lerpf(_set.day.side, _set.low_sun.side, day.sunSide), _set.night.side, night)
	var high: float = lerpf(lerpf(_set.day.high, day.sunHigh, _set.follow_high), _set.night.high, night)
	var color: Color = (day.sun as Color).lerp(Color.WHITE, _set.white).lerp(Color(_set.night.color).srgb_to_linear(), smoothstep(0.3, 0.9, night))
	var exposure := exposure_of(day)
	aim(at, high, color, lerpf(_set.day.power, _set.night.power, night) / exposure)
	# 셰이더는 세계 좌표를 본다. 무대가 옮겨지거나 돌아가 있어도 맞게 한다
	var g := (global_transform if is_inside_tree() else transform) * key.transform
	var to := -g.basis.z.normalized()
	air = { exposure = exposure, sun = day.sun, leak = lerpf(_set.day.leak, _set.night.leak, night), fill = 1.0,
		key_at = Vector4(g.origin.x, g.origin.y, g.origin.z, 1.0), key_to = Vector4(to.x, to.y, to.z, cos(deg_to_rad(key.spot_angle))), back = back }


## at: 빛이 오는 방위(도), high: 높이(도), color: 선형, power: 세기
func aim(at: float, high: float, color: Color, power: float) -> void:
	var from := direction(at, high)
	key.look_at_from_position(center + from * float(_set.away), center)
	key.light_color = color.linear_to_srgb()
	key.light_energy = power / _dim(_set.away / _set.reach)


## 방위와 높이(도)를 방향으로
static func direction(at: float, high: float) -> Vector3:
	var a := deg_to_rad(at)
	var h := deg_to_rad(high)
	return Vector3(sin(a) * cos(h), sin(h), -cos(a) * cos(h))


## 닿는 거리(range)의 끝으로 갈수록 엔진이 빛을 줄이는 몫
static func _dim(rate: float) -> float:
	return (1.0 - rate ** 4) ** 2

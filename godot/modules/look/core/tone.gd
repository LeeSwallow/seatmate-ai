@tool
extends RefCounted
## 인물 재질의 톤. 재질 하나를 부위(얼굴, 살, 옷, 머리, 눈, 선)로 나누고 data/look.json의 값을 넣는다. 빛 셈은 shaders/soft_light.gdshaderinc
## 인물 한 명을 통째로 다룰 때는 coat.gd를 쓴다. 빛의 자리와 세기는 rig.gd가 정한다.

const DATA := "res://modules/look/data/look.json"
const LAYER := 1 << 9 # 인물만 비추는 빛의 층. 방은 이 층에 없다
const PLAIN := &"look_plain" # 재질에 적어 두는 것: 톤을 곱하기 전의 색
const GAIN := &"look_skin" # 목의 살빛을 얼굴에 맞추는 값(bake.gd가 그림에서 잰다)
const TURNED := &"look_face" # 접선이 얼굴이 향하는 쪽이면 참(bake.gd)

## 옷(modules/wardrobe)이 몸의 옷 재질에서 그대로 베껴 갈 값. 여기에 더하면 모든 옷이 따라온다
const SHARED: PackedStringArray = ["_Color", "_ShadeColor", "_SoftEdge", "_SoftWidth", "_SoftCore", "_SoftTint", "_SoftFall", "_AmbientRate", "_Exposure", "_SoftFill", "_SoftLimit", "_KeyAt", "_KeyTo", "_BackSun", "_ReceiveShadowRate", "_RimColor", "_RimLightingMix", "_RimFresnelPower", "_RimLift"]

static var _data: Dictionary = {}


static func data() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	return _data


static func kind_of(name: String) -> String:
	var low := name.to_lower()
	for row: Array in data().names:
		for part: String in row[1]:
			if part in low:
				return row[0]
	return "cloth"


## 빛이 없는 자리에서 쓰는 중간 값. rig.gd의 air와 같은 꼴이다
static func still() -> Dictionary:
	return { exposure = 1.0, sun = Color.WHITE, leak = 0.5, fill = 1.0, key_at = Vector4.ZERO, key_to = Vector4.ZERO, back = Vector3.ZERO }


## 재질 하나에 부위의 값을 입힌다. 돌려주는 것은 expose에 넣을 기억이다
static func paint(m: ShaderMaterial, name: String) -> Dictionary:
	var kind := kind_of(name)
	var k: Dictionary = data().kinds[kind]
	m.set_shader_parameter("_SoftEdge", k.edge)
	m.set_shader_parameter("_SoftWidth", k.width)
	m.set_shader_parameter("_SoftCore", k.core)
	m.set_shader_parameter("_SoftTint", Color(Color(k.tint), k.band))
	m.set_shader_parameter("_SoftFall", k.fall)
	m.set_shader_parameter("_SoftLimit", data().limit)
	m.set_shader_parameter("_Flat", k.get("flat", 0.0))
	m.set_shader_parameter("_ReceiveShadowRate", k.get("cast", 1.0))
	m.set_shader_parameter("_RimColor", Color(k.rim))
	m.set_shader_parameter("_RimFresnelPower", k.rim_power)
	m.set_shader_parameter("_RimLift", 0.0)
	m.set_shader_parameter("_RimLightingMix", 1.0)
	m.set_shader_parameter("_BumpScale", k.get("bump", 1.0))
	m.set_shader_parameter("_Hollow", k.hollow)
	m.set_shader_parameter("_Inside", Color(k.get("inside", "#ffffff")))
	m.set_shader_parameter("_Painted", 1.0 if kind == "skin" else 0.0)
	var gain: Vector3 = m.get_meta(GAIN, Vector3.ONE) if kind in ["face", "skin", "line"] else Vector3.ONE
	m.set_shader_parameter("_SkinGain", gain)
	var f: Dictionary = data().face
	m.set_shader_parameter("_FaceTurn", Vector4(deg_to_rad(f.turn[0]), deg_to_rad(f.turn[1]), deg_to_rad(f.from[0]), deg_to_rad(f.from[1])) if m.get_meta(TURNED, false) else Vector4.ZERO)
	m.set_shader_parameter("_FaceHigh", Vector3(f.high[0], f.high[1], f.side))
	var line := m.next_pass as ShaderMaterial
	if line:
		line.set_shader_parameter("_OutlineWidth", minf(float(line.get_shader_parameter("_OutlineWidth") if line.get_shader_parameter("_OutlineWidth") != null else data().outline), data().outline))
	var base: Variant = m.get_meta(PLAIN, m.get_shader_parameter("_Color"))
	return { material = m, name = name, kind = kind, color = (base as Color if base is Color else Color.WHITE).srgb_to_linear() }


## 처음 모습. 가져올 때 한 번 입혀 두면, 톤을 따로 맞추지 않는 무대에서도 같은 살빛과 그늘로 시작한다
static func start(m: ShaderMaterial, name: String) -> void:
	var t := paint(m, name)
	m.set_meta(PLAIN, (t.color as Color).linear_to_srgb())
	expose(t, still())


## 노출과 빛을 맞춘다. air는 rig.gd의 air, dye는 옷 색을 바꿀 때 곱하는 색(선형)
static func expose(t: Dictionary, air: Dictionary, dye := Color.WHITE) -> void:
	var m: ShaderMaterial = t.material
	var k: Dictionary = data().kinds[t.kind]
	var lit := _scale(k, air.exposure, air.sun)
	m.set_shader_parameter("_Exposure", air.exposure)
	m.set_shader_parameter("_AmbientRate", k.room * air.fill)
	m.set_shader_parameter("_SoftFill", air.leak)
	m.set_shader_parameter("_KeyAt", air.key_at)
	m.set_shader_parameter("_KeyTo", air.key_to)
	m.set_shader_parameter("_BackSun", air.back)
	m.set_shader_parameter("_Color", _srgb(t.color * lit * dye))
	m.set_shader_parameter("_ShadeColor", _srgb(Color(k.shade).srgb_to_linear() * lit * dye))
	if t.kind == "skin":
		var c: Dictionary = data().kinds.cloth
		var cloth := _scale(c, air.exposure, air.sun)
		m.set_shader_parameter("_PaintedColor", _srgb(cloth))
		m.set_shader_parameter("_PaintedShade", _srgb(Color(c.shade).srgb_to_linear() * cloth * (c.room / k.room)))


## 해의 색이 짙을수록 살과 옷이 제 색을 되찾게 한다(warm). 밝기는 초록을 기준으로 맞춘다
static func _scale(k: Dictionary, exposure: float, sun: Color) -> Color:
	var top := maxf(sun.r, maxf(sun.g, sun.b))
	var b := Color((sun.r / top) ** k.warm, (sun.g / top) ** k.warm, (sun.b / top) ** k.warm)
	var level: float = exposure * k.level / b.g
	return Color(b.r * level, b.g * level, b.b * level) * Color(k.tone).srgb_to_linear()


static func _srgb(c: Color) -> Color:
	var out := c.linear_to_srgb()
	out.a = 1.0
	return out


## 인물만 비추는 빛이 닿게 한다. 원래 층은 그대로 둔다
static func mark(root: Node) -> void:
	for g: GeometryInstance3D in root.find_children("*", "GeometryInstance3D", true, false):
		g.layers |= LAYER

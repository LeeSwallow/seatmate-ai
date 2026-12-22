extends RefCounted
## 획 하나. 펜이 지나간 그대로의 점은 만든 뒤 바꾸지 않는다.
## 옮기고 키운 것은 xf에, 도형으로 다듬은 것은 fit에 따로 적어 언제든 원래 획으로 돌아갈 수 있다.
## 길이의 단위는 0.1mm다. A4는 2100 x 2970이다.

enum Tool { BALLPOINT, FOUNTAIN, PENCIL, MARKER }

## 점의 자리는 1/64칸(0.0016mm)에 맞춘다. 펜 태블릿이 읽는 가장 작은 눈금(0.005mm)보다 촘촘하다.
const GRID := 64.0

var id := 0
var order := 0 # 겹치는 순서. 나뉜 조각은 원래 획의 순서를 이어받는다
var tool := Tool.BALLPOINT
var color := Color.BLACK
var width := 5.0
var grain := 1.0 # 쓸 때 화면 1픽셀이 종이에서 차지한 길이. 이만큼까지만 떨림을 고른다
var started := 0.0 # 유닉스 시각(초)

var points := PackedVector2Array()
var pressure := PackedFloat32Array() # 비어 있으면 필압이 없는 기기(마우스)로 썼다
var gaps := PackedInt32Array() # 앞 점과의 시간 차. 0.1ms
var tilt := PackedVector2Array() # -1..1. 비어 있으면 기울기를 모른다

var xf := Transform2D.IDENTITY
var fit := {} # 다듬은 도형. 비어 있으면 손으로 쓴 그대로 그린다
var extra := {} # 다음 판에서 더한 값. 모르는 값은 그대로 되쓴다

# 화면에 그릴 때 쓰는 것. 저장하지 않으며 ink_math.build()가 채운다
var line := PackedVector2Array()
var radii := PackedFloat32Array()
var box := Rect2()
var mesh_points := PackedVector2Array()
var mesh_uv := PackedVector2Array()
var mesh_shape := PackedFloat32Array()
var mesh_colors := PackedColorArray()
var stamp := 0


func is_marker() -> bool:
	return tool == Tool.MARKER


## 점은 함께 쓰고 나머지만 새로 만든다. 점이 바뀌지 않으니 나눠 써도 된다.
func copy() -> RefCounted:
	var s: RefCounted = get_script().new()
	for key: StringName in [&"id", &"order", &"tool", &"color", &"width", &"grain", &"started", &"points", &"pressure", &"gaps", &"tilt", &"xf"]:
		s.set(key, get(key))
	s.fit = fit.duplicate(true)
	s.extra = extra.duplicate(true)
	return s


static func snap(p: Vector2) -> Vector2:
	return (p * GRID).round() / GRID

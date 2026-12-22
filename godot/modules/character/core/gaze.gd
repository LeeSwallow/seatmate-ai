extends RefCounted
## 어디를 보는가. 눈이 먼저, 고개가 다음, 몸과 의자가 마지막에 따라간다.
## 부탁받은 시선(directed)이 있으면 그곳을, 없으면 눈을 맞추다 잠깐 딴 데를 보는 습관을 따른다.

const NAMES := ["meet", "drift", "screen", "glance", "caught"]

var looks: Dictionary
var tuning: Dictionary
var state := "meet"
var left := 5.0 # 이 상태가 남은 시간
var directed: Variant = null # 이름(String), 자리 기준 위치(Vector3), 따라볼 물체(Node3D)
var motion_look: Variant = null # 동작이 정한 시선. 부탁받은 시선보다 먼저다
var current: Variant = "user"
var held := 0.0 # 같은 곳을 본 시간
var jitter := Vector2.ZERO # 가만히 볼 때도 눈은 조금씩 옮겨 다닌다
var turned := false # 이번에 시선이 크게 옮겨졌는가. 그때 눈을 잘 깜빡인다
var rng := RandomNumberGenerator.new()
var _rest_at := "away"
var _hop := 1.0


func _init(look_table: Dictionary, values: Dictionary) -> void:
	looks = look_table
	tuning = values
	enter("meet")


func enter(next: String) -> void:
	state = next
	match next:
		"meet": left = _pick(tuning.gaze.meet)
		"drift":
			left = _pick(tuning.gaze.drift)
			_rest_at = "away" if rng.randf() < 0.6 else "tasks"
		"screen": left = _pick(tuning.gaze.until_glance)
		"glance": left = tuning.gaze.glance
		"caught": left = tuning.gaze.caught


## 집중하는 중에 힐끔 보다가 눈이 마주치면 웃는다. 본 앱이 화면을 눌렀을 때 부른다
func notice() -> bool:
	if state != "glance":
		return false
	enter("caught")
	return true


func update(dt: float, working: bool, busy: bool, shy: bool, work_look: String) -> void:
	if working and state in ["meet", "drift"]:
		enter("screen")
	elif not working and state in ["screen", "glance", "caught"]:
		enter("meet")
	if busy and state == "drift":
		enter("meet") # 말하거나 몸짓하는 동안은 딴 데를 보지 않는다
	if not (busy and state == "meet"):
		left -= dt
	if left <= 0:
		enter({ meet = "drift", drift = "meet", screen = "glance", glance = "screen", caught = "screen" }[state])

	var want: Variant = "user"
	if motion_look != null:
		want = motion_look
	elif state == "screen":
		want = work_look
	elif directed != null:
		want = directed
	elif shy:
		want = "away"
	elif state == "drift":
		want = _rest_at
	turned = not is_same(want, current) and not (want is String and current is String and want == current)
	held = 0.0 if turned else held + dt
	current = want
	_hop -= dt
	if _hop <= 0:
		_hop = _pick(tuning.gaze.saccade)
		jitter = Vector2(rng.randfn(), rng.randfn() * 0.6) * float(tuning.gaze.saccade_size)


func _pick(range: Array) -> float:
	return rng.randf_range(range[0], range[1])


## 쉬는 눈짓은 눈만 움직인다. 고개와 몸까지 따라가면 계속 흔들려 보인다
func body_look() -> Variant:
	if state == "drift" and directed == null and motion_look == null and current is String and current == _rest_at:
		return "user"
	return current


## 고개와 의자를 돌릴 각도. 이름이면 적어 둔 값을, 위치면 방향을 재서 나눈다
func aim(look: Variant, head: Vector3, to_seat: Transform3D, camera: Vector3) -> Dictionary:
	if look is String:
		var l: Dictionary = looks.get(look, looks.user)
		if l.at != null or camera == Vector3.INF:
			return l
		return _measure(camera, head) # 카메라를 옮겨도 나를 본다
	return _measure(spot(look, to_seat, camera), head)


func _measure(at: Vector3, head: Vector3) -> Dictionary:
	var d := at - head
	var yaw := atan2(d.x, d.z)
	var pitch := atan2(-d.y, Vector2(d.x, d.z).length())
	var chair := clampf(yaw * 0.46, -0.65, 0.65)
	return { turn = clampf((yaw - chair) * 0.98, -0.9, 0.9), nod = clampf(pitch * 0.6, -0.35, 0.45), chair = chair }


## 보는 곳의 위치(자리 기준)
func spot(look: Variant, to_seat: Transform3D, camera: Vector3) -> Vector3:
	if look is Vector3:
		return look
	if look is Node3D and is_instance_valid(look):
		return to_seat * (look as Node3D).global_position
	if look is String:
		var at: Variant = looks.get(look, looks.user).at
		if at != null:
			return Vector3(at[0], at[1], at[2])
	return camera if camera != Vector3.INF else Vector3(-1.32, 1.14, 0.5)

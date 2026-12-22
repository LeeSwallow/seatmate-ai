extends RefCounted
## 임계 감쇠 스프링. 천천히 출발해 천천히 멈추므로 몸이 튀지 않는다. omega가 클수록 빨리 따라간다.
## Vector4 하나로 숫자, 위치, 쿼터니언을 모두 다룬다.

var value: Vector4
var speed := Vector4.ZERO


func _init(start := Vector4.ZERO) -> void:
	value = start


func to(target: Vector4, omega: float, dt: float) -> Vector4:
	var gap := value - target
	var push := (speed + gap * omega) * dt
	var fade := exp(-omega * dt)
	speed = (speed - push * omega) * fade
	value = target + (gap + push) * fade
	return value


func to_num(target: float, omega: float, dt: float) -> float:
	return to(Vector4(target, 0, 0, 0), omega, dt).x


func to_vec(target: Vector3, omega: float, dt: float) -> Vector3:
	var v := to(Vector4(target.x, target.y, target.z, 0), omega, dt)
	return Vector3(v.x, v.y, v.z)


## 회전은 각도 세 개가 아니라 쿼터니언으로 이어야 관절이 도중에 비틀리지 않는다
func to_turn(target: Quaternion, omega: float, dt: float) -> Quaternion:
	var t := Vector4(target.x, target.y, target.z, target.w)
	if value.length_squared() < 0.01:
		snap(t)
	if value.dot(t) < 0.0:
		t = -t
	var v := to(t, omega, dt).normalized()
	return Quaternion(v.x, v.y, v.z, v.w)


func snap(to_value: Vector4) -> void:
	value = to_value
	speed = Vector4.ZERO


func snap_vec(v: Vector3) -> void:
	snap(Vector4(v.x, v.y, v.z, 0))


func num() -> float:
	return value.x


func vec() -> Vector3:
	return Vector3(value.x, value.y, value.z)

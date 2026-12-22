class_name Spring
## 임계 감쇠 스프링. 천천히 출발해 천천히 멈춘다. omega가 클수록 빨리 따라간다. (웹 core/spring.ts)

var value := 0.0
var _speed := 0.0

func _init(start := 0.0) -> void:
	value = start

func to(target: float, omega: float, dt: float) -> float:
	var gap := value - target
	var push := (_speed + omega * gap) * dt
	var fade := exp(-omega * dt)
	_speed = (_speed - omega * push) * fade
	value = target + (gap + push) * fade
	return value


## 벡터를 따라가는 스프링
class Move:
	var value := Vector3.ZERO
	var _speed := Vector3.ZERO

	func to(target: Vector3, omega: float, dt: float) -> Vector3:
		var gap := value - target
		var push := (_speed + gap * omega) * dt
		var fade := exp(-omega * dt)
		_speed = (_speed - push * omega) * fade
		value = target + (gap + push) * fade
		return value


## 회전을 따라가는 스프링. 각도 셋을 따로 움직이면 관절이 비틀리므로 쿼터니언으로 잇는다
class Turn:
	var value := Quaternion.IDENTITY
	var _parts := Vector4(0, 0, 0, 1)
	var _speed := Vector4.ZERO

	func _init(start := Quaternion.IDENTITY) -> void:
		value = start
		_parts = Vector4(start.x, start.y, start.z, start.w)

	func to(target: Quaternion, omega: float, dt: float) -> Quaternion:
		var aim := Vector4(target.x, target.y, target.z, target.w)
		if value.dot(target) < 0.0:
			aim = -aim
		var gap := _parts - aim
		var push := (_speed + gap * omega) * dt
		var fade := exp(-omega * dt)
		_speed = (_speed - push * omega) * fade
		_parts = aim + (gap + push) * fade
		value = Quaternion(_parts.x, _parts.y, _parts.z, _parts.w).normalized()
		return value

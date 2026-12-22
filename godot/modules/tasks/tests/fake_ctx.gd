extends RefCounted
## 시험과 시연에 쓰는 가짜 ctx. 테마 모듈의 것을 그대로 쓰고 소식 찾기만 더한다.

const Base := preload("../../theme/tests/fake_ctx.gd")


class Bus extends Base.Bus:
	func last(name: StringName) -> Dictionary:
		for i in range(sent.size() - 1, -1, -1):
			if sent[i][0] == name:
				return sent[i][1]
		return {}


static func make(at := "") -> Dictionary:
	var ctx := Base.make(at)
	ctx.bus = Bus.new()
	return ctx

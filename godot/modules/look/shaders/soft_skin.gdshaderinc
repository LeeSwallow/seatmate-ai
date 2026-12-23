// 살과 얼굴에만 쓰는 것. 몸의 셰이더(addons/Godot-MToon-Shader)가 soft_light 다음에 읽는다. 값은 modules/look/core/tone.gd가 넣는다.
uniform float _Hollow = 0.0;         // 구워 둔 가려짐을 쓰는 정도
uniform vec4 _Inside : source_color = vec4(1.0); // 뒤집힌 면에 곱하는 색. 머리칼 안쪽에 쓴다
uniform float _Painted = 0.0;        // 살 그림에 옷이 함께 그려져 있으면 1. 살빛이 아닌 자리는 옷의 톤으로 그린다
uniform vec4 _PaintedColor : source_color = vec4(1.0);
uniform vec4 _PaintedShade : source_color = vec4(1.0);
uniform vec3 _SkinGain = vec3(1.0);  // 목의 살빛에 곱해 얼굴의 살빛에 맞추는 값(선형). 구울 때 그림에서 잰다
uniform vec4 _FaceTurn = vec4(0.0);  // 얼굴 앞에서 주광이 비낀 각도의 최소와 최대, 그 사이를 옮겨 가는 실제 각도의 구간(라디안). y가 0이면 하지 않는다
uniform vec3 _FaceHigh = vec3(0.1, 0.5, 1.0); // 주광의 높이(sin)의 최소와 최대, 빛을 두는 쪽(1이면 얼굴의 왼쪽)

// 1이면 살이 아니라 그 위에 그려진 옷이다. 목둘레의 셔츠를 그대로 두면 살의 노출을 받아 분홍빛으로 뜬다
float skin_painted(vec3 tex) {
	return _Painted * (1.0 - smoothstep(0.03, 0.10, tex.r - tex.b)); // 선형 값. 가장 흰 살이 0.15, 흰 셔츠가 0 아래다
}

// 그림의 목은 얼굴보다 주황이 짙다. 짙은 만큼만 얼굴 쪽으로 옮긴다. own은 얼굴이면 1(볼의 홍조를 지우지 않는다)
vec3 skin_even(vec3 tex, float painted, float own) {
	float deep = smoothstep(0.25, 0.53, (tex.r - tex.b) / max(tex.r, 0.001));
	return mix(vec3(1.0), _SkinGain, deep * (1.0 - painted) * (1.0 - own));
}

// 얼굴의 모양을 셈할 때 쓰는 빛의 방향. 주광이 얼굴 바로 앞에 오면 명암이 사라지고, 뒤로 가면 온통 그늘이 된다.
// 그래서 고개를 어디로 돌려도 빛이 늘 한쪽 옆(창 쪽)에서 비끼게 한다. 끊기는 자리가 없어서 돌리는 동안에도 튀지 않는다.
// 드리운 그림자(앞머리, 턱)는 진짜 방향을 그대로 쓴다. own은 얼굴이면 1, 목으로 갈수록 0
vec3 face_key(vec3 key, vec3 ahead, vec3 up, float own) {
	if (dot(key, key) < 0.5) return key;
	vec3 top = normalize(up - ahead * dot(up, ahead));
	vec3 side = cross(top, ahead) * _FaceHigh.z;
	float at = atan(dot(key, side), dot(key, ahead));
	float far = smoothstep(_FaceTurn.z, _FaceTurn.w, at) * (1.0 - smoothstep(2.0, 3.1, at));
	float turn = mix(_FaceTurn.x, _FaceTurn.y, far);
	float high = mix(_FaceHigh.x, _FaceHigh.y, smoothstep(-0.2, 0.9, dot(key, top)));
	vec3 made = (ahead * cos(turn) + side * sin(turn)) * sqrt(1.0 - high * high) + top * high;
	return normalize(mix(key, made, own));
}

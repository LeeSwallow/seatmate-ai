// 인물의 부드러운 명암. 몸과 얼굴(addons/Godot-MToon-Shader)과 옷감(modules/wardrobe)의 셰이더가 함께 쓴다.
// 값은 modules/look/core/tone.gd가 data/look.json에서 읽어 넣는다. 여기의 숫자는 아무도 넣지 않았을 때의 값이다.
uniform float _SoftEdge = 0.36;      // 빛과 그늘이 반반인 자리(법선·빛). 제 몸의 그림자가 드는 0보다 앞에 둔다
uniform float _SoftWidth = 0.30;     // 도는 폭의 절반. 넓을수록 부드럽다
uniform float _SoftCore = 0.35;      // 넓은 번짐 속에 심는 조금 또렷한 경계의 몫
uniform vec4 _SoftTint : source_color = vec4(1.0, 0.94, 0.90, 0.3); // 도는 자리에 도는 색. 살에서는 피가 비친다. a는 그 정도
uniform float _SoftFall = 0.2;       // 빛을 받는 면 안에서 비낀 쪽이 어두워지는 몫. 흰 천에도 모양이 남는다
uniform float _Flat : hint_range(0.0, 1.0) = 0.0; // 눈처럼 방향을 보지 않는 것
uniform float _AmbientRate = 0.9;    // 방의 빛이 그늘을 채우는 몫. 작을수록 그늘이 깊다
uniform float _SoftFill = 0.5;       // 주광이 그늘에 스며드는 몫. 주광과 그늘의 비를 정한다
uniform float _Exposure = 1.0;       // 톤이 정한 노출. 밝은 곳을 누르는 셈에 쓴다
uniform float _SoftLimit = 1.4;      // 아무리 많은 빛이 겹쳐도 넘지 못하는 밝기
uniform vec4 _KeyAt = vec4(0.0);     // 주광이 있는 자리(월드). w가 0이면 주광이 따로 없고 해가 주광이다
uniform vec4 _KeyTo = vec4(0.0);     // 주광이 향하는 쪽(월드)과 빛 원뿔의 cos
uniform vec3 _BackSun = vec3(0.0);   // 등 뒤의 해가 오는 방향(월드). 이 빛은 테두리만 밝힌다. 0이면 그런 빛이 없다

// 쓰는 셰이더가 fragment()에서 채운다
varying vec3 soft_key;      // 이 점에서 주광이 오는 방향(보는 좌표). soft_key_from
varying vec3 soft_key_form; // 모양을 셈할 때 쓰는 주광의 방향. 얼굴에서만 soft_key와 다르다
varying vec3 soft_axis;     // 주광이 향하는 쪽(보는 좌표)
varying vec3 soft_back;     // 등 뒤의 해가 오는 방향(보는 좌표)
varying float soft_blood;   // 도는 자리에 색이 도는 정도. 살 그림에 그려진 옷에서는 0

// 주광이 오는 방향. fragment()에서 soft_key에 넣는다. at: 보는 좌표의 점
vec3 soft_key_from(vec3 at, mat4 view) {
	return _KeyAt.w > 0.5 ? normalize((view * vec4(_KeyAt.xyz, 1.0)).xyz - at) : vec3(0.0);
}

// 0 그늘, 1 양지
float soft_form(float nl) {
	float wide = smoothstep(_SoftEdge - _SoftWidth, _SoftEdge + _SoftWidth, nl);
	float core = smoothstep(_SoftEdge - _SoftWidth * 0.35, _SoftEdge + _SoftWidth * 0.35, nl);
	return mix(mix(wide, core, _SoftCore), 0.8, _Flat);
}

// 빛 하나가 주는 밝기. shade는 양지에 견준 그늘의 색, edge는 보는 쪽에서 비낀 정도(0 정면, 1 옆), hidden은 가려진 정도(1 열림)
vec3 soft_lit(vec3 normal, vec3 light, float atten, bool directional, float receive, vec3 power, vec3 shade, float edge, float hidden, out float rim_gain) {
	rim_gain = 1.0;
	bool key = !directional && dot(light, soft_key) > 0.9999;
	if (directional && dot(light, soft_back) > 0.9999) {
		rim_gain = 3.0;
		return power * smoothstep(0.0, 0.5, dot(normal, light)) * mix(1.0, atten, receive) * mix(0.2, 1.0, edge * edge);
	}
	float inside = 1.0;
	float cast = atten;
	if (key) {
		// 원뿔의 가장자리에서 서서히 없앤다. 그러지 않으면 그늘에 스미는 몫이 화면의 칸(cluster) 모양으로 끊긴다
		inside = smoothstep(_KeyTo.w, mix(_KeyTo.w, 1.0, 0.35), dot(-light, soft_axis));
		light = soft_key_form;
	}
	if (key || directional) cast = mix(1.0, smoothstep(0.0, 0.85, atten), receive);
	float nl = dot(normal, light);
	float t = soft_form(nl) * cast * mix(1.0, hidden, 0.5);
	float turn = 4.0 * t * (1.0 - t) * (1.0 - _Flat) * _SoftTint.a * soft_blood;
	float fall = mix(1.0 - _SoftFall * (1.0 - _Flat), 1.0, smoothstep(_SoftEdge, 1.0, nl));
	vec3 lit = t * fall * mix(vec3(1.0), _SoftTint.rgb * 1.12, turn);
	return power * inside * (lit + (key || directional ? (1.0 - t) * _SoftFill * hidden : 0.0) * shade);
}

// 이미 쌓인 빛 위에 하나를 더한다. 더할수록 천천히 밝아져 흰 천과 살의 결이 남는다. 빛의 차례와 상관없다
vec3 soft_add(vec3 have, vec3 more) {
	float limit = _SoftLimit / max(_Exposure, 0.001);
	vec3 left = max(vec3(1.0) - have / limit, vec3(0.0));
	return limit * (vec3(1.0) - left * exp(-more / limit));
}

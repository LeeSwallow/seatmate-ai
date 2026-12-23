shader_type spatial;
// 닿는 그림자. 책상에 얹은 손과 팔, 바닥을 딛은 발 아래를 어둡게 한다. 그림자 지도로는 이렇게 얕은 틈이 나오지 않는다.
// 판 하나를 면 바로 위에 덮고, 손가락과 팔을 캡슐로 보아 점마다 얼마나 가리는지 셈한다. 소음이 없어서 움직여도 깜빡이지 않는다.
render_mode unshaded, blend_mul, depth_draw_never, shadows_disabled, cull_disabled;
const int MOST = 32;
uniform vec4 from[MOST]; // 캡슐의 한쪽 끝(판의 좌표)과 반지름
uniform vec4 to[MOST];   // 다른 쪽 끝과 세기
uniform int count = 0;
uniform vec3 color : source_color = vec3(0.29, 0.17, 0.13);
uniform float strength = 0.75;
uniform float reach = 0.05; // 이보다 높이 뜬 것은 그늘을 드리우지 않는다
uniform vec2 half_size = vec2(0.5);
varying vec3 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	float open = 1.0;
	for (int i = 0; i < count; i++) {
		vec3 a = from[i].xyz;
		vec3 ba = to[i].xyz - a;
		float h = clamp(dot(at - a, ba) / max(dot(ba, ba), 0.000001), 0.0, 1.0);
		vec3 d = a + ba * h - at;
		float r = from[i].w;
		float l = max(length(d), r * 0.7);
		float gap = max(d.y - r, 0.0);
		// 위로 열린 하늘에서 캡슐이 차지하는 몫. 가까울수록 짙고, 뜰수록 옅어진다
		float hide = clamp(d.y / l, 0.0, 1.0) * r * r / (l * l);
		open *= 1.0 - clamp(hide * to[i].w, 0.0, 1.0) * (1.0 - smoothstep(0.0, reach, gap));
	}
	vec2 rim = smoothstep(vec2(1.0), vec2(0.9), abs(at.xz) / half_size);
	ALBEDO = mix(vec3(1.0), color, (1.0 - open) * strength * rim.x * rim.y);
}

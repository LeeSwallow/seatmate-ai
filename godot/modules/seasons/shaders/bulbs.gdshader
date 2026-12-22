shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx, shadows_disabled;
// 전구 수십 개를 한 번에 그린다. 빛깔은 전구마다의 색, 반짝임은 전구마다의 값(INSTANCE_CUSTOM)으로 정한다.
// UV.x: 0이면 소켓, 1이면 유리
uniform float power = 3.0;
uniform float on : hint_range(0.0, 1.0) = 1.0;
uniform float twinkle : hint_range(0.0, 1.0) = 1.0; // 움직임을 줄이면 0. 그러면 늘 같은 밝기다
uniform vec3 socket : source_color = vec3(0.12, 0.20, 0.15);
varying flat float level;

// 2.8초에서 7초에 한 번, 밝기의 4분의 1 안쪽으로만 숨을 쉰다. 깜빡이지 않는다
float breathe(vec4 c, float t) {
	return 1.0 - 0.26 * twinkle * (0.5 + 0.5 * sin(6.2832 * (t / mix(2.8, 7.0, c.y) + c.x)));
}

void vertex() {
	level = breathe(INSTANCE_CUSTOM, TIME) * mix(0.82, 1.0, INSTANCE_CUSTOM.z) * on;
}

void fragment() {
	float glass = step(0.5, UV.x);
	float face = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = mix(socket, COLOR.rgb * 0.35, glass);
	ROUGHNESS = mix(0.6, 0.2, glass);
	// 가운데는 하얗게 달아오르고 가장자리로 갈수록 제 색이 난다
	vec3 hot = mix(COLOR.rgb, vec3(1.0, 0.93, 0.80), 0.55 * pow(face, 3.0));
	EMISSION = hot * glass * power * level * mix(0.55, 1.0, face);
}

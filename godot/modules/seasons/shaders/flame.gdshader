shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// 등불의 불꽃. 카메라 쪽으로 선 판 하나.
uniform float on : hint_range(0.0, 1.0) = 1.0;
uniform float lively : hint_range(0.0, 1.0) = 1.0; // 움직임을 줄이면 0
uniform float power = 2.2;
void vertex() {
	vec4 at = MODELVIEW_MATRIX * vec4(0.0, VERTEX.y, 0.0, 1.0);
	at.x += VERTEX.x;
	POSITION = PROJECTION_MATRIX * at;
}
void fragment() {
	vec2 p = vec2(UV.x - 0.5, 1.0 - UV.y);
	float lean = lively * (sin(TIME * 2.3) + 0.5 * sin(TIME * 5.1)) * 0.035 * p.y;
	float wide = 0.30 * sqrt(clamp(p.y / 0.28, 0.0, 1.0)) * pow(clamp((1.0 - p.y) / 0.72, 0.0, 1.0), 0.8);
	float d = abs(p.x + lean) / max(wide, 0.001);
	float k = smoothstep(1.0, 0.25, d) * step(0.0, p.y);
	vec3 c = mix(vec3(1.0, 0.36, 0.07), vec3(1.0, 0.86, 0.52), smoothstep(0.9, 0.1, d) * smoothstep(1.0, 0.35, p.y));
	ALBEDO = c * k * power * on;
}

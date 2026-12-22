shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, shadows_disabled, specular_schlick_ggx;
// 스노볼의 유리. 가장자리만 하얗게 뜨고 가운데는 비어 보인다.
uniform vec3 rim : source_color = vec3(0.86, 0.93, 1.0);
uniform float body = 0.04;
uniform vec3 room = vec3(0.5); // 방의 밝기
void fragment() {
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = rim;
	ROUGHNESS = 0.04;
	SPECULAR = 0.9;
	ALPHA = body + edge * 0.45;
	// 위쪽에 창이 비친 자국 하나
	vec3 up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	float glint = smoothstep(0.93, 0.965, dot(up, normalize(vec3(-0.35, 0.72, 0.60))));
	EMISSION = room * (edge * 0.10 + glint * 0.7);
	ALPHA = max(ALPHA, glint * 0.55);
}

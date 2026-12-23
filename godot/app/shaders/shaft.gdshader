shader_type spatial;
// 창에서 들어오는 빛줄기. (웹 room.ts의 shafts)
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform sampler2D depth : hint_depth_texture, filter_nearest;
uniform vec3 dir; uniform vec3 color; uniform float power;
void vertex() { VERTEX += dir * UV.y * 3.0; }
void fragment() {
	float edge = smoothstep(0.0, 0.35, UV.x) * smoothstep(1.0, 0.65, UV.x);
	float a = edge * pow(max(0.0, 1.0 - UV.y), 1.4) * smoothstep(0.0, 0.08, UV.y) * (0.9 + 0.1 * sin(TIME * 0.35 + UV.x * 4.0));
	// 물건에 닿는 자리에서 옅어진다. 그러지 않으면 빛의 판이 머리칼과 옷을 줄로 자른다
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth, SCREEN_UV).r, 1.0);
	a *= smoothstep(0.02, 0.7, VERTEX.z - behind.z / behind.w);
	ALBEDO = color * a * power * 0.5;
}

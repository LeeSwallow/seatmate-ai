shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;
// 물건이 닿은 자리의 옅은 그늘. 둥근 판 하나.
uniform vec3 tint : source_color = vec3(0.16, 0.10, 0.09);
uniform float strength : hint_range(0.0, 1.0) = 0.5;
uniform float inside : hint_range(0.0, 0.95) = 0.6; // 물건이 차지하는 만큼
void fragment() {
	float d = length(UV - 0.5) * 2.0;
	float k = clamp((1.0 - d) / (1.0 - inside), 0.0, 1.0);
	ALBEDO = tint;
	ALPHA = strength * k * k * (3.0 - 2.0 * k);
}

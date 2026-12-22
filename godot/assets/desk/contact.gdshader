shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, cull_back;
// 물건이 책상에 닿은 자리의 옅은 그늘. 물건의 네모보다 blur만큼 큰 판에 그린다. 그림을 쓰지 않는다.
uniform vec2 inside = vec2(0.1, 0.1); // 물건의 가로, 세로(미터)
uniform float blur = 0.01;            // 번지는 거리(미터)
uniform float corner = 0.006;
uniform float strength : hint_range(0.0, 1.0) = 0.5;
uniform vec3 tint : source_color = vec3(0.16, 0.10, 0.09);

void fragment() {
	vec2 at = (UV - 0.5) * (inside + blur * 2.0);
	vec2 q = abs(at) - inside * 0.5 + corner;
	float d = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - corner;
	float k = clamp(1.0 - d / blur, 0.0, 1.0);
	ALBEDO = tint;
	ALPHA = strength * k * k * (3.0 - 2.0 * k);
}

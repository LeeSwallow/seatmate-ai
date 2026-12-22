shader_type spatial;
// 윤이 나는 책상. 거울 카메라로 그린 그림을 나뭇결 위에 흐리게 비춘다. (웹 stage/gloss.ts)
uniform sampler2D base_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_map : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mirror : filter_linear, repeat_disable;
uniform float strength = 0.55;
uniform float normal_scale = 0.6;
void fragment() {
	vec3 base = texture(base_map, UV).rgb;
	vec3 bump = texture(normal_map, UV).rgb;
	ALBEDO = base;
	ROUGHNESS = texture(orm_map, UV).g;
	NORMAL_MAP = bump;
	NORMAL_MAP_DEPTH = normal_scale;
	vec3 up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	if (up.y > 0.9) {
		// 거울 속 그림은 위아래가 뒤집혀 있다. 결을 따라 조금 흔들고 세로로 흐린다
		vec2 at = vec2(SCREEN_UV.x, 1.0 - SCREEN_UV.y) + (bump.xy - 0.5) * 0.012;
		vec3 shine = vec3(0.0);
		for (int i = -3; i <= 3; i++) shine += min(texture(mirror, at + vec2(0.0, float(i) * 0.005)).rgb, vec3(4.0));
		vec3 eye = (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz;
		float slope = 1.0 - abs(eye.y);
		EMISSION = shine / 7.0 * strength * dot(base, vec3(0.333)) / 0.4 * (0.05 + 0.75 * slope * slope * slope);
	}
}

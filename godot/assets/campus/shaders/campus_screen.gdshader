shader_type spatial;
// 내려오는 스크린. down이 0이면 말려 있고 1이면 다 내려온다. 그림은 천에 붙어 함께 내려온다
render_mode cull_disabled;
uniform sampler2D slide_map : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float down : hint_range(0.0, 1.0) = 0.0;
uniform float power : hint_range(0.0, 1.5) = 0.0; // 빔프로젝터의 밝기
uniform vec2 cloth = vec2(2.48, 1.62);
uniform vec4 picture = vec4(0.04, 0.03, 2.40, 1.50); // 천에서 그림이 놓이는 곳(왼쪽, 아래, 너비, 높이)
void vertex() { VERTEX.y *= down; }
void fragment() {
	vec2 at = vec2(UV.x * cloth.x, (1.0 - UV.y) * cloth.y * down);
	vec2 p = (at - picture.xy) / picture.zw;
	bool inside = p.x > 0.0 && p.x < 1.0 && p.y > 0.0 && p.y < 1.0;
	ALBEDO = inside ? vec3(0.86) : (p.y >= 1.0 ? vec3(0.05) : vec3(0.08));
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
	if (inside) EMISSION = texture(slide_map, vec2(p.x, 1.0 - p.y)).rgb * power;
}

shader_type spatial;
// 땅에 떨어진 잎. 정점색 B가 0이면 은행잎, 1이면 벚꽃잎(또는 벚나무 낙엽)
render_mode unshaded, shadows_disabled, fog_disabled, ambient_light_disabled;
#include "campus_light.gdshaderinc"
uniform sampler2D leaf_map : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 ginkgo : source_color = vec3(0.95, 0.8, 0.35);
uniform vec3 cherry : source_color = vec3(0.98, 0.84, 0.88);
uniform float ginkgo_amount : hint_range(0.0, 1.0) = 0.0;
uniform float cherry_amount : hint_range(0.0, 1.0) = 0.0;
varying vec3 spot;

void vertex() { spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec4 leaf = texture(leaf_map, UV);
	float amount = mix(ginkgo_amount, cherry_amount, COLOR.b);
	if (leaf.a * amount < 0.35) discard;
	vec3 c = mix(ginkgo, cherry, COLOR.b) * (0.75 + leaf.g * 0.35) * (sun_color * 0.62 + sky_color * 0.8 + LAMP * night * 0.08);
	ALBEDO = hazed(c, distance(spot, CAMERA_POSITION_WORLD));
}

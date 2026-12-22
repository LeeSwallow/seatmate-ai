shader_type spatial;
// 땅과 건물. 빛은 미리 구운 세 갈래(R 해, G 하늘, B 밤의 등불)에 시각마다의 색을 곱해 만든다.
// 정점색: R 불이 켜지는 차례, G 밤의 밝기
render_mode unshaded, shadows_disabled, fog_disabled, ambient_light_disabled;
#include "campus_light.gdshaderinc"
uniform sampler2D albedo_map : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D emission_map : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D light_map : filter_linear_mipmap, repeat_disable;
uniform float window_power = 1.5;
varying vec3 spot;
varying vec3 up;

void vertex() {
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	up = MODEL_NORMAL_MATRIX * NORMAL;
}

void fragment() {
	vec3 paint = texture(albedo_map, UV).rgb;
	vec3 l = texture(light_map, UV2).rgb;
	paint = mix(paint, vec3(0.86, 0.9, 0.96), snow * smoothstep(0.55, 0.85, up.y) * smoothstep(0.25, 0.6, l.g));
	vec3 c = paint * (sun_color * l.r * 2.1 + sky_color * l.g + LAMP * l.b * night * 2.6);
	float lit = COLOR.g * smoothstep(COLOR.r * 0.7, COLOR.r * 0.7 + 0.25, night);
	c += texture(emission_map, UV).rgb * vec3(1.0, 0.72, 0.38) * lit * window_power;
	ALBEDO = hazed(c, distance(spot, CAMERA_POSITION_WORLD));
}

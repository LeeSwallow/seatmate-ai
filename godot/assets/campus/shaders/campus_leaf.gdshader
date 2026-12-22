shader_type spatial;
// 잎. 모양(그림)과 색(dark, light)을 나눠 두어 계절마다 색만 바꾼다.
// 정점색: R 그늘에서 볕까지, G 바람에 흔들리는 정도, B 잎 조각마다의 번호(잎이 지는 차례, 떨어진 잎은 종류)
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, ambient_light_disabled;
#include "campus_light.gdshaderinc"
uniform sampler2D leaf_map : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 dark : source_color = vec3(0.35, 0.52, 0.38);
uniform vec3 light : source_color = vec3(0.6, 0.76, 0.5);
uniform float amount : hint_range(0.0, 1.0) = 1.0; // 남은 잎. 0이면 가지만 남는다
uniform float cut = 0.42;
varying vec3 spot;
varying vec3 side;

void vertex() {
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	side = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	float gust = sin(TIME * 0.9 + spot.x * 0.21 + spot.z * 0.13) * 0.6 + sin(TIME * 2.3 + spot.x * 0.9) * 0.4;
	VERTEX += vec3(0.075, 0.02, 0.04) * gust * COLOR.g;
	if (COLOR.b * 0.96 + 0.02 > amount || (COLOR.g == 0.0 && COLOR.b == 0.0 && amount < 0.85)) VERTEX = vec3(0.0);
}

void fragment() {
	vec4 leaf = texture(leaf_map, UV);
	if (leaf.a < cut) discard;
	vec3 n = normalize(side);
	float k = (dot(n, SUN) * 0.5 + 0.5) * (0.42 + 0.58 * COLOR.r) + (leaf.g - 0.5) * 0.22 + (COLOR.b - 0.5) * 0.08;
	// 세 단계로 나눠 칠한 그림처럼 보이게 한다
	vec3 paint = mix(dark * 0.72, dark, smoothstep(0.20, 0.27, k));
	paint = mix(paint, light, smoothstep(0.40, 0.47, k));
	paint = mix(paint, min(light * 1.22, vec3(1.0)), smoothstep(0.62, 0.68, k));
	paint = mix(paint, vec3(0.88, 0.92, 0.98), snow * smoothstep(0.35, 0.75, n.y + (leaf.g - 0.5) * 0.7));
	vec3 c = paint * (sun_color * smoothstep(0.18, 0.62, k) * 0.95 + sky_color * (0.55 + 0.35 * COLOR.r));
	c += paint * LAMP * night * 0.05 * (1.0 - COLOR.r);
	ALBEDO = hazed(c, distance(spot, CAMERA_POSITION_WORLD));
}

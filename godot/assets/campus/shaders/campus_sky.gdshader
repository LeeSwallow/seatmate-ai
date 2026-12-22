shader_type spatial;
// 창밖의 하늘. 커다란 공의 안쪽에 그린다. 구름 그림은 R 뭉게구름, G 옅은 띠구름, B 볕을 받는 쪽
render_mode unshaded, cull_front, shadows_disabled, fog_disabled, ambient_light_disabled, depth_draw_never;
uniform sampler2D cloud_map : filter_linear_mipmap, repeat_enable;
uniform vec3 top = vec3(0.1, 0.38, 0.79);
uniform vec3 bottom = vec3(0.7, 0.86, 0.96);
uniform vec3 sun_color = vec3(1.0);
uniform vec3 sun_at = vec3(0.3, 0.4, -0.8);
uniform float glow = 0.3;
uniform float night : hint_range(0.0, 1.0) = 0.0;
uniform float cover : hint_range(0.0, 1.0) = 0.9; // 구름의 진하기. 비 오는 날은 1에 가깝게 하고 gray를 올린다
uniform float gray : hint_range(0.0, 1.0) = 0.0;
varying vec3 way;

float hash(vec2 v) { return fract(sin(dot(v, vec2(127.1, 311.7))) * 43758.5453); }

void vertex() { way = VERTEX; }

void fragment() {
	vec3 d = normalize(way);
	float high = degrees(asin(d.y)), turn = degrees(atan(d.x, -d.z));
	vec3 c = mix(bottom, top, smoothstep(-2.0, 34.0, high));
	vec2 at = vec2(turn / 120.0 + 0.46 + TIME * 0.00035, 1.0 - clamp((high + 2.0) / 30.0, 0.0, 1.0));
	vec3 cloud = texture(cloud_map, at).rgb;
	float edge = 1.0 - smoothstep(24.0, 28.0, high);
	vec3 shade = mix(mix(bottom, top, 0.35), bottom, 0.45) * (1.0 - night * 0.35);
	vec3 bright = mix(bottom, vec3(1.0), 0.62 * (1.0 - night)) + sun_color * 0.10 * (1.0 - night);
	vec3 puff = mix(shade, bright, smoothstep(0.25, 0.75, cloud.g) * 0.55 + smoothstep(0.3, 0.95, cloud.b) * 0.45);
	c = mix(c, puff, smoothstep(0.35, 0.62, cloud.r) * edge * cover * (1.0 - gray * 0.6));
	c = mix(c, mix(bottom, vec3(1.0), 0.35 * (1.0 - night)), cloud.g * (1.0 - cloud.r) * 0.5 * edge);
	c = mix(c, mix(bottom, top, 0.4), gray * 0.75);
	float near = max(dot(d, normalize(sun_at)), 0.0);
	c += sun_color * glow * (0.5 * pow(near, 18.0) + 0.9 * smoothstep(0.9988, 0.9992, near)) * (1.0 - gray);
	vec2 cell = floor(vec2(turn, high) * 5.0);
	c += night * step(0.9945, hash(cell)) * smoothstep(3.0, 16.0, high) * (0.25 + 0.6 * hash(cell + 7.0)) * (1.0 - cloud.r) * (1.0 - gray);
	ALBEDO = c;
}

shader_type canvas_item;
// 화면 가장자리를 어둡게. 웹 film.ts의 비네트와 같은 식이다
render_mode blend_mul, unshaded;
uniform float strength = 0.3;
void fragment() {
	float aspect = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	vec2 v = (UV - vec2(0.5, 0.48)) * vec2(mix(1.0, aspect, 0.35), 1.0);
	float dark = 1.0 - strength * smoothstep(0.32, 0.95, length(v));
	COLOR = vec4(vec3(pow(dark, 1.0 / 2.2)), 1.0);
}

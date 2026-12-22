shader_type spatial;
// 태블릿 화면. SubViewport 그림에는 밉맵이 없어서 멀거나 비스듬하면 글자가 부서진다.
// 화면의 한 점이 덮는 넓이를 4×4로 나눠 읽어 고르게 줄인다.
uniform sampler2D page : source_color, filter_linear, repeat_disable;
uniform float power = 0.85;
void fragment() {
	vec2 dx = dFdx(UV), dy = dFdy(UV);
	vec2 size = vec2(textureSize(page, 0));
	vec3 sum = vec3(0.0);
	if (max(length(dx * size), length(dy * size)) < 1.1) {
		sum = texture(page, UV).rgb;
	} else {
		for (int i = 0; i < 16; i++)
			sum += texture(page, UV + dx * ((float(i % 4) + 0.5) / 4.0 - 0.5) + dy * ((float(i / 4) + 0.5) / 4.0 - 0.5)).rgb;
		sum /= 16.0;
	}
	ALBEDO = vec3(0.0);
	ROUGHNESS = 0.12;
	EMISSION = sum * power;
}

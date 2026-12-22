shader_type spatial;
// 켜진 화면. 태블릿, 휴대폰, 모니터가 함께 쓴다.
// SubViewport 그림에는 밉맵이 없다. 멀거나 비스듬하면 글자가 부서지므로 한 점이 덮는 넓이를 4x4로 나눠 읽는다.
// 글자가 화면과 1:1에 가까우면 한 번만 읽어서 가장 또렷하고 가장 싸다.
uniform sampler2D page : source_color, filter_linear_mipmap, repeat_disable;
uniform float power : hint_range(0.0, 2.0) = 0.9; // 0이면 꺼진 화면
uniform float gloss : hint_range(0.0, 1.0) = 0.3; // 유리의 거칠기
uniform bool mipmapped = false; // 파일로 만든 그림처럼 밉맵이 있으면 참

void fragment() {
	vec2 dx = dFdx(UV), dy = dFdy(UV);
	vec2 size = vec2(textureSize(page, 0));
	vec3 sum = vec3(0.0);
	if (mipmapped) {
		sum = texture(page, UV).rgb;
	} else if (max(length(dx * size), length(dy * size)) < 1.15) {
		sum = textureLod(page, UV, 0.0).rgb;
	} else {
		for (int i = 0; i < 16; i++) {
			sum += textureLod(page, UV + dx * ((float(i % 4) + 0.5) / 4.0 - 0.5) + dy * ((float(i / 4) + 0.5) / 4.0 - 0.5), 0.0).rgb;
		}
		sum /= 16.0;
	}
	ALBEDO = vec3(0.012, 0.013, 0.016);
	ROUGHNESS = gloss;
	SPECULAR = 0.22; // 전등이 비쳐 글자를 가리지 않을 만큼만
	EMISSION = sum * power;
}

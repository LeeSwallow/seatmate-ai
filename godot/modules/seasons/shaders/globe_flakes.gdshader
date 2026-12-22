shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// 스노볼 속의 눈. 흔든 뒤 지난 시간(age)만으로 자리가 정해진다. 다 가라앉으면 더 계산할 것이 없다.
uniform float age = 100.0;
uniform float swirl = 0.0;     // 지금까지 돈 각도
uniform float radius = 0.040;
uniform float ground = -0.022; // 공 가운데에서 본 바닥
uniform float size = 0.0011;
uniform vec3 tint = vec3(1.0);

void vertex() {
	vec4 s = INSTANCE_CUSTOM;
	float up = smoothstep(0.0, 0.5, age);                          // 떠오름
	float down = clamp((age - 0.5 - s.w * 5.0) / mix(5.0, 11.0, s.z), 0.0, 1.0); // 하나씩 가라앉음
	float high = mix(ground, radius * 0.86, s.y);
	float y = mix(ground, high, up * (1.0 - down * down * (3.0 - 2.0 * down)));
	float room = sqrt(max(radius * radius * 0.88 - y * y, 0.0));
	float a = s.x * 6.2832 + swirl * mix(0.6, 1.2, s.z) * step(ground + 0.0006, y) + s.w * 3.0;
	float r = room * sqrt(s.z);
	vec3 p = vec3(cos(a) * r, y, sin(a) * r);
	vec4 at = MODELVIEW_MATRIX * vec4(p, 1.0);
	at.xyz += vec3(VERTEX.xy, 0.0) * size * mix(0.7, 1.4, s.w);
	POSITION = PROJECTION_MATRIX * at;
}

void fragment() {
	ALBEDO = tint;
	ALPHA = smoothstep(1.0, 0.4, length(UV - 0.5) * 2.0);
}

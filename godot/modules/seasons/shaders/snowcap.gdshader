shader_type spatial;
render_mode diffuse_lambert_wrap, specular_schlick_ggx;
// 쌓인 눈. amount를 올리면 두꺼워진다. UV = 미터 단위의 자리
uniform float amount : hint_range(0.0, 1.0) = 0.5;
uniform vec3 tint : source_color = vec3(0.93, 0.96, 1.0);
uniform vec3 deep : source_color = vec3(0.62, 0.74, 0.93); // 그늘진 눈은 파랗다
varying vec3 at;

float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453); }
float noise(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y); }

void vertex() {
	float lump = 0.62 + 0.38 * noise(vec2(UV.x * 4.0, 3.0)) + 0.18 * noise(vec2(UV.x * 13.0, 9.0));
	VERTEX.y *= smoothstep(0.0, 0.12, amount) * mix(0.25, 1.0, amount) * lump;
	at = VERTEX;
}

void fragment() {
	float grain = noise(UV * 260.0) - 0.5;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(grain, 0.0, noise(UV * 240.0 + 7.0) - 0.5, 0.0)).xyz * 0.22);
	float up = clamp(dot(NORMAL, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz), 0.0, 1.0);
	ALBEDO = mix(deep, tint, 0.35 + 0.65 * up);
	ROUGHNESS = 0.85;
	SPECULAR = 0.25;
	BACKLIGHT = vec3(0.10, 0.14, 0.20);
	ALPHA = smoothstep(0.02, 0.10, amount);
	ALPHA_SCISSOR_THRESHOLD = 0.5;
}

shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// 코코아의 김.
uniform vec3 tint = vec3(1.0);
uniform float strength = 0.16;
float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453); }
float noise(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y); }
void vertex() {
	vec4 at = MODELVIEW_MATRIX * vec4(0.0, VERTEX.y, 0.0, 1.0);
	at.x += VERTEX.x;
	POSITION = PROJECTION_MATRIX * at;
}
void fragment() {
	vec2 p = vec2(UV.x - 0.5, 1.0 - UV.y);
	float bend = (noise(vec2(p.y * 2.2 - TIME * 0.22, 1.0)) - 0.5) * 0.5 * p.y;
	float n = noise(vec2((p.x + bend) * 7.0, p.y * 3.0 - TIME * 0.30)) * 0.6 + noise(vec2((p.x + bend) * 13.0, p.y * 6.0 - TIME * 0.42)) * 0.4;
	float side = smoothstep(0.42, 0.05, abs(p.x + bend) + p.y * 0.08);
	ALBEDO = tint;
	ALPHA = smoothstep(0.42, 0.78, n) * side * smoothstep(0.0, 0.18, p.y) * smoothstep(1.0, 0.35, p.y) * strength;
}

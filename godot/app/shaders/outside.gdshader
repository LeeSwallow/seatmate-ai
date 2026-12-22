shader_type spatial;
// 창밖 하늘. (웹 room.ts의 하늘 셰이더)
render_mode unshaded, shadows_disabled, fog_disabled;
uniform vec3 top; uniform vec3 bottom; uniform vec3 glow;
uniform vec2 sun_at; uniform float night;
float hash(vec2 v) { return fract(sin(dot(v, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 v) { vec2 i = floor(v), f = fract(v); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y); }
void fragment() {
	vec2 p = vec2(UV.x, 1.0 - UV.y);
	vec3 c = mix(bottom, top, smoothstep(0.36, 0.78, p.y));
	float cloud = noise(p * vec2(15.0, 26.0)) * 0.6 + noise(p * vec2(38.0, 60.0)) * 0.4;
	c = mix(c, mix(bottom, vec3(1.0), 0.45), smoothstep(0.56, 0.8, cloud) * 0.5 * (1.0 - night));
	float d = distance(p * vec2(52.0, 14.0), sun_at * vec2(52.0, 14.0));
	c += glow * (0.55 * exp(-d * 0.45) + 0.5 * smoothstep(0.55, 0.42, d));
	c += night * step(0.9965, hash(floor(p * vec2(520.0, 140.0)))) * smoothstep(0.5, 0.75, p.y) * 0.7;
	ALBEDO = c;
}

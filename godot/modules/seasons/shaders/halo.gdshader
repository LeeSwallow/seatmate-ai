shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// 전구 둘레의 옅은 번짐. 늘 카메라를 본다.
uniform float power = 0.35;
uniform float on : hint_range(0.0, 1.0) = 1.0;
uniform float twinkle : hint_range(0.0, 1.0) = 1.0;
uniform float size = 0.05;
varying flat float level;

void vertex() {
	vec4 c = INSTANCE_CUSTOM;
	level = (1.0 - 0.26 * twinkle * (0.5 + 0.5 * sin(6.2832 * (TIME / mix(2.8, 7.0, c.y) + c.x)))) * mix(0.82, 1.0, c.z) * on;
	vec4 at = MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0);
	at.xyz += vec3(VERTEX.xy * size, 0.0) - normalize(at.xyz) * 0.012;
	POSITION = PROJECTION_MATRIX * at;
}

void fragment() {
	float d = length(UV - 0.5) * 2.0;
	float k = clamp(1.0 - d, 0.0, 1.0);
	ALBEDO = COLOR.rgb * (k * k * k) * power * level;
}

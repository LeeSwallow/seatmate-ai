shader_type spatial;
// 창유리. 아주 옅은 빛과 비스듬한 윤기만 얹는다. 밤에는 방 안이 살짝 비친 듯이 따뜻해진다
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec3 color = vec3(0.8, 0.9, 1.0);
uniform float strength = 1.0;
varying vec3 spot;
void vertex() { spot = VERTEX; }
void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD;
	float line = spot.x * 0.8 + spot.y - eye.x * 0.18;
	float band = smoothstep(0.42, 0.46, fract(line * 0.52)) * smoothstep(0.62, 0.58, fract(line * 0.52));
	band += 0.6 * smoothstep(0.66, 0.68, fract(line * 0.52)) * smoothstep(0.72, 0.70, fract(line * 0.52));
	ALBEDO = color;
	ALPHA = (0.025 + 0.055 * band * smoothstep(0.9, 2.4, spot.y)) * strength;
}

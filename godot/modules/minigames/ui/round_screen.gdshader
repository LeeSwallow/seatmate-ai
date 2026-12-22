shader_type canvas_item;
// 게임 화면의 네 귀를 둥글게 깎는다.
uniform vec2 box = vec2(1200.0, 720.0);
uniform float radius = 18.0;

void fragment() {
	vec2 p = abs(UV * box - box * 0.5) - (box * 0.5 - radius);
	float d = length(max(p, 0.0)) + min(max(p.x, p.y), 0.0) - radius;
	COLOR = texture(TEXTURE, UV);
	COLOR.a *= 1.0 - smoothstep(-0.75, 0.75, d);
}

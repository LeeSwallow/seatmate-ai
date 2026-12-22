shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// 창밖의 눈. 자리는 눈송이마다의 값과 시계로 계산한다. 끝까지 내려가면 위에서 다시 내린다.
uniform vec3 box = vec3(9.0, 4.0, 4.0);
uniform float clock = 0.0;     // 초. 코드가 넣는다. 멈추면 눈도 멈춘다
uniform float fall = 0.42;     // 초속 몇 미터
uniform float wind = 0.10;
uniform float size = 0.011;
uniform vec3 tint = vec3(1.0);
uniform float fade = 1.0;
varying flat float alpha;

void vertex() {
	vec4 s = INSTANCE_CUSTOM;
	float speed = fall * mix(0.7, 1.25, s.w);
	float down = fract(s.y - clock * speed / box.y);
	vec3 p;
	p.y = box.y * down;
	p.x = box.x * (fract(s.x + clock * wind / box.x) - 0.5) + sin(clock * (0.6 + s.w) + s.z * 50.0) * 0.07;
	p.z = box.z * (s.z - 0.5) + cos(clock * (0.5 + s.x * 0.5) + s.y * 40.0) * 0.05;
	alpha = smoothstep(0.0, 0.08, down) * smoothstep(1.0, 0.92, down) * fade;
	vec4 at = MODELVIEW_MATRIX * vec4(p, 1.0);
	at.xyz += vec3(VERTEX.xy, 0.0) * size * mix(0.6, 1.5, s.x * s.w + s.y * 0.3);
	POSITION = PROJECTION_MATRIX * at;
}

void fragment() {
	float d = length(UV - 0.5) * 2.0;
	ALBEDO = tint;
	ALPHA = smoothstep(1.0, 0.15, d) * 0.9 * alpha;
}

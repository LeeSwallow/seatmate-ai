shader_type sky;
// 방의 은은한 빛과 물건에 비치는 창. 화면에는 보이지 않고 반사와 주변광에만 쓴다. (웹 HemisphereLight + stage/ambience.ts)
uniform vec3 room = vec3(0.8);      // 선형 색 × 세기 / π
uniform vec3 wall = vec3(0.3);
uniform vec3 pane_low = vec3(1.0);
uniform vec3 pane_high = vec3(1.0);
uniform vec3 lamp = vec3(0.0);
const vec3 GROUND = vec3(0.485, 0.275, 0.156); // #b98f6e
void sky() {
	vec3 d = EYEDIR;
	vec3 c = mix(room * GROUND, room, smoothstep(-0.6, 0.6, d.y)) + wall;
	// 창은 -z 쪽. 가로로 여러 칸, 위아래 두 칸
	if (d.z < -0.05) {
		vec2 at = d.xy / -d.z * 2.4;
		float bar = smoothstep(0.47, 0.42, abs(fract(at.x) - 0.5));
		float inside = step(abs(at.x), 4.2) * bar;
		c += pane_low * inside * smoothstep(-0.22, -0.18, at.y) * smoothstep(0.52, 0.48, at.y);
		c += pane_high * inside * smoothstep(0.58, 0.62, at.y) * smoothstep(1.32, 1.28, at.y);
	}
	c += lamp * smoothstep(0.985, 0.995, dot(d, normalize(vec3(0.8, 0.3, -0.75))));
	COLOR = c;
}

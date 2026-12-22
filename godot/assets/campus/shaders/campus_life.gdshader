shader_type spatial;
// 창밖의 사람, 줄기, 가로등, 의자. 그림 없이 정점색으로 칠한다.
// UV.x: 자리마다 다른 옷 색을 입히는 정도, UV.y: 다리(1 왼쪽, -1 오른쪽), 0.5는 밤에 켜지는 등
// INSTANCE_CUSTOM: rgb 옷 색(선형), a 걸어서 오가는 거리(m)
render_mode unshaded, shadows_disabled, fog_disabled, ambient_light_disabled;
#include "campus_light.gdshaderinc"
uniform bool walks = false;
varying vec3 spot;
varying vec3 side;
varying flat vec3 coat;

void vertex() {
	coat = vec3(1.0);
	if (walks) {
		coat = INSTANCE_CUSTOM.rgb;
		float far = INSTANCE_CUSTOM.a, seed = fract(float(INSTANCE_ID) * 0.618);
		if (far > 0.5) {
			float pace = 1.05 + seed * 0.35;
			float t = TIME * pace / far + seed * 2.0; // 0에서 1까지 갔다가 1에서 2까지 돌아온다
			float leg = mod(t, 2.0), way = leg < 1.0 ? 1.0 : -1.0;
			float beat = TIME * pace * 4.4 + seed * 6.28;
			if (abs(UV.y) > 0.9) VERTEX.z += sin(beat) * UV.y * (0.84 - VERTEX.y) * 0.42;
			VERTEX.y += abs(sin(beat)) * 0.022;
			VERTEX.xz *= way;
			NORMAL.xz *= way;
			VERTEX.z += (leg < 1.0 ? leg : 2.0 - leg) * far - far * 0.5;
		} else {
			VERTEX.x += sin(TIME * (0.7 + seed * 0.5) + seed * 6.28) * 0.018 * VERTEX.y;
		}
	}
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	side = MODEL_NORMAL_MATRIX * NORMAL;
}

void fragment() {
	vec3 n = normalize(side);
	vec3 paint = COLOR.rgb * mix(vec3(1.0), coat, clamp(UV.x, 0.0, 1.0));
	vec3 c = shaded(paint, n, 0.85) + paint * LAMP * night * 0.10;
	if (abs(UV.y - 0.5) < 0.1) c += vec3(1.0, 0.66, 0.32) * night * 2.4;
	ALBEDO = hazed(c, distance(spot, CAMERA_POSITION_WORLD));
}

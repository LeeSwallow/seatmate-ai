// 창밖이 함께 쓰는 빛. 색은 모두 선형이다. 값은 campus_room.gd의 apply()가 넣는다.
uniform vec3 sun_color = vec3(1.0, 0.95, 0.85);
uniform vec3 sky_color = vec3(0.45, 0.62, 0.85);
uniform vec3 haze_color = vec3(0.7, 0.82, 0.95);
uniform float night : hint_range(0.0, 1.0) = 0.0;
uniform float snow : hint_range(0.0, 1.0) = 0.0;
const vec3 SUN = vec3(0.686, 0.588, 0.429); // outside.py가 빛을 구운 방향과 같다
const vec3 LAMP = vec3(1.0, 0.56, 0.22);

// 멀수록 하늘빛에 묻힌다
vec3 hazed(vec3 c, float far) {
	return mix(c, haze_color, 0.62 * (1.0 - exp(-max(far - 25.0, 0.0) / 130.0)));
}

// 그림에 구워 두지 못한 물건(사람, 줄기, 깃발)의 빛
vec3 shaded(vec3 paint, vec3 n, float reach) {
	float k = smoothstep(-0.15, 0.55, dot(n, SUN));
	return paint * (sun_color * k * reach + sky_color * (0.62 + 0.3 * n.y));
}

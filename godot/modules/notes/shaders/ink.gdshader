// 볼펜, 만년필, 연필. 띠를 붓 굵기만큼 벌리고, 가장자리와 둥근 끝을 픽셀마다 계산해 깎는다.
// 확대해도 다시 만들 것이 없고, 다중 표본(MSAA)을 켜지 않아도 가장자리가 부드럽다.
shader_type canvas_item;
render_mode unshaded;

varying vec2 tip;   // 붓 가운데에서 잰 자리
varying float rad;  // 붓의 반지름
varying float px;   // 종이 0.1mm가 화면에서 차지하는 픽셀
varying float kind; // 도구. 2는 연필
varying vec2 spot;  // 종이 위의 자리

float hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

float grain(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	mat4 m = CANVAS_MATRIX * MODEL_MATRIX;
	px = length(m[0].xy);
	float reach = CUSTOM0.z + 0.75 / px;
	spot = VERTEX + CUSTOM0.xy * reach;
	VERTEX = spot;
	tip = UV * reach;
	rad = CUSTOM0.z;
	kind = CUSTOM0.w;
}

void fragment() {
	float r = rad * px;
	float cover = clamp(r - length(tip) * px + 0.5, 0.0, 1.0);
	cover *= min(1.0, 2.0 * r / (r + 0.5)); // 픽셀보다 가는 선은 그만큼 흐리게
	if (kind > 1.5) {
		// 종이의 결. 진하게 누를수록 골까지 채워진다
		float g = grain(spot * 0.42) * 0.6 + grain(spot * 0.95 + 17.0) * 0.4;
		float see = smoothstep(0.35, 1.2, px); // 작게 볼 때는 결을 없애 얼룩지지 않게 한다
		cover *= mix(1.0, smoothstep(0.72 - COLOR.a, 1.02 - COLOR.a * 0.55, g + 0.28), see);
	}
	COLOR.a *= cover;
}

// 형광펜. 종이와 글씨에 색을 곱하므로 줄과 글씨가 비쳐 보인다.
shader_type canvas_item;
render_mode unshaded, blend_mul;

varying vec2 tip;
varying float rad;
varying float px;

void vertex() {
	mat4 m = CANVAS_MATRIX * MODEL_MATRIX;
	px = length(m[0].xy);
	float reach = CUSTOM0.z + 0.75 / px;
	VERTEX += CUSTOM0.xy * reach;
	tip = UV * reach;
	rad = CUSTOM0.z;
}

void fragment() {
	// 납작한 촉: 끝이 둥근 네모에 가깝다
	vec2 q = abs(tip) / max(rad, 0.001);
	float box = pow(pow(q.x, 5.0) + pow(q.y, 5.0), 0.2);
	float cover = clamp((1.0 - box) * rad * px + 0.5, 0.0, 1.0);
	COLOR = vec4(mix(vec3(1.0), COLOR.rgb, cover * COLOR.a), 1.0);
}

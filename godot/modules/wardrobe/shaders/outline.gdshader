shader_type spatial;
// 외곽선. 캐릭터의 MToon 외곽선과 같은 굵기 셈이다(_OutlineWidth 1 = 1cm).
render_mode unshaded, cull_front, shadows_disabled;
uniform float _OutlineWidth = 0.075;
uniform vec4 _OutlineColor : source_color = vec4(0.2745, 0.0902, 0.1255, 1.0);

void vertex() {
	VERTEX += normalize(NORMAL) * 0.01 * _OutlineWidth;
}

void fragment() {
	ALBEDO = _OutlineColor.rgb;
}

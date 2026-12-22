shader_type spatial;
// 물건의 외곽선. 뒷면을 바깥으로 조금 부풀린다. 캐릭터의 외곽선과 같은 방식이다. (웹 props.ts의 outline)
render_mode unshaded, cull_front, shadows_disabled;
uniform float width = 0.0011;
uniform vec4 color : source_color = vec4(0.29, 0.204, 0.2, 1.0);
void vertex() { VERTEX += normalize(NORMAL) * width; }
void fragment() { ALBEDO = color.rgb; }

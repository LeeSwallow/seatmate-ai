shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, diffuse_lambert_wrap;
// 유리의 성에. 그림: RG = 법선, B = 두께, A = 생기는 순서(가장자리부터 0→1)
uniform sampler2D frost_map : hint_default_transparent, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float amount : hint_range(0.0, 1.0) = 0.3;
uniform float strength = 0.8;
uniform vec3 tint : source_color = vec3(0.93, 0.97, 1.0);
uniform vec3 behind = vec3(0.1); // 창밖의 밝기. 성에가 뒤에서 비쳐 빛난다
instance uniform vec4 part = vec4(0.0, 0.0, 1.0, 1.0);

void fragment() {
	vec4 f = texture(frost_map, part.xy + UV * part.zw);
	float grown = smoothstep(amount + 0.10, amount - 0.10, f.a) * step(0.001, amount);
	vec2 n = f.rg * 2.0 - 1.0;
	NORMAL = normalize(NORMAL + TANGENT * n.x * 0.8 + BINORMAL * n.y * 0.8);
	ALBEDO = tint;
	ROUGHNESS = 0.42;
	SPECULAR = 0.5;
	EMISSION = behind * tint * 0.55;
	ALPHA = clamp(f.b * 1.25, 0.0, 1.0) * grown * strength;
}

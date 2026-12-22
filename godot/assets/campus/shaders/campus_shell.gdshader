shader_type spatial;
// 바닥, 벽, 천장. 무늬는 UV로 되풀이하고, 물건이 닿은 자리의 그늘은 UV2 그림 한 장에서 읽는다.
uniform sampler2D albedo_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_map : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D shade_map : filter_linear, repeat_disable;
uniform vec3 tint : source_color = vec3(1.0);
uniform vec3 shade_tint : source_color = vec3(0.62, 0.56, 0.66); // 구석의 그늘에 도는 색. 검게 죽지 않게 한다
uniform float normal_scale = 0.6;
uniform float shade = 0.75;

void fragment() {
	vec3 orm = texture(orm_map, UV).rgb;
	float corner = texture(shade_map, UV2).r;
	ALBEDO = texture(albedo_map, UV).rgb * tint * mix(vec3(1.0), shade_tint, (1.0 - corner) * shade);
	ROUGHNESS = orm.g;
	METALLIC = 0.0;
	SPECULAR = 0.35;
	NORMAL_MAP = texture(normal_map, UV).rgb;
	NORMAL_MAP_DEPTH = normal_scale;
	AO = orm.r * mix(1.0, corner, shade);
	AO_LIGHT_AFFECT = 0.25;
}

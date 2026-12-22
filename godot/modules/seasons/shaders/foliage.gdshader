shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_schlick_ggx, alpha_to_coverage;
// 솔잎 판과 종이 눈송이. 잎의 법선은 블렌더에서 나무 바깥쪽을 보게 눕혀 두었으므로, 뒷면이라고 뒤집지 않는다.
// 정점색 = 안쪽의 그늘, UV2 = (흔들리는 정도, 색 차이)
uniform sampler2D albedo_map : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D orm_map : hint_default_white, filter_linear_mipmap;
uniform vec3 tint : source_color = vec3(1.0);
uniform vec3 cool : source_color = vec3(0.62, 0.86, 0.92);
uniform vec3 warm : source_color = vec3(1.0, 0.97, 0.72);
uniform float normal_depth = 0.7;
uniform float through = 0.22;    // 잎을 지나온 빛
uniform float cutoff = 0.4;
uniform float sway = 0.0012;     // 미터. 움직임을 줄이면 0

void vertex() {
	float t = TIME * 0.9 + UV2.y * 11.0 + (MODEL_MATRIX * vec4(VERTEX, 1.0)).x * 3.0;
	VERTEX += vec3(sin(t), 0.35 * sin(t * 1.7), cos(t * 0.8)) * sway * UV2.x;
}

void fragment() {
	vec4 c = texture(albedo_map, UV);
	vec3 orm = texture(orm_map, UV).rgb;
	vec3 shade = mix(cool, warm, UV2.y);
	ALBEDO = c.rgb * tint * mix(vec3(1.0), shade, 0.35) * mix(0.55, 1.0, COLOR.r);
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	NORMAL_MAP = texture(normal_map, UV).xyz;
	NORMAL_MAP_DEPTH = normal_depth;
	AO = orm.r * COLOR.r;
	AO_LIGHT_AFFECT = 0.35;
	ROUGHNESS = max(orm.g, 0.62);
	SPECULAR = 0.3;
	BACKLIGHT = ALBEDO * through;
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = cutoff;
	ALPHA_ANTIALIASING_EDGE = 0.3;
	ALPHA_TEXTURE_COORDINATE = UV * vec2(textureSize(albedo_map, 0));
}

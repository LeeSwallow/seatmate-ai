shader_type spatial;
// 옷감. 빛 계산은 캐릭터가 쓰는 MToon(Godot-MToon-Shader, MIT, V-Sekai와 Masataka SUMI)과 같은 식이라 함께 두어도 밝기가 맞는다.
// 밑줄로 시작하는 값은 MToon과 이름이 같다. 캐릭터의 재질에서 그대로 베껴 온다(core/dresser.gd).
render_mode cull_disabled;

uniform sampler2D albedo_tex : source_color, hint_default_white, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap_anisotropic; // R=그려 넣은 그늘, G=거칠기, B=금속
uniform sampler2D tint_tex : hint_default_black, filter_linear_mipmap_anisotropic; // 물들일 자리: R=주색, G=보조색, B=강조색
uniform vec4 tint_1 : source_color = vec4(1.0);
uniform vec4 tint_2 : source_color = vec4(1.0);
uniform vec4 tint_3 : source_color = vec4(1.0);
uniform vec4 lining : source_color = vec4(0.5, 0.45, 0.45, 1.0); // 안감
uniform vec4 shade_hue : source_color = vec4(0.62, 0.50, 0.62, 1.0); // 그려 넣은 그늘의 색
uniform float normal_depth : hint_range(0.0, 2.0) = 1.0;
uniform float sheen : hint_range(0.0, 1.0) = 0.0; // 벨벳과 모직의 가장자리 빛
uniform float gloss : hint_range(0.0, 1.0) = 1.0; // 가죽과 새틴의 반짝임

uniform vec4 _Color : source_color = vec4(1.0);
uniform vec4 _ShadeColor : source_color = vec4(0.78, 0.70, 0.72, 1.0);
uniform float _ShadeShift : hint_range(-1.0, 1.0) = -0.10;
uniform float _ShadeToony : hint_range(0.0, 1.0) = 0.727;
uniform float _ReceiveShadowRate = 1.0;
uniform float _IndirectLightIntensity : hint_range(0.0, 1.0) = 0.1;
uniform vec4 _RimColor : source_color = vec4(0.173, 0.141, 0.125, 1.0);
uniform float _RimLightingMix : hint_range(0.0, 1.0) = 1.0;
uniform float _RimFresnelPower : hint_range(0.0, 100.0) = 5.0;
uniform float _RimLift : hint_range(0.0, 1.0) = 0.02;

const float TINT_LEAK = 0.15; // tint의 합이 이만큼 모자라도 다 물든 것으로 본다. 시험이 이 값을 읽는다

varying vec3 face_normal;
varying vec3 lit;
varying vec3 shade;
varying vec3 rim;
varying float smoothness;
varying float metal;

void fragment() {
	vec4 tex = texture(albedo_tex, UV);
	vec3 orm = texture(orm_tex, UV).rgb;
	vec3 mask = texture(tint_tex, UV).rgb;
	// 물들지 않은 몫(bare). GPU용으로 눌러 담은 그림은 두 색이 만나는 자리에서 합이 1에 조금 못 미친다.
	// 그 틈을 흰색으로 채우면 짙은 민무늬 천에 옅은 줄이 비치므로, 작은 틈은 다 물든 것으로 본다
	float total = mask.r + mask.g + mask.b;
	float bare = clamp((1.0 - total - TINT_LEAK) / (1.0 - TINT_LEAK), 0.0, 1.0);
	vec3 dye = tint_1.rgb * mask.r + tint_2.rgb * mask.g + tint_3.rgb * mask.b;
	dye = dye / max(total, 0.001) * (1.0 - bare) + vec3(bare);
	vec3 base = tex.rgb * dye;
	base *= mix(shade_hue.rgb, vec3(1.0), orm.r);
	vec3 n = texture(normal_tex, UV).rgb;
	n.xy = (n.xy * 2.0 - 1.0) * normal_depth;
	n.z = sqrt(max(0.0, 1.0 - dot(n.xy, n.xy)));
	vec3 around = NORMAL;
	if (!FRONT_FACING) {
		base = lining.rgb * mix(0.72, 1.0, orm.r);
		n.xy *= -0.5;
	}
	face_normal = normalize(TANGENT * n.x + BINORMAL * n.y + around * n.z);
	smoothness = (1.0 - orm.g) * gloss;
	metal = FRONT_FACING ? orm.b : 0.0;
	if (metal > 0.5) {
		// 금속은 둘레를 비춘다. 거울 대신 위는 밝고 지평선은 어두운 방을 그린다
		vec3 r = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, face_normal), 0.0)).xyz;
		float sky = smoothstep(-0.15, 0.75, r.y) + 0.45 * smoothstep(0.12, 0.0, abs(r.y + 0.30));
		base *= mix(0.42, 1.35, clamp(sky, 0.0, 1.0));
	}
	lit = base * _Color.rgb;
	shade = base * _ShadeColor.rgb;
	float edge = clamp(1.0 - dot(face_normal, VIEW) + _RimLift, 0.0, 1.0);
	rim = pow(edge, max(_RimFresnelPower, 0.001)) * _RimColor.rgb + pow(edge, 2.6) * sheen * mix(lit, vec3(dot(lit, vec3(0.33))), 0.25) * 0.9;
	ALBEDO = max(lit, vec3(0.0001)) * mix(0.8, 1.0, sin(_IndirectLightIntensity));
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	// 방의 빛은 고르게 받는다. MToon처럼 위쪽을 섞은 방향을 쓴다
	vec3 up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	NORMAL = normalize(mix(up, face_normal, _IndirectLightIntensity));
}

void light() {
	float nl = dot(normalize(face_normal), LIGHT);
	vec3 base = max(lit, vec3(0.0001));
	float hi = mix(1.0, _ShadeShift, _ShadeToony);
	vec3 power = LIGHT_COLOR / 3.14159;
	float shine = 0.0;
	if (smoothness > 0.02) {
		float nh = max(dot(normalize(face_normal), normalize(LIGHT + VIEW)), 0.0);
		shine = smoothstep(0.35, 0.75, pow(nh, mix(12.0, 120.0, smoothness))) * smoothness;
	}
	if (LIGHT_IS_DIRECTIONAL) {
		float seen = mix(1.0, ATTENUATION, _ReceiveShadowRate);
		float t = ((nl * 0.5 + 0.5) * seen) * 2.0 - 1.0;
		t = clamp((t - _ShadeShift) / max(0.00001, hi - _ShadeShift), 0.0, 1.0);
		DIFFUSE_LIGHT += mix(shade, lit, t) * power / base;
		SPECULAR_LIGHT += (rim * _RimLightingMix + vec3(shine * 0.30) * t) * power;
	} else {
		float a = clamp((ATTENUATION - _ShadeShift) / max(0.00001, hi - _ShadeShift), 0.0, 1.0);
		float t = clamp((nl - _ShadeShift) / max(0.00001, hi - _ShadeShift), 0.0, 1.0);
		vec3 l = power * 0.5 * (min(0.0, nl) + 1.0) * a * pow(ATTENUATION, 0.1);
		DIFFUSE_LIGHT += lit * t * l / base;
		SPECULAR_LIGHT += (rim * _RimLightingMix + vec3(shine * 0.25)) * l;
	}
}

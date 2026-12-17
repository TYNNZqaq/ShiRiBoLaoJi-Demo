shader_type canvas_item;

uniform vec2 hole_center_uv = vec2(0.500, 0.426);
uniform vec2 hole_radii_uv = vec2(0.046, 0.215);
uniform float hole_slant : hint_range(-0.40, 0.40) = 0.206;
uniform float ao_strength : hint_range(0.0, 1.0) = 0.90;
uniform float lamp_energy : hint_range(0.0, 1.6) = 1.0;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void fragment() {
	vec2 safe_radii = max(hole_radii_uv, vec2(0.005));
	// 绑定至 DoorClimaxStage 内部的 1920x1080 ColorRect，支持狭长竖裂口斜率微调
	vec2 delta_uv = UV - hole_center_uv;
	delta_uv.x -= delta_uv.y * hole_slant;
	vec2 rel = delta_uv / safe_radii;
	float base_r = length(rel);

	// 窄竖裂口中央主视眼与迎面斧刃核心区快速早退，确保核心 100% 透亮零发灰
	if (base_r < 0.44 || ao_strength <= 0.001) {
		COLOR = vec4(0.0);
	} else {
		float angle = atan(rel.y, rel.x);
		vec2 dir_unit = rel / max(base_r, 0.0001);

		// 有机不规则木刺周界扰动，模拟真实断裂木门 4cm 厚截面内壁纵深阴影
		float n_ang = value_noise(dir_unit * 3.8 + vec2(4.1, 2.7)) - 0.5;
		float jag = sin(angle * 5.0 + 0.7) * 0.032
			+ sin(angle * 11.0 - 1.4) * 0.018
			+ sin(angle * 19.0 + 2.3) * 0.009
			+ n_ang * 0.055;
		// 贴合狭长斧劈竖裂口上下两端收窄形态
		float end_taper = smoothstep(0.32, 1.00, abs(rel.y)) * 0.055;
		float organic_r = base_r + jag + end_taper;

		// 方向性阴影：右侧/右上背光侧深度遮蔽更厚重深邃（压深次眼侧纵深）；左侧受壁灯漫反射略带暗暖木壁反光
		float dir_ur = clamp(dot(dir_unit, normalize(vec2(0.80, -0.60))), -1.0, 1.0);
		float ur_factor = dir_ur * 0.5 + 0.5;

		// 向裂口内壁延伸约 25-35px 的厚木门环境遮蔽（r: 0.52..1.02），让门外窥视面庞深藏于 4cm 木门后的暗室中
		float inner_start = mix(0.62, 0.50, ur_factor);
		float ao_soft = smoothstep(inner_start, 0.92, organic_r);
		float ao_deep = smoothstep(0.72, 1.02, organic_r);
		float ring = clamp(ao_soft * 0.60 + ao_deep * 0.68, 0.0, 1.0);

		float dir_weight = mix(0.88, 1.24, ur_factor);
		float energy = clamp(lamp_energy, 0.0, 1.6);
		float lamp_depth = mix(1.12, 0.96, clamp(energy, 0.0, 1.0));
		float alpha = clamp(ring * dir_weight * ao_strength * lamp_depth, 0.0, 0.96);

		// 左侧厚木内壁微弱暖钨丝漫反射，右侧深冷走廊黑影
		vec3 cold_ao = vec3(0.012, 0.016, 0.026);
		vec3 warm_bounce = vec3(0.135, 0.070, 0.030);
		float left_rim = smoothstep(0.10, -0.95, rel.x)
			* smoothstep(0.62, 0.94, organic_r)
			* (1.0 - smoothstep(0.96, 1.14, organic_r));
		float warm_mix = clamp(left_rim * 0.38 * min(energy, 1.35), 0.0, 0.42);
		vec3 col = mix(cold_ao, warm_bounce, warm_mix);

		COLOR = vec4(col, alpha);
	}
}

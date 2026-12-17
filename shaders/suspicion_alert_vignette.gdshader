shader_type canvas_item;

// GM / 实机满怀疑前置警告与 Pre-Roll 径向血翳心跳暗角（纯程序化 hash/fbm，零外部贴图依赖）
uniform float alert_intensity : hint_range(0.0, 1.0) = 0.0;
uniform float pulse_beat : hint_range(0.0, 1.0) = 0.0;
uniform float suffocate_close : hint_range(0.0, 1.0) = 0.0;
uniform float time_sec = 0.0;
uniform vec4 crimson_color : source_color = vec4(0.46, 0.07, 0.07, 1.0);
uniform vec4 dark_void_color : source_color = vec4(0.055, 0.035, 0.03, 1.0);

// 可选微调参数（保持默认即可直接用于 1920x1080 S2 实机与 Pre-Roll）
uniform vec2 focus_uv = vec2(0.50, 0.50);
uniform float vein_detail : hint_range(0.0, 1.0) = 0.55;
uniform float aspect_ratio = 1.777778;

varying vec4 v_modulate;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm3(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	mat2 rot = mat2(vec2(0.80, -0.60), vec2(0.60, 0.80));
	for (int i = 0; i < 3; i++) {
		v += a * vnoise(p);
		p = rot * p * 2.03 + vec2(11.3, 19.7);
		a *= 0.5;
	}
	return v;
}

void vertex() {
	v_modulate = COLOR;
}

void fragment() {
	float inten = clamp(alert_intensity, 0.0, 1.0);
	float beat = clamp(pulse_beat, 0.0, 1.0);
	float suff = clamp(suffocate_close, 0.0, 1.0);

	if (inten <= 0.001 && suff <= 0.001) {
		COLOR = vec4(0.0);
	} else {
		vec2 d = UV - focus_uv;
		// 宽屏椭圆径向场：左右保持充足通透视野以便看清 S2 室内与父母，上下与四角沉重收压
		vec2 ell = d * vec2(1.06, 1.24);
		float r = length(ell);

		// 等比空间坐标 + 域扭曲有机血翳/毛细血丝（纯 2D 域扭曲 FBM，彻底杜绝径向放射状假条纹）
		vec2 iso_p = d * vec2(max(aspect_ratio, 0.5), 1.0);
		float detail = clamp(vein_detail, 0.0, 1.0);
		float flow = time_sec * 0.22;

		// 1. 两级域扭曲低频血雾边缘起伏（自然如暗室血翳浸漫，告别死板几何椭圆）
		vec2 warp_q = vec2(
			fbm3(iso_p * 2.6 + vec2(flow * 0.45, -flow * 0.32) + vec2(1.7, 5.2)),
			fbm3(iso_p * 2.6 + vec2(-flow * 0.36, flow * 0.40) + vec2(8.3, 2.4))
		);
		float mist_n = fbm3(iso_p * 3.4 + (warp_q - 0.5) * 1.15);
		float rim_warp = (mist_n - 0.5) * (0.105 + 0.038 * beat) * detail;

		// 2. 蜿蜒有机细血丝纹（仅隐现于外圈暗红血翳内，克制细腻无放射状硬线）
		vec2 cap_p = iso_p * 5.2 + (warp_q - 0.5) * 2.35 + vec2(flow * 0.18, -flow * 0.14);
		float ridge_a = 1.0 - abs(vnoise(cap_p) * 2.0 - 1.0);
		float ridge_b = 1.0 - abs(vnoise(cap_p * 1.95 + vec2(4.7, -3.2)) * 2.0 - 1.0);
		float veins = (pow(max(ridge_a, 0.0001), 4.6) * 0.62 + pow(max(ridge_b, 0.0001), 5.4) * 0.38) * detail;

		// 3. 心跳收缩 + 窒息向中心收拢半径计算
		float eff_inten = max(inten, suff);
		float base_inner = mix(0.47, 0.34, eff_inten) - beat * 0.088;
		float base_outer = mix(0.84, 0.68, eff_inten) - beat * 0.072;

		float suff_e = smoothstep(0.0, 1.0, suff);
		float inner_r = mix(base_inner, -0.18, pow(max(suff_e, 0.0001), 0.85) * step(0.0001, suff_e));
		float outer_r = mix(base_outer, 0.06, pow(max(suff_e, 0.0001), 0.78) * step(0.0001, suff_e));

		float r_organic = r + rim_warp - veins * 0.026 * (1.0 - suff_e * 0.65);
		float vig = smoothstep(inner_r, max(outer_r, inner_r + 0.045), r_organic);

		// 四角沉重压暗深度（中心零污染，外缘过渡至暖黑深渊）
		float outer_void_t = smoothstep(
			mix(0.55, 0.14, suff_e),
			mix(0.90, 0.44, suff_e),
			r + rim_warp * 0.55
		);
		float vein_band = smoothstep(0.08, 0.45, vig) * (1.0 - smoothstep(0.65, 0.96, outer_void_t));

		// 4. 色彩混合：内圈暗红动脉血翳 + 蜿蜒暗血丝 -> 外圈窒息暖黑 -> suffocate_close==1.0 全屏沉入暗黑
		vec3 blood_mid = crimson_color.rgb * mix(0.82, 1.12, beat * 0.75);
		vec3 vein_dark = crimson_color.rgb * 0.42 + dark_void_color.rgb * 0.38;
		vec3 col = mix(blood_mid, vein_dark, clamp(veins * vein_band * 0.82, 0.0, 0.72));
		col = mix(col, dark_void_color.rgb, clamp(outer_void_t * 0.86 + suff_e * 0.74, 0.0, 1.0));

		// 极微细暗室胶片颗粒（消除大面积暗红渐变色带，中心透明处零噪点）
		float grain = (hash21(floor(UV * vec2(960.0, 540.0)) + floor(time_sec * 24.0) * 1.37) - 0.5) * 0.032;
		col = clamp(col + grain * vig * (1.0 - suff_e * 0.6), vec3(0.0), vec3(1.0));

		// 5. 最终不透明度：保持中心通透，随 alert_intensity / pulse_beat 沉重压迫，suffocate_close -> 1.0 严密归 1.0
		float alert_alpha = vig * inten * (0.64 + 0.24 * beat + 0.11 * veins * vein_band);
		float suff_alpha = mix(vig, 1.0, smoothstep(0.72, 1.0, suff_e)) * suff_e;
		float out_a = clamp(max(alert_alpha, suff_alpha), 0.0, 1.0);

		// 在 suffocate_close == 1.0 时确保全屏无隙压暗至 dark_void_color
		float full_seal = smoothstep(0.95, 1.0, suff);
		col = mix(col, dark_void_color.rgb, full_seal);
		out_a = mix(out_a, 1.0, full_seal);

		COLOR = vec4(col * v_modulate.rgb, out_a * v_modulate.a);
	}
}

shader_type canvas_item;

// 镜 3 父亲 2.5D 立体纵深猛扑 + 肩关节锚定 3D 迎面挥斧下劈 + 合门夹光阴影吞没着色器
uniform float is_axe_arm : hint_range(0.0, 1.0) = 0.0;
uniform float lunge_progress : hint_range(0.0, 1.0) = 0.0;
uniform float chop_amount : hint_range(-0.35, 1.0) = 0.0;
uniform float chop_motion_blur : hint_range(0.0, 1.0) = 0.0;
uniform float blade_glint : hint_range(0.0, 1.0) = 0.0;
uniform float door_edge_screen_u : hint_range(0.0, 1.0) = 0.30;
uniform float close_progress : hint_range(0.0, 1.0) = 0.0;
uniform vec2 shoulder_pivot_uv = vec2(0.388, 0.455);

varying vec4 v_modulate;

void vertex() {
	v_modulate = COLOR;
}

// 纯坐标计算辅助函数（绝不传入 sampler2D，100% 兼容 GL Compatibility）
vec2 map_father_uv(vec2 in_uv, float axe_flag, float lunge_p, float chop_amt, vec2 sh_piv) {
	vec2 uv = in_uv;

	if (axe_flag > 0.5) {
		// 肩关节 (0.388, 0.455) 权重严格归零，确保袖口与躯干 100% 咬合无脱节；向外至拳头与斧刃权重递增至 1.0
		vec2 d_aspect = (in_uv - sh_piv) * vec2(1.7778, 1.0);
		float dist_sh = length(d_aspect);
		float arm_w = smoothstep(0.012, 0.255, dist_sh);
		float tip_w = smoothstep(0.060, 0.380, dist_sh);

		// 3D 迎面近大远小透视放大（挥劈时斧头向前探近镜头放大 +32% 并向门缝右侧迎面劈压，后仰蓄力时微收 -4%）
		float z_scale = 1.0 + ((chop_amt >= 0.0) ? (chop_amt * 0.32 * tip_w) : (chop_amt * 0.14 * tip_w));
		float pitch_rad = chop_amt * 0.30 * arm_w;
		float drop_y = chop_amt * 0.155 * pow(arm_w, 1.12);
		float push_x = chop_amt * 0.052 * tip_w;

		// 反解采样坐标：将当前像素还原回原始高举贴图空间
		vec2 shifted = in_uv - vec2(push_x, drop_y) - sh_piv;
		vec2 a_sc = shifted * vec2(1.7778, 1.0) / max(z_scale, 0.45);
		float ca = cos(pitch_rad);
		float sa = sin(pitch_rad);
		// 顺时针前压旋转的逆变换
		vec2 rot_back = vec2(ca * a_sc.x + sa * a_sc.y, -sa * a_sc.x + ca * a_sc.y);
		uv = sh_piv + rot_back * vec2(1.0 / 1.7778, 1.0);
	} else {
		// 躯干与面部 2.5D 浮雕景深视差：五官怒口 (0.512, 0.325) 与前抓左手 (0.695, 0.770) 具更高 Z 凸出度，扑近时产生真实立体近大远小张力
		vec2 face_c = vec2(0.512, 0.325);
		vec2 lhand_c = vec2(0.695, 0.770);
		vec2 torso_c = vec2(0.515, 0.560);

		float face_h = exp(-dot((in_uv - face_c) * vec2(5.8, 3.6), (in_uv - face_c) * vec2(5.8, 3.6)));
		float lhand_h = exp(-dot((in_uv - lhand_c) * vec2(5.4, 3.4), (in_uv - lhand_c) * vec2(5.4, 3.4)));
		float chest_h = exp(-dot((in_uv - torso_c) * vec2(3.0, 2.1), (in_uv - torso_c) * vec2(3.0, 2.1)));
		float relief = clamp(face_h * 0.92 + lhand_h * 0.85 + chest_h * 0.36, 0.0, 1.15);

		// 扑近镜头时的微广角立体透视浮雕膨胀 + 挥斧瞬间上身协同前倾下压
		float bulge = lunge_p * 0.068 * relief;
		vec2 focal = mix(torso_c, face_c, 0.62);
		uv = focal + (in_uv - focal) / (1.0 + bulge);

		float body_lean_y = max(chop_amt, 0.0) * 0.022 * smoothstep(0.78, 0.16, in_uv.y);
		float body_lean_x = max(chop_amt, 0.0) * 0.008 * smoothstep(0.72, 0.18, in_uv.y);
		uv -= vec2(body_lean_x, body_lean_y);
		vec2 head = face_c + (in_uv - face_c - vec2(0.004, 0.018) * lunge_p) / (1.0 + 0.055 * lunge_p);
		uv = mix(uv, head, smoothstep(0.35, 0.62, face_h));
		uv = mix(in_uv, uv, smoothstep(0.025, 0.115, length(in_uv - sh_piv)));
	}
	return uv;
}

void fragment() {
	vec2 base_uv = map_father_uv(UV, is_axe_arm, lunge_progress, chop_amount, shoulder_pivot_uv);
	float in_bounds = step(0.001, base_uv.x) * step(base_uv.x, 0.999) * step(0.001, base_uv.y) * step(base_uv.y, 0.999);

	if (in_bounds <= 0.0) {
		COLOR = vec4(0.0);
	} else {
		vec4 sample_col;
		// 挥斧高速劈落时沿劈砍轨迹施加 5-tap 方向动态模糊（仅手臂与斧头外端最强）
		float blur_amt = chop_motion_blur * is_axe_arm;
		if (blur_amt <= 0.005) {
			sample_col = texture(TEXTURE, base_uv);
		} else {
			vec2 uv_m2 = clamp(map_father_uv(UV, is_axe_arm, lunge_progress, chop_amount - 0.085 * blur_amt, shoulder_pivot_uv), vec2(0.001), vec2(0.999));
			vec2 uv_m1 = clamp(map_father_uv(UV, is_axe_arm, lunge_progress, chop_amount - 0.042 * blur_amt, shoulder_pivot_uv), vec2(0.001), vec2(0.999));
			vec2 uv_p1 = clamp(map_father_uv(UV, is_axe_arm, lunge_progress, chop_amount + 0.032 * blur_amt, shoulder_pivot_uv), vec2(0.001), vec2(0.999));
			vec2 uv_p2 = clamp(map_father_uv(UV, is_axe_arm, lunge_progress, chop_amount + 0.064 * blur_amt, shoulder_pivot_uv), vec2(0.001), vec2(0.999));
			vec4 c0 = texture(TEXTURE, base_uv) * 0.36;
			vec4 cm1 = texture(TEXTURE, uv_m1) * 0.24;
			vec4 cm2 = texture(TEXTURE, uv_m2) * 0.14;
			vec4 cp1 = texture(TEXTURE, uv_p1) * 0.16;
			vec4 cp2 = texture(TEXTURE, uv_p2) * 0.10;
			float a_sum = c0.a + cm1.a + cm2.a + cp1.a + cp2.a;
			vec3 rgb_premul = c0.rgb * c0.a + cm1.rgb * cm1.a + cm2.rgb * cm2.a + cp1.rgb * cp1.a + cp2.rgb * cp2.a;
			sample_col = vec4(rgb_premul / max(a_sum, 0.0001), a_sum);
		}

		if (sample_col.a <= 0.002) {
			COLOR = vec4(0.0);
		} else {
			vec3 rgb = sample_col.rgb;
			float lum = dot(rgb, vec3(0.299, 0.587, 0.114));

			// 1. 3D 体积光影雕塑：扑近走廊吊灯与门洞交界时，强化眉弓、颧骨、怒张齿列、小臂青筋与衣褶的立体明暗反差
			float contrast_boost = mix(1.0, 1.14, lunge_progress);
			vec3 mid_pivot = vec3(0.24, 0.20, 0.18);
			rgb = max(mid_pivot + (rgb - mid_pivot) * contrast_boost, vec3(0.0));

			// 头顶走廊暖钨丝顶光边缘高光（随扑近增强立体肩头与发顶轮廓）
			float top_rim_zone = smoothstep(0.52, 0.16, base_uv.y) * smoothstep(0.24, 0.68, lum);
			rgb += vec3(0.22, 0.15, 0.08) * top_rim_zone * lunge_progress * 0.42;

			// 2. 钢斧锋刃冷铁寒光扫掠（仅作用于 FatherAxeArmFg 顶部锋口弧带 base_uv ∈ [0.36..0.43, 0.02..0.16]）
			if (is_axe_arm > 0.5 && blade_glint > 0.005) {
				vec2 blade_c = vec2(0.398, mix(0.115, 0.052, blade_glint));
				vec2 bd = (base_uv - blade_c) * vec2(18.0, 11.0);
				float rot_b = bd.x * 0.76 + bd.y * 0.65;
				float perp_b = -bd.x * 0.65 + bd.y * 0.76;
				float glint_band = exp(-rot_b * rot_b * 3.8) * exp(-perp_b * perp_b * 0.55);
				float steel_mask = smoothstep(0.26, 0.52, lum) * step(base_uv.y, 0.185) * step(0.365, base_uv.x);
				float glint_env = sin(clamp(blade_glint, 0.0, 1.0) * 3.14159);
				rgb += vec3(0.72, 0.84, 0.98) * glint_band * steel_mask * glint_env * 0.62;
			}

			// 3. 合门夹光阴影吞没：随左门扇向右挥合 (door_edge_screen_u 推进)，卧室左壁灯暖光被切断，门板阴影立体横扫吞没父亲面庞！
			float dx_door = SCREEN_UV.x - door_edge_screen_u;
			// 紧贴旋转门扇右缘的卧室壁灯窄缝暖金侧逆光
			float slit_warm = exp(-max(dx_door, 0.0) / 0.065) * step(-0.01, dx_door) * (1.0 - smoothstep(0.82, 0.98, close_progress));
			rgb += vec3(0.28, 0.16, 0.07) * slit_warm * smoothstep(0.12, 0.55, lum) * 0.55;

			// 门缝收窄带来的压迫阴影吞没（越靠近门合死，走廊残余冷暗阴影越浓重）
			float shadow_sweep = (1.0 - smoothstep(0.0, mix(0.22, 0.09, close_progress), dx_door)) * smoothstep(0.18, 0.92, close_progress);
			float global_suffocate = smoothstep(0.45, 0.98, close_progress) * 0.42;
			float dark_f = clamp(shadow_sweep * 0.58 + global_suffocate, 0.0, 0.78);
			vec3 cold_void = vec3(0.024, 0.032, 0.048);
			rgb = mix(rgb * (1.0 - dark_f * 0.55), cold_void, dark_f * 0.62);

			COLOR = vec4(rgb * v_modulate.rgb, sample_col.a * v_modulate.a);
		}
	}
}

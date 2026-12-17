shader_type canvas_item;

// 向后兼容既有 uniform 命名；v6 统一挂载于 2048x1152 @ (-64,-36) bleed 空间，1:1 对齐门框与未锁门闩底图
uniform float close_progress : hint_range(0.0, 1.0) = 0.0;
uniform float leaf_u_min = 0.2413;
uniform float leaf_u_max = 0.8048;
uniform float hinge_screen_x = 0.2413;
uniform float closed_right_screen_x = 0.8048;
uniform float motion_blur : hint_range(0.0, 1.0) = 0.0;
uniform float edge_shadow : hint_range(0.0, 1.0) = 0.55;

// v6 真实室内广角低畸变 3D 合门参数（消除 1.72x 纵向拉伸、105px 侧厚拉丝与上框/右框穿模）
uniform float open_angle_max_deg : hint_range(10.0, 88.0) = 80.0;
uniform float persp_depth : hint_range(0.0, 0.72) = 0.18;
uniform float horizon_v : hint_range(0.15, 0.85) = 0.53;
uniform float door_top_v : hint_range(0.0, 0.35) = 0.1050;
uniform float door_top_v_right : hint_range(0.0, 0.35) = 0.0530;
uniform float edge_thickness_uv : hint_range(0.0, 0.08) = 0.0155;
uniform float hardware_protrusion_uv : hint_range(0.0, 0.03) = 0.0035;
uniform float hinge_slant : hint_range(-0.15, 0.15) = -0.0579;
uniform float right_jamb_slant : hint_range(-0.15, 0.15) = 0.0536;
uniform float full_frame_snap : hint_range(0.0, 1.0) = 1.0;
uniform float uv_is_bleed : hint_range(0.0, 1.0) = 1.0;

varying vec4 v_modulate;

float hash21_door(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.53);
	return fract(p.x * p.y);
}

float value_noise_door(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21_door(i);
	float b = hash21_door(i + vec2(1.0, 0.0));
	float c = hash21_door(i + vec2(0.0, 1.0));
	float d = hash21_door(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
	v_modulate = COLOR;
}

void fragment() {
	float p = clamp(close_progress, 0.0, 1.0);
	float open_amt = 1.0 - p;
	float theta = open_amt * radians(open_angle_max_deg);
	float cos_t = cos(theta);
	float sin_t = sin(theta);
	float k = clamp(sin_t * persp_depth, 0.0, 0.45);

	// 精准对齐 sc_bedroom_doorframe_fg.png 实测左右门框内止口斜线
	float hinge_x = hinge_screen_x + (UV.y - 0.5) * hinge_slant;
	float right_closed_x = closed_right_screen_x + (UV.y - 0.5) * right_jamb_slant;
	float w_full = max(right_closed_x - hinge_x, 0.001);

	// 绕左合页轴向卧室内侧旋转：正面投影宽单调收敛至 right_closed_x
	float w_cur = max(w_full * cos_t, 0.0005);
	float x_front_right = hinge_x + w_cur;

	// ~4.5cm 写实老木门侧厚面宽度（约 28-36px，绝不膨胀为百像素拉丝色带）
	float thick_w = edge_thickness_uv * sin_t / max(1.0 - k, 0.55);
	float x_outer = x_front_right + thick_w;

	// 关门途中铁门闩处于未上锁退回态（绝不探出侧厚面穿模右门框），仅保留下方圆木门把微弱内侧剪影
	float hw_w = hardware_protrusion_uv * sin_t / max(1.0 - k, 0.55);

	float p_blend = smoothstep(0.94, 1.0, p);
	float snap_a = smoothstep(0.975, 1.0, p) * clamp(full_frame_snap, 0.0, 1.0);

	// 1. 精确闭式单应透视反解
	float u_rel = (UV.x - hinge_x) / w_cur;
	float u_rel_c = clamp(u_rel, 0.0, 1.0);
	float s_front = clamp(u_rel_c / max(1.0 - k + k * u_rel_c, 0.0001), 0.0, 1.0);

	float scale_y_front = 1.0 / max(1.0 - k * s_front, 0.45);
	float v_front = horizon_v + (UV.y - horizon_v) / scale_y_front;

	// 门扇纹理左右边界按局部高度 v_front 同步追踪仰角梯形
	float slant_scale = mix(0.9375, 1.0, uv_is_bleed);
	vec2 uv_lo = mix(vec2(0.03125), vec2(0.0), uv_is_bleed);
	vec2 uv_hi = mix(vec2(0.96875), vec2(1.0), uv_is_bleed);

	float u_min_raw = min(leaf_u_min, leaf_u_max) + (v_front - 0.5) * hinge_slant * slant_scale;
	float u_max_raw = max(leaf_u_min, leaf_u_max) + (v_front - 0.5) * right_jamb_slant * slant_scale;
	float u_min_closed = mix(uv_lo.x, uv_hi.x, clamp(hinge_x, 0.0, 1.0));
	float u_max_closed = mix(uv_lo.x, uv_hi.x, clamp(right_closed_x, 0.0, 1.0));
	float uv_snap = smoothstep(0.88, 1.0, p);
	float u_min_eff = clamp(mix(u_min_raw, u_min_closed, uv_snap), uv_lo.x, uv_hi.x);
	float u_max_eff = clamp(mix(u_max_raw, u_max_closed, uv_snap), u_min_eff + 0.002, uv_hi.x);

	// 侧厚面纵向透视（前棱向后棱微收，形成真实 3D 木门顶角折面）
	float edge_t = (thick_w > 0.0001) ? clamp((UV.x - x_front_right) / thick_w, 0.0, 1.0) : 0.0;
	float scale_y_edge_near = 1.0 / max(1.0 - k, 0.45);
	float scale_y_edge_far = 1.0 / max(1.0 - k + edge_thickness_uv * cos_t * persp_depth * 1.65, 0.45);
	float scale_y_edge = mix(scale_y_edge_near, scale_y_edge_far, edge_t);
	float v_edge = horizon_v + (UV.y - horizon_v) / scale_y_edge;

	float corner_aa = mix(0.0010, 0.0038, motion_blur);
	float has_bevel = smoothstep(0.0004, 0.0016, thick_w);
	float is_bevel = smoothstep(x_front_right - corner_aa, x_front_right + corner_aa, UV.x) * has_bevel;

	float v_slab = mix(v_front, v_edge, is_bevel);
	float s_slab = mix(s_front, 1.0, is_bevel);
	float scale_slab = mix(scale_y_front, scale_y_edge, is_bevel);

	// 精准匹配门扇倾斜顶边（左顶 v=0.1050 斜升至右顶 v=0.0530），彻底消除顶框穿模与 03c 顶左青灰漏缝！
	float door_top_slanted = mix(door_top_v, door_top_v_right, s_slab);
	float top_clip_v = door_top_slanted * (1.0 - p_blend);
	float top_aa = max(0.0018 / max(scale_slab, 0.6), 0.0010);
	float top_mask = (p_blend >= 0.999) ? 1.0 : smoothstep(top_clip_v - top_aa, top_clip_v + top_aa, v_slab);

	// 左轴微探入 0.004 UV 藏于前景左水泥墙套止口后方，杜绝合页漏光
	float left_aa = 0.0015;
	float outer_aa = mix(0.0012, 0.0068, motion_blur);
	float left_mask = smoothstep(hinge_x - 0.0040 - left_aa, hinge_x - 0.0040 + left_aa, UV.x);
	float right_slab_mask = 1.0 - smoothstep(x_outer - outer_aa, x_outer + outer_aa * 0.5, UV.x);
	float slab_alpha = clamp(left_mask * right_slab_mask * top_mask, 0.0, 1.0);

	// 2. 仅保留内侧圆木门把 (v ∈ [0.73, 0.79]) 微弱剪影，铁门闩在关门期完全收于门内零外凸！
	float hw_alpha = 0.0;
	vec3 hw_rgb = vec3(0.115, 0.088, 0.070);
	if (hw_w > 0.0005 && UV.x >= x_front_right - 0.003 && UV.x <= x_outer + hw_w + outer_aa) {
		float hw_u = (UV.x - x_outer) / max(hw_w, 0.0001);
		float v_hw = horizon_v + (UV.y - horizon_v) / scale_y_edge_near;
		float knob_d = clamp(abs(v_hw - 0.752) / 0.024, 0.0, 1.0);
		float knob_cap = (knob_d < 0.999) ? (0.20 + 0.65 * sqrt(max(0.0, 1.0 - knob_d * knob_d))) : 0.0;
		float hw_aa = max(outer_aa / max(hw_w, 0.0008), 0.08);
		float hw_in = smoothstep(-0.20, 0.05, hw_u);
		float hw_out = 1.0 - smoothstep(knob_cap - hw_aa, knob_cap + hw_aa, hw_u);
		float hw_vis = smoothstep(0.0005, 0.0018, hw_w) * smoothstep(0.12, 0.24, knob_cap);
		hw_alpha = clamp(hw_in * hw_out * hw_vis * top_mask, 0.0, 1.0);
		float tip_rim = smoothstep(max(knob_cap - 0.25, 0.0), knob_cap, hw_u);
		hw_rgb = vec3(0.115, 0.088, 0.070) * (0.78 + 0.28 * tip_rim);
	}

	// 3. 侧厚面外侧走廊夹光软暗影裙边（仅投在门洞开口内，闭合时自动消退）
	float skirt_w = mix(0.036, 0.072, p) * (1.0 + motion_blur * 0.35);
	float dx_right = UV.x - x_outer;
	float right_hole_clip = 1.0 - smoothstep(right_closed_x - 0.002, right_closed_x + 0.004, UV.x);
	float skirt_falloff = exp(-max(dx_right, 0.0) / max(skirt_w * 0.40, 0.004))
		* (1.0 - smoothstep(skirt_w * 0.65, skirt_w * 1.15, dx_right));
	float skirt_zone = smoothstep(-0.004, 0.003, dx_right);
	float skirt_top = smoothstep(door_top_slanted - 0.006, door_top_slanted + 0.016, UV.y);
	float skirt_alpha = clamp(
		skirt_falloff * skirt_zone * skirt_top * right_hole_clip * edge_shadow * mix(0.72, 1.0, p) * (1.0 - snap_a),
		0.0,
		0.84
	);
	vec3 skirt_rgb = vec3(0.018, 0.024, 0.036);

	float door_alpha = max(slab_alpha, hw_alpha);
	float total_alpha = max(door_alpha, snap_a);

	if (total_alpha <= 0.001 && skirt_alpha <= 0.001) {
		COLOR = vec4(0.0);
	} else {
		// 4. 门扇正面 5-tap 内联旋转动态模糊采样
		float sample_u = mix(u_min_eff, u_max_eff, s_front);
		float sample_v = mix(uv_lo.y, uv_hi.y, clamp(v_front, 0.0, 1.0));

		float blur_span = motion_blur * (0.0030 + 0.0125 * s_front) * (u_max_eff - u_min_eff) * (1.0 - snap_a);
		vec3 door_rgb;
		if (blur_span <= 0.0001) {
			door_rgb = texture(TEXTURE, vec2(clamp(sample_u, u_min_eff, u_max_eff), sample_v)).rgb;
		} else {
			door_rgb = texture(TEXTURE, vec2(clamp(sample_u - 1.25 * blur_span, u_min_eff, u_max_eff), sample_v)).rgb * 0.13
				+ texture(TEXTURE, vec2(clamp(sample_u - 0.60 * blur_span, u_min_eff, u_max_eff), sample_v)).rgb * 0.23
				+ texture(TEXTURE, vec2(clamp(sample_u, u_min_eff, u_max_eff), sample_v)).rgb * 0.32
				+ texture(TEXTURE, vec2(clamp(sample_u + 0.45 * blur_span, u_min_eff, u_max_eff), sample_v)).rgb * 0.20
				+ texture(TEXTURE, vec2(clamp(sample_u + 0.90 * blur_span, u_min_eff, u_max_eff), sample_v)).rgb * 0.12;
		}

		// 开门态（p < 1.0）无缝修补左立梃上印有的前景灯泡亮斑，用上下同列木纹插值替代
		vec2 bulb_d = vec2((sample_u - 0.274) / 0.036, (sample_v - 0.392) / 0.122);
		float bulb_patch = (1.0 - smoothstep(0.58, 1.06, length(bulb_d))) * smoothstep(0.0, 0.06, open_amt);
		if (bulb_patch > 0.001) {
			float v_top_s = 0.246;
			float v_bot_s = 0.534;
			float u_top_s = clamp(sample_u + (v_top_s - sample_v) * hinge_slant * slant_scale, u_min_eff, u_max_eff);
			float u_bot_s = clamp(sample_u + (v_bot_s - sample_v) * hinge_slant * slant_scale, u_min_eff, u_max_eff);
			vec3 wood_top = texture(TEXTURE, vec2(u_top_s, v_top_s)).rgb;
			vec3 wood_bot = texture(TEXTURE, vec2(u_bot_s, v_bot_s)).rgb;
			float vt = smoothstep(v_top_s, v_bot_s, sample_v);
			door_rgb = mix(door_rgb, mix(wood_top, wood_bot, vt), bulb_patch);
		}

		// 门面随合门角度逐渐接上左侧钨丝壁灯暖光；p == 1.0 时乘子严格等于 1.0
		float lamp_prox = 1.0 - smoothstep(0.0, 0.68, s_front);
		float angle_shade = mix(1.0, mix(0.52, 0.92, lamp_prox), pow(max(open_amt, 0.0001), 0.82) * step(0.0001, open_amt));
		vec3 lamp_tint = mix(
			vec3(1.0),
			mix(vec3(0.85, 0.91, 1.03), vec3(1.07, 0.96, 0.83), lamp_prox),
			open_amt * 0.68
		);
		float hinge_ao = 1.0 - 0.20 * (1.0 - smoothstep(0.0, 0.045, s_front)) * open_amt;
		float front_chamfer_rim = 1.0 + 0.15 * smoothstep(0.950, 0.996, s_front) * open_amt;
		float top_ao = 1.0 - 0.14 * (1.0 - smoothstep(top_clip_v, top_clip_v + 0.014, v_front)) * open_amt;
		door_rgb = door_rgb * angle_shade * lamp_tint * hinge_ao * front_chamfer_rim * top_ao;

		// 5. ~4.5cm 写实深棕实木侧厚面渲染（窄而扎实的实木立梃折面 + 内暖外冷双倒角棱光）
		vec3 bevel_rgb = door_rgb;
		if (is_bevel > 0.001) {
			float right_stile_u = clamp(max(leaf_u_min, leaf_u_max) + (v_edge - 0.5) * right_jamb_slant * slant_scale, 0.10, 0.92);
			float bev_u = clamp(right_stile_u - 0.036 - edge_t * 0.018, u_min_eff, right_stile_u - 0.020);
			float bev_v = mix(uv_lo.y, uv_hi.y, clamp(v_edge, 0.0, 1.0));
			vec3 edge_tex = texture(TEXTURE, vec2(bev_u, bev_v)).rgb;

			float grain_broad = value_noise_door(vec2(edge_t * 9.0 + 2.7, v_edge * 7.5));
			float grain_fine = value_noise_door(vec2(edge_t * 24.0 + 9.1, v_edge * 28.0 + grain_broad * 1.2));
			float grain_mix = grain_broad * 0.55 + grain_fine * 0.45;

			float mid_warm = exp(-pow((v_edge - 0.46) / 0.38, 2.0));
			vec3 solid_wood_floor = mix(vec3(0.056, 0.038, 0.030), vec3(0.118, 0.075, 0.050), mid_warm);
			vec3 dark_edge_wood = edge_tex * mix(0.32, 0.48, grain_mix) + solid_wood_floor * (0.68 + 0.38 * grain_mix);

			// 真实木门侧企口阶梯凹槽（中段微凹暗影）
			float rabbet_step = 1.0 - 0.18 * smoothstep(0.38, 0.48, edge_t) * (1.0 - smoothstep(0.86, 0.96, edge_t));
			dark_edge_wood *= rabbet_step;

			float inner_bevel_hl = (1.0 - smoothstep(0.0, 0.18, edge_t)) * (0.52 + 0.48 * mid_warm);
			float outer_corridor_rim = smoothstep(0.76, 0.98, edge_t) * smoothstep(0.02, 0.35, open_amt);
			vec3 inner_hl_col = vec3(0.45, 0.30, 0.17);
			vec3 outer_rim_col = mix(vec3(0.22, 0.27, 0.36), vec3(0.44, 0.32, 0.20), mid_warm * 0.65);
			bevel_rgb = dark_edge_wood + inner_hl_col * inner_bevel_hl * 0.24 + outer_rim_col * outer_corridor_rim * 0.22;
		}

		vec3 slab_rgb = mix(door_rgb, bevel_rgb, is_bevel);

		float body_a = slab_alpha + hw_alpha * (1.0 - slab_alpha);
		vec3 body_rgb = (slab_rgb * slab_alpha + hw_rgb * hw_alpha * (1.0 - slab_alpha)) / max(body_a, 0.0001);

		// p -> 1.0 时向完整未锁底图零像素误差平滑收束
		if (snap_a > 0.001) {
			vec2 exact_uv = mix(uv_lo, uv_hi, UV);
			vec3 exact_rgb = texture(TEXTURE, exact_uv).rgb;
			float outer_fill = snap_a * (1.0 - body_a);
			float merged_a = body_a + outer_fill;
			vec3 merged_rgb = (body_rgb * body_a + exact_rgb * outer_fill) / max(merged_a, 0.0001);
			body_rgb = mix(merged_rgb, exact_rgb, smoothstep(0.992, 1.0, p) * clamp(full_frame_snap, 0.0, 1.0));
			body_a = merged_a;
		}

		float out_a = body_a + skirt_alpha * (1.0 - body_a);
		vec3 out_rgb = (body_rgb * body_a + skirt_rgb * skirt_alpha * (1.0 - body_a)) / max(out_a, 0.0001);
		COLOR = vec4(out_rgb * v_modulate.rgb, out_a * v_modulate.a);
	}
}

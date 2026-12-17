shader_type canvas_item;

// 现有全部 uniform（100% 保持命名、范围与默认值兼容镜 6 FatherPullHand）
uniform float lamp_energy : hint_range(0.0, 1.6) = 1.0;
uniform vec2 lamp_screen_uv = vec2(0.258, 0.396);
uniform float relight_strength : hint_range(0.0, 1.0) = 0.82;
uniform float shadow_floor : hint_range(0.1, 1.0) = 0.30;
uniform float depth_darken : hint_range(0.0, 1.0) = 0.0;
uniform float despill_magenta : hint_range(0.0, 1.0) = 0.35;
uniform float overall_alpha : hint_range(0.0, 1.0) = 1.0;

// 左侧手腕/袖口隐入洞口暗影裁剪与羽化参数（基于局部 UV，保持与门板同步震动）
uniform float wrist_clip_u : hint_range(0.0, 0.85) = 0.16;
uniform float wrist_feather_u : hint_range(0.02, 0.45) = 0.18;
uniform float wrist_clip_slant : hint_range(-0.35, 0.35) = 0.03;
uniform float wrist_shadow_span : hint_range(0.04, 0.55) = 0.24;
uniform float wood_rim_u : hint_range(0.10, 0.85) = 0.45;

// 手指/整条前臂落于右侧断木门板正面的动态接触阴影参数（光源在左，投影向右下偏）
uniform vec2 contact_shadow_offset = vec2(0.016, 0.017);
uniform float contact_shadow_strength : hint_range(0.0, 1.0) = 0.56;

// v5 新增可选参数（默认 0.0 / 1.0 中性值，供镜 5.5 FatherReachArm 长前臂塞缝启用）
uniform float arm_cavity_vignette : hint_range(0.0, 1.0) = 0.0;
uniform float cavity_center_y : hint_range(0.15, 0.85) = 0.50;
uniform float cavity_pinch_y : hint_range(0.0, 1.0) = 0.45;
uniform float contact_shadow_softness : hint_range(0.2, 2.5) = 1.0;
uniform float rim_wood_ao : hint_range(0.0, 1.0) = 0.0;

uniform sampler2D door_mask : filter_linear, repeat_disable;
uniform vec2 door_origin;
uniform vec2 door_dx;
uniform vec2 door_dy;
varying vec4 v_modulate;

// 纯数学越界安全掩码（绝不接收 TEXTURE，彻底消除大 contact_shadow_offset 采样越界拉边伪影）
float uv_in_bounds(vec2 p) {
	float bx = smoothstep(0.001, 0.012, p.x) * (1.0 - smoothstep(0.988, 0.999, p.x));
	float by = smoothstep(0.001, 0.012, p.y) * (1.0 - smoothstep(0.988, 0.999, p.y));
	return bx * by;
}

void vertex() {
	v_modulate = COLOR;
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	float cav_vig = clamp(arm_cavity_vignette, 0.0, 1.0);

	// 1. 左侧洞口边缘有机裁剪：模拟手腕/短袖折边袖口卡入裂口深暗影，右侧前臂与五指贴门探抓
	float organic = sin(UV.y * 17.0 + 0.8) * 0.008 + sin(UV.y * 37.0 - 1.3) * 0.004;
	float clip_x = wrist_clip_u + (UV.y - 0.5) * wrist_clip_slant + organic;
	float feather = max(wrist_feather_u, 0.01);
	float clip_mask = smoothstep(clip_x, clip_x + feather, UV.x);
	vec2 door_uv = door_origin + UV.x * door_dx + UV.y * door_dy;
	// Only the right lip can be crossed. The opposite side hides the sleeve.
	float behind_wood = texture(door_mask, door_uv).a * (1.0 - smoothstep(0.520, 0.532, door_uv.x));
	float hand_a = tex.a * clip_mask * (1.0 - behind_wood);

	// 2. 7-tap 内联全臂+五指柔和接触投影（零自定义函数传 TEXTURE；支持大偏移且每 tap 严格做越界遮罩）
	vec2 uv_min = vec2(0.002);
	vec2 uv_max = vec2(0.998);
	float pad = smoothstep(0.50, 0.64, UV.x);
	vec2 off = contact_shadow_offset * mix(1.18, 0.62, pad);
	float off_len = length(off);
	float pen_r = mix(0.0035, clamp(off_len * 0.24, 0.004, 0.018), max(cav_vig, smoothstep(0.024, 0.055, off_len)))
		* clamp(contact_shadow_softness, 0.2, 2.5);
	vec2 perp = (off_len > 0.0005) ? vec2(-off.y, off.x) / off_len : vec2(0.0, 1.0);
	vec2 along = (off_len > 0.0005) ? (off / off_len) : vec2(1.0, 0.0);

	vec2 suv0 = UV - off * 0.36;
	vec2 suv1 = UV - off * 0.72;
	vec2 suv2 = UV - off * 1.02;
	vec2 suv3 = UV - off * 0.96 + perp * pen_r;
	vec2 suv4 = UV - off * 0.96 - perp * pen_r;
	vec2 suv5 = UV - off * 1.30 + (perp * 0.62 + along * 0.35) * pen_r;
	vec2 suv6 = UV - off * 1.30 - (perp * 0.62 - along * 0.35) * pen_r;

	float s0 = texture(TEXTURE, clamp(suv0, uv_min, uv_max)).a * uv_in_bounds(suv0);
	float s1 = texture(TEXTURE, clamp(suv1, uv_min, uv_max)).a * uv_in_bounds(suv1);
	float s2 = texture(TEXTURE, clamp(suv2, uv_min, uv_max)).a * uv_in_bounds(suv2);
	float s3 = texture(TEXTURE, clamp(suv3, uv_min, uv_max)).a * uv_in_bounds(suv3);
	float s4 = texture(TEXTURE, clamp(suv4, uv_min, uv_max)).a * uv_in_bounds(suv4);
	float s5 = texture(TEXTURE, clamp(suv5, uv_min, uv_max)).a * uv_in_bounds(suv5);
	float s6 = texture(TEXTURE, clamp(suv6, uv_min, uv_max)).a * uv_in_bounds(suv6);

	// 近贴接触核 (s0, s1) + 柔和半影 (s2..s6)，消除大偏移时的手指重影
	float shadow_src = s0 * 0.22 + s1 * 0.22 + s2 * 0.18 + (s3 + s4) * 0.11 + (s5 + s6) * 0.08;

	float border_safe = smoothstep(0.0, 0.018, UV.x) * (1.0 - smoothstep(0.982, 1.0, UV.x))
		* smoothstep(0.0, 0.018, UV.y) * (1.0 - smoothstep(0.982, 1.0, UV.y));
	float wood_side = smoothstep(wood_rim_u - 0.05, wood_rim_u + 0.09, UV.x);
	float shadow_clip = smoothstep(clip_x, clip_x + feather, UV.x - off.x);
	float d_base = clamp(depth_darken, 0.0, 1.0);
	float max_shadow_a = mix(0.66, 0.78, cav_vig);
	float shadow_a = clamp(
		shadow_src * (1.0 - behind_wood) * wood_side * shadow_clip * border_safe * mix(0.66, 1.12, pad) * contact_shadow_strength * (1.0 - d_base * 0.85),
		0.0,
		max_shadow_a
	);

	if (hand_a <= 0.001 && shadow_a <= 0.001) {
		COLOR = vec4(0.0);
	} else {
		vec3 rgb = tex.rgb;

		// 3. 精准去品红/蓝幕溢色，保住皮肤暖赭与暗夜冷蓝过渡
		if (despill_magenta > 0.001) {
			float mag_excess = max(0.0, min(rgb.r, rgb.b) - rgb.g);
			float desp = clamp(mag_excess * 3.0, 0.0, 1.0) * despill_magenta;
			float luma_d = dot(rgb, vec3(0.299, 0.587, 0.114));
			vec3 neutral_skin = vec3(luma_d * 0.98, luma_d * 0.94, luma_d * 0.92);
			vec3 clamped_rgb = vec3(
				rgb.r - mag_excess * 0.72 * despill_magenta,
				rgb.g + mag_excess * 0.08 * despill_magenta,
				rgb.b - mag_excess * 0.86 * despill_magenta
			);
			rgb = mix(rgb, mix(clamped_rgb, neutral_skin, 0.40), desp);
			// 半透明边缘微量纯蓝幕溢色抑制（不影响内部不透明冷暗皮肤过渡）
			float edge_zone = 1.0 - smoothstep(0.45, 0.95, tex.a);
			float blue_excess = max(0.0, rgb.b - max(rgb.r, rgb.g) - 0.10);
			if (edge_zone > 0.001 && blue_excess > 0.001) {
				rgb.b -= blue_excess * 0.78 * edge_zone * despill_magenta;
			}
		}

		// 4. 基于 SCREEN_UV 的左暖钨丝 (#d99b52) x 右冷靛蓝 (#121b26) 暗室重打光，联动壁灯能量
		vec3 warm_tungsten = vec3(0.851, 0.608, 0.322); // #d99b52
		vec3 cold_indigo = vec3(0.071, 0.106, 0.149);   // #121b26
		vec3 cold_ambient_tint = vec3(0.60, 0.76, 1.02);

		vec2 delta = (SCREEN_UV - lamp_screen_uv) * vec2(1.45, 0.95);
		float dist = length(delta);
		float lamp_falloff = exp(-dist * 2.55) * 0.85 + (1.0 - smoothstep(0.04, 0.68, dist)) * 0.35;
		float horiz_warm = 1.0 - smoothstep(0.20, 0.72, SCREEN_UV.x);
		float warm_field = clamp(mix(horiz_warm, lamp_falloff, 0.62), 0.0, 1.15);

		// 贴近断木边缘且迎向左侧壁灯的指节/小臂上脊部轻微受暖掠光，指尖折向右侧渐入冷暗
		float knuckle_rim = smoothstep(wood_rim_u - 0.10, wood_rim_u + 0.04, UV.x)
			* (1.0 - smoothstep(wood_rim_u + 0.08, wood_rim_u + 0.28, UV.x));
		float arm_top_rim = cav_vig * smoothstep(0.66, 0.28, UV.y) * smoothstep(wood_rim_u - 0.04, wood_rim_u + 0.18, UV.x) * 0.16;
		float energy = max(lamp_energy, 0.0);
		vec3 ambient_light = cold_ambient_tint * shadow_floor;
		vec3 warm_key = mix(vec3(1.0), warm_tungsten * 1.32, 0.85) * (warm_field * 0.90 + knuckle_rim * 0.24 + arm_top_rim * warm_field) * energy;
		vec3 total_light = ambient_light + warm_key;

		float shadow_weight = clamp(1.0 - warm_field * clamp(energy, 0.0, 1.0), 0.0, 1.0);
		vec3 relit = rgb * total_light + cold_indigo * shadow_weight * 0.15;
		rgb = mix(rgb, relit, clamp(relight_strength, 0.0, 1.0));

		// 长前臂紧贴断木裂口右缘处的可选接触挤压 AO（镜 6 默认 rim_wood_ao = 0.0 零影响）
		if (rim_wood_ao > 0.001) {
			float rim_crease = exp(-pow((UV.x - wood_rim_u) / 0.055, 2.0));
			float arm_under = smoothstep(cavity_center_y, cavity_center_y + 0.26, UV.y);
			float crease_ao = 1.0 - clamp(rim_wood_ao, 0.0, 1.0) * (rim_crease * 0.36 + arm_under * 0.16 * cav_vig);
			rgb *= crease_ao;
		}

		// 5. 左侧手腕/袖口洞口暗影沉暗 + 可选裂口挤压暗角 (arm_cavity_vignette) + 实体纵深压黑 (#080b10)
		float shadow_end = clip_x + feather + max(wrist_shadow_span, 0.02);
		float cavity_t = 1.0 - smoothstep(clip_x, shadow_end, UV.x);

		// 裂口上下断木夹紧遮蔽：仅在 arm_cavity_vignette > 0 时激活，在左端洞口内上下收暗挤压袖口根部
		float cavity_zone = 1.0 - smoothstep(clip_x, shadow_end + 0.10, UV.x);
		float dy_cav = abs(UV.y - cavity_center_y);
		float pinch_y = smoothstep(0.11, 0.34, dy_cav) * clamp(cavity_pinch_y, 0.0, 1.0) * cavity_zone;
		// 最左端逼近 clip_x 时迅速沉入洞腔黑影，避免震动时露出半透明硬切边
		float root_sink = (1.0 - smoothstep(clip_x, clip_x + feather * 1.15, UV.x)) * cav_vig;
		float cavity_deep = clamp(max(cavity_t * mix(0.86, 0.96, cav_vig) + pinch_y * 0.58 * cav_vig, root_sink), 0.0, 1.0);
		// 保留浅卡其折边袖口在裂口临界处的层次辨识度，同时最左端无缝沉黑
		float cavity_curve = mix(cavity_deep, pow(max(cavity_deep, 0.0001), 0.88) * step(0.0001, cavity_deep), cav_vig * 0.55);
		float eff_depth = clamp(max(d_base, cavity_curve), 0.0, 1.0);
		if (eff_depth > 0.001) {
			vec3 corridor_black = vec3(0.0314, 0.0431, 0.0627); // #080b10
			float lum = dot(rgb, vec3(0.299, 0.587, 0.114));
			vec3 scotopic = mix(rgb, vec3(lum * 0.88, lum * 0.94, lum * 1.05), eff_depth * 0.55);
			vec3 sunken = scotopic * mix(1.0, 0.08, pow(max(eff_depth, 0.0001), 0.82));
			rgb = mix(sunken, corridor_black, eff_depth * mix(0.68, 0.78, cav_vig));
		}

		// 6. Porter-Duff 合成：实打实前臂与手指叠于柔和接触投影之上
		vec3 shadow_rgb = vec3(0.020, 0.017, 0.022);
		float out_a = hand_a + shadow_a * (1.0 - hand_a);
		vec3 out_rgb = (rgb * hand_a + shadow_rgb * shadow_a * (1.0 - hand_a)) / max(out_a, 0.0001);
		COLOR = vec4(out_rgb * v_modulate.rgb, out_a * v_modulate.a * clamp(overall_alpha, 0.0, 1.0));
	}
}

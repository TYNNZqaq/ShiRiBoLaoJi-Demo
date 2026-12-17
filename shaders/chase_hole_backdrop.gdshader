shader_type canvas_item;

uniform float blur_radius : hint_range(0.0, 8.0) = 3.8;
uniform float dim_amount : hint_range(0.0, 0.98) = 0.76;
uniform float corridor_shadow_x : hint_range(0.0, 1.0) = 0.5;
uniform float corridor_shadow_width : hint_range(0.05, 0.8) = 0.24;
uniform float corridor_shadow_alpha : hint_range(0.0, 1.0) = 0.0;

varying vec4 v_modulate;

void vertex() {
	v_modulate = COLOR;
}

void fragment() {
	// 9-tap 双环纹理空间柔焦（直接使用 TEXTURE_PIXEL_SIZE，零 BackBufferCopy 开销）
	vec2 step_uv = TEXTURE_PIXEL_SIZE * (blur_radius * 1.85);
	vec2 uv_min = vec2(0.001);
	vec2 uv_max = vec2(0.999);

	vec3 acc = texture(TEXTURE, clamp(UV, uv_min, uv_max)).rgb * 0.20;
	acc += texture(TEXTURE, clamp(UV + vec2(step_uv.x * 0.85, 0.0), uv_min, uv_max)).rgb * 0.13;
	acc += texture(TEXTURE, clamp(UV - vec2(step_uv.x * 0.85, 0.0), uv_min, uv_max)).rgb * 0.13;
	acc += texture(TEXTURE, clamp(UV + vec2(0.0, step_uv.y * 0.85), uv_min, uv_max)).rgb * 0.13;
	acc += texture(TEXTURE, clamp(UV - vec2(0.0, step_uv.y * 0.85), uv_min, uv_max)).rgb * 0.13;
	acc += texture(TEXTURE, clamp(UV + vec2(step_uv.x * 1.25, step_uv.y * 1.25), uv_min, uv_max)).rgb * 0.07;
	acc += texture(TEXTURE, clamp(UV + vec2(-step_uv.x * 1.25, step_uv.y * 1.25), uv_min, uv_max)).rgb * 0.07;
	acc += texture(TEXTURE, clamp(UV + vec2(step_uv.x * 1.25, -step_uv.y * 1.25), uv_min, uv_max)).rgb * 0.07;
	acc += texture(TEXTURE, clamp(UV + vec2(-step_uv.x * 1.25, -step_uv.y * 1.25), uv_min, uv_max)).rgb * 0.07;

	// 暖黑夜色压暗（兼顾裂口周边轻微暗角）
	float vig = smoothstep(0.18, 0.72, length((SCREEN_UV - vec2(0.50, 0.40)) * vec2(1.25, 1.0)));
	float eff_dim = clamp(dim_amount + vig * 0.10 * dim_amount, 0.0, 0.985);
	vec3 warm_night_dark = vec3(0.044, 0.036, 0.035);
	vec3 col = mix(acc * 0.92, warm_night_dark, eff_dim);

	// 模糊人形暗影遮光带：基于 SCREEN_UV，保证与 AtlasTexture 裁切无关并精准对准裂口
	float s_alpha = clamp(corridor_shadow_alpha, 0.0, 1.0);
	if (s_alpha > 0.001) {
		float half_w = max(corridor_shadow_width * 0.5, 0.025);
		// 上部头颅略收窄、下部双肩自然展开；遮挡强度趋近 1.0 时头顶同步压高实现走廊光骤断
		float shoulder_profile = mix(0.72, 1.26, smoothstep(0.28, 0.54, SCREEN_UV.y));
		float head_top = mix(0.20, 0.04, s_alpha);
		float head_cap = smoothstep(head_top - 0.08, head_top + 0.10, SCREEN_UV.y);
		float eff_w = half_w * shoulder_profile;
		float dx = abs(SCREEN_UV.x - corridor_shadow_x);
		float horiz_band = 1.0 - smoothstep(eff_w * 0.32, eff_w * 1.42, dx);
		float shadow_mask = clamp(horiz_band * head_cap * s_alpha, 0.0, 1.0);
		col = mix(col, vec3(0.014, 0.016, 0.022), shadow_mask);
	}

	COLOR = vec4(col * v_modulate.rgb, v_modulate.a);
}

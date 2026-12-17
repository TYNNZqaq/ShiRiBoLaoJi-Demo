shader_type canvas_item;

uniform float lamp_energy : hint_range(0.0, 1.6) = 1.0;
uniform vec2 lamp_screen_uv = vec2(0.258, 0.396);
uniform float relight_strength : hint_range(0.0, 1.0) = 0.78;
uniform float shadow_floor : hint_range(0.1, 1.0) = 0.34;
uniform float depth_darken : hint_range(0.0, 1.0) = 0.0;
uniform float despill_magenta : hint_range(0.0, 1.0) = 0.0;
uniform float overall_alpha : hint_range(0.0, 1.0) = 1.0;

varying vec4 v_modulate;

void vertex() {
	v_modulate = COLOR;
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	if (tex.a <= 0.001) {
		COLOR = vec4(0.0);
	} else {
		vec3 rgb = tex.rgb;

		// 1. 精准抑制蓝幕/紫边溢色（仅作用于 R、B 同时高于 G 的品红/淡紫溢边，不伤钢刃冷蓝与钨丝暖金）
		if (despill_magenta > 0.001) {
			float mag_excess = max(0.0, min(rgb.r, rgb.b) - rgb.g);
			float desp = clamp(mag_excess * 3.0, 0.0, 1.0) * despill_magenta;
			float luma_d = dot(rgb, vec3(0.299, 0.587, 0.114));
			vec3 neutral_steel = vec3(luma_d * 0.94, luma_d * 0.96, luma_d * 1.00);
			vec3 clamped_rgb = vec3(
				rgb.r - mag_excess * 0.76 * despill_magenta,
				rgb.g + mag_excess * 0.10 * despill_magenta,
				rgb.b - mag_excess * 0.86 * despill_magenta
			);
			rgb = mix(rgb, mix(clamped_rgb, neutral_steel, 0.45), desp);
		}

		// 2. 基于 SCREEN_UV 的暗夜左暖钨丝 (#d99b52) x 右冷靛蓝 (#121b26) 环境重打光
		vec3 warm_tungsten = vec3(0.851, 0.608, 0.322); // #d99b52
		vec3 cold_indigo = vec3(0.071, 0.106, 0.149);   // #121b26
		vec3 cold_ambient_tint = vec3(0.62, 0.78, 1.04);

		// 考虑 16:9 画面宽高比计算壁灯衰减，并结合左右门面光影梯度
		vec2 delta = (SCREEN_UV - lamp_screen_uv) * vec2(1.45, 0.95);
		float dist = length(delta);
		float lamp_falloff = exp(-dist * 2.55) * 0.85 + smoothstep(0.68, 0.04, dist) * 0.35;
		float horiz_warm = 1.0 - smoothstep(0.20, 0.72, SCREEN_UV.x);
		float warm_field = clamp(mix(horiz_warm, lamp_falloff, 0.62), 0.0, 1.15);

		float energy = max(lamp_energy, 0.0);
		vec3 ambient_light = cold_ambient_tint * shadow_floor;
		vec3 warm_key = mix(vec3(1.0), warm_tungsten * 1.32, 0.85) * warm_field * energy * 0.92;
		vec3 total_light = ambient_light + warm_key;

		// 暗部补入极轻微的冷靛蓝环境反光，防止高反差压黑死板
		float shadow_weight = clamp(1.0 - warm_field * clamp(energy, 0.0, 1.0), 0.0, 1.0);
		vec3 relit = rgb * total_light + cold_indigo * shadow_weight * 0.14;
		rgb = mix(rgb, relit, clamp(relight_strength, 0.0, 1.0));

		// 3. 纵深沉暗：将物体实体压入门外深暗走廊 (#080b10)，替代幽灵透明消散
		float d = clamp(depth_darken, 0.0, 1.0);
		if (d > 0.001) {
			vec3 corridor_black = vec3(0.0314, 0.0431, 0.0627); // #080b10
			float lum = dot(rgb, vec3(0.299, 0.587, 0.114));
			// 暗处弱视觉降饱和 + 实体光照衰减 + 融合进走廊暗底
			vec3 scotopic = mix(rgb, vec3(lum * 0.88, lum * 0.94, lum * 1.06), d * 0.55);
			vec3 sunken = scotopic * mix(1.0, 0.09, pow(d, 0.82));
			rgb = mix(sunken, corridor_black, d * 0.68);
		}

		COLOR = vec4(rgb * v_modulate.rgb, tex.a * v_modulate.a * clamp(overall_alpha, 0.0, 1.0));
	}
}

shader_type canvas_item;

uniform int blood_stage : hint_range(0, 2) = 0;
uniform float blood_intensity : hint_range(0.0, 1.0) = 1.0;
uniform float paper_opacity : hint_range(0.0, 1.0) = 1.0;
uniform float blood_flow_speed : hint_range(0.0, 2.0) = 0.35;
uniform vec4 stain_color : source_color = vec4(0.45, 0.03, 0.04, 1.0); // 暗褐干血
uniform vec4 fresh_blood_color : source_color = vec4(0.72, 0.02, 0.05, 1.0); // 鲜红渗血

float hash21(vec2 p) {
    p = fract(p * vec2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}

float noise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    float a = hash21(i);
    float b = hash21(i + vec2(1.0, 0.0));
    float c = hash21(i + vec2(0.0, 1.0));
    float d = hash21(i + vec2(1.0, 1.0));
    return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
    float v = 0.0;
    float a = 0.5;
    for (int i = 0; i < 3; i++) {
        v += a * noise(p);
        p *= 2.03;
        a *= 0.5;
    }
    return v;
}

float fbm4(vec2 p) {
    float v = 0.0;
    float a = 0.5;
    mat2 rot = mat2(vec2(0.80, -0.60), vec2(0.60, 0.80));
    for (int i = 0; i < 4; i++) {
        v += a * noise(p);
        p = rot * p * 2.04 + vec2(17.1, 31.7);
        a *= 0.5;
    }
    return v;
}

float blood_drip(vec2 uv, float x0, float y_start, float y_end, float half_w, float seed, float cap_n) {
    float len = y_end - y_start;
    if (len <= 0.004 || uv.y < y_start - 0.01 || uv.y > y_end + half_w * 3.0) {
        return 0.0;
    }
    float t_y = clamp((uv.y - y_start) / len, 0.0, 1.0);
    // 沿纸纤维重力蜿蜒的细腻垂滴路径
    float meander = (noise(vec2(uv.y * 14.0, seed)) - 0.5) * 0.020
        + (noise(vec2(uv.y * 34.0, seed + 5.7)) - 0.5) * 0.007;
    float cx = x0 + meander * smoothstep(0.0, 0.20, t_y);
    // 上端细微汇入、中段随毛细张力自然收细、末端微鼓悬滴
    float funnel = pow(max(1.0 - t_y, 0.0), 3.4) * 1.45;
    float pinch = 0.62 + 0.38 * noise(vec2(uv.y * 20.0, seed + 2.3));
    float bead = exp(-pow((t_y - 0.94) / 0.075, 2.0)) * 0.58;
    float w = half_w * (pinch + funnel + bead) * (0.72 + 0.56 * cap_n);
    float dx = abs(uv.x - cx);
    float stem = smoothstep(w * 1.45, w * 0.22, dx)
        * smoothstep(y_start - 0.004, y_start + 0.014, uv.y)
        * (1.0 - smoothstep(y_end - half_w * 0.5, y_end + half_w * 1.0, uv.y));
    float tip_d = length(vec2((uv.x - cx) / max(w * 1.18, 0.001), (uv.y - y_end) / max(w * 1.55, 0.001)));
    float tip = smoothstep(1.15, 0.28, tip_d) * smoothstep(0.004, 0.022, len);
    // 垂滴中下段略减饱和浓稠感，更贴近纸面自然干涸渗透
    float taper_den = mix(0.95, 0.72, t_y * 0.65) + tip * 0.25;
    return clamp(max(stem, tip) * taper_den, 0.0, 1.0);
}

void fragment() {
    vec4 tex = texture(TEXTURE, UV);
    if (tex.a < 0.01 || blood_stage == 0) {
        COLOR = tex;
    } else {
        vec3 col = tex.rgb;
        // 顶部图钉孔位置 (0.5, 0.08) 与四角距离
        float pin_dist = distance(UV, vec2(0.5, 0.08));
        float edge_dist = min(min(UV.x, 1.0 - UV.x), min(UV.y, 1.0 - UV.y));
        float n = noise(UV * 8.0);

        if (blood_stage == 1) {
            // 阶段 1：纸角与钉孔周围出现暗褐血晕
            float pin_stain = smoothstep(0.26, 0.04, pin_dist + n * 0.08);
            float corner_stain = smoothstep(0.18, 0.0, edge_dist + n * 0.06) * 0.65;
            float mask = clamp(pin_stain + corner_stain, 0.0, 0.85) * blood_intensity;
            col = mix(col, col * stain_color.rgb * 1.4, mask);
        } else if (blood_stage >= 2) {
            // 阶段 2：域扭曲多层 FBM 纸纤维毛细浸润 + Multiply/Color-Burn 物理吃墨（零 TIME 往复，严格由 blood_intensity 单调驱动）
            float inten = clamp(blood_intensity, 0.0, 1.0);
            if (inten > 0.0001) {
                // 两级域扭曲 + 多尺度纸纤维毛细微纹理，形成真实不规则毛细浸润前缘（非柔和喷枪模糊）
                vec2 warp_q = vec2(fbm4(UV * 4.8 + vec2(1.7, 9.2)), fbm4(UV * 4.8 + vec2(8.3, 2.8)));
                vec2 warp_r = vec2(
                    fbm4(UV * 11.5 + 1.75 * warp_q + vec2(3.1, 4.4)),
                    fbm4(UV * 11.5 + 1.75 * warp_q + vec2(6.5, 1.2))
                );
                float broad_wash = fbm4(UV * 3.4 + warp_q * 0.9);
                float fiber_cap = fbm4(UV * vec2(28.0, 24.0) + warp_r * 1.5);
                float fine_grain = noise(UV * vec2(260.0, 220.0) + warp_q * 4.0);
                vec2 w_uv = UV + (warp_q - 0.5) * 0.095 + (warp_r - 0.5) * 0.040;
                float cap_edge = (fiber_cap - 0.5) * 0.055 + (fine_grain - 0.5) * 0.022;

                // 1) 顶钉孔 (0.5, 0.08) 渗血（中心上收至 y=0.040 并纵向收紧，自然浸润顶部钉夹且绝不压到下方编号行）
                float pin_d = length((w_uv - vec2(0.50, 0.040)) * vec2(0.95, 2.70));
                float pin_reach = mix(0.018, 0.132, pow(inten, 0.78));
                float pin_soak = smoothstep(pin_reach, pin_reach * 0.44, pin_d + cap_edge * 0.75);
                float pin_core = smoothstep(pin_reach * 0.60, 0.012, pin_d + cap_edge * 0.45);

                // 2) 四角毛细向内渗开（左上角略收紧避开首字“老”，右下角与撕口重点加深）
                float r_tl = mix(0.025, 0.190, inten);
                float r_tr = mix(0.040, 0.285, inten);
                float r_bl = mix(0.045, 0.285, inten);
                float r_br = mix(0.065, 0.410, inten);
                float c_tl = smoothstep(r_tl, r_tl * 0.42, length(w_uv * vec2(1.22, 1.32)) + cap_edge * 0.80);
                float c_tr = smoothstep(r_tr, r_tr * 0.42, length((w_uv - vec2(1.0, 0.0)) * vec2(0.92, 1.18)) + cap_edge);
                float c_bl = smoothstep(r_bl, r_bl * 0.42, length((w_uv - vec2(0.0, 1.0)) * vec2(0.95, 1.10)) + cap_edge);
                float c_br = smoothstep(r_br, r_br * 0.38, length((w_uv - vec2(0.96, 0.96)) * vec2(0.86, 1.04)) + cap_edge * 1.1);
                float corner_soak = max(max(c_tl * 0.86, c_tr * 0.90), max(c_bl * 0.88, c_br));

                // 3) 右缘不规则向内浸润与右下撕口 (0.85, 0.97) 血渍
                float right_var = 0.56 + 0.82 * fbm4(vec2(UV.y * 5.4 + 2.3, 4.1));
                float right_reach = mix(0.018, 0.215, pow(inten, 0.84)) * right_var;
                float right_soak = smoothstep(right_reach, right_reach * 0.38, (1.0 - w_uv.x) + cap_edge * 0.90);

                float tear_d = length((w_uv - vec2(0.85, 0.97)) * vec2(1.04, 1.24));
                float tear_reach = mix(0.030, 0.335, pow(inten, 0.80));
                float tear_soak = smoothstep(tear_reach, tear_reach * 0.38, tear_d + cap_edge);
                float tear_core = smoothstep(tear_reach * 0.58, 0.015, tear_d + cap_edge * 0.55);

                // 其余三边柔和细毛边浸润
                float l_r = mix(0.008, 0.072, inten);
                float t_r = mix(0.006, 0.052, inten);
                float b_r = mix(0.010, 0.095, inten);
                float left_soak = smoothstep(l_r, l_r * 0.32, w_uv.x + cap_edge * 0.50) * 0.74;
                float top_soak = smoothstep(t_r, t_r * 0.32, w_uv.y + cap_edge * 0.45) * 0.66;
                float bot_soak = smoothstep(b_r, b_r * 0.32, (1.0 - w_uv.y) + cap_edge * 0.60) * 0.80;
                float rim_soak = max(max(left_soak, top_soak), max(bot_soak, right_soak));

                // 4) 4 道细腻自然边缘垂滴（纤细有机，严密避开中部文字、整行顶部编号与右上角伯劳铅笔画）
                float drip1 = blood_drip(UV, 0.032, 0.010, mix(0.010, 0.38, pow(inten, 0.88)), 0.0038, 1.3, fiber_cap);
                float drip2 = blood_drip(UV, 0.018, 0.010, mix(0.010, 0.18, pow(inten, 0.94)), 0.0030, 3.1, fiber_cap);
                float drip3 = blood_drip(UV, 0.742, 0.010, mix(0.010, 0.44, pow(inten, 0.85)), 0.0045, 4.7, fiber_cap);
                float drip4 = blood_drip(UV, 0.954, 0.010, mix(0.010, 0.60, pow(inten, 0.82)), 0.0052, 11.4, fiber_cap);
                float drips = max(max(drip1, drip2), max(drip3, drip4));

                // 5) 中部文字阅读区 UV.x∈[0.10, 0.74], UV.y∈[0.15, 0.82] 与顶部编号行 UV.x∈[0.06, 0.66], UV.y∈[0.070, 0.145] 满权重保护
                float rx = smoothstep(0.04, 0.12, UV.x) * (1.0 - smoothstep(0.72, 0.81, UV.x));
                float ry = smoothstep(0.09, 0.16, UV.y) * (1.0 - smoothstep(0.80, 0.89, UV.y));
                float read_zone = rx * ry;
                float hx = smoothstep(0.035, 0.060, UV.x) * (1.0 - smoothstep(0.66, 0.72, UV.x));
                float hy = smoothstep(0.064, 0.078, UV.y) * (1.0 - smoothstep(0.145, 0.168, UV.y));
                float header_zone = hx * hy;
                float text_protect = clamp(max(read_zone, header_zone), 0.0, 1.0);

                // 汇总毛细血浸场（卷宗编号行几乎全净保护，推理台满强度 inten>0.78 仍保留低频深浸衬托浅色字）
                float raw_soak = clamp(max(max(pin_soak, corner_soak), max(rim_soak, tear_soak)) + drips * 0.82, 0.0, 1.25);
                float heavy_card_boost = smoothstep(0.78, 1.0, inten);
                float header_clean = mix(0.12, 0.03, header_zone);
                float zone_atten = mix(1.0, mix(header_clean, 0.48, heavy_card_boost), text_protect);
                float ambient_wash = (0.03 + 0.04 * broad_wash) * inten * mix(0.60, 1.0, 1.0 - text_protect)
                    + 0.36 * heavy_card_boost * (0.72 + 0.28 * broad_wash);
                float soak = clamp((raw_soak * zone_atten + ambient_wash) * (0.48 + 0.52 * inten), 0.0, 1.25);

                // 干涸暗褐核（钉孔中心、四角极边、右下撕口核、垂滴脊线）+ 毛细浸润前缘干涸色素沉积环（coffee-ring）
                float corner_core = smoothstep(0.55, 0.94, corner_soak);
                float right_core = smoothstep(0.54, 0.94, right_soak);
                float dry_core = clamp(
                    max(max(pin_core, tear_core), max(max(corner_core, right_core), drips * 0.65)) * zone_atten,
                    0.0,
                    1.0
                ) * inten;
                float cap_rim = smoothstep(0.12, 0.34, soak) * (1.0 - smoothstep(0.36, 0.66, soak));

                // Multiply (Beer-Lambert 正片叠底吃墨) + Color-Burn（褶皱深核），彻底消除实色 mix 导致的粉红大块
                vec3 wet_dye = clamp(fresh_blood_color.rgb * vec3(0.76, 0.40, 0.35) + vec3(0.06, 0.022, 0.024), vec3(0.02), vec3(0.68));
                vec3 dry_dye = clamp(stain_color.rgb * vec3(0.58, 0.44, 0.36) + vec3(0.042, 0.020, 0.016), vec3(0.02), vec3(0.38));
                vec3 dye = mix(wet_dye, dry_dye, clamp(dry_core * 0.86 + cap_rim * 0.46, 0.0, 1.0));

                float paper_luma = dot(col, vec3(0.299, 0.587, 0.114));
                float crease_abs = 1.0 + clamp((0.72 - paper_luma) * 1.45, 0.0, 0.48);
                float optical_d = clamp(
                    (soak + cap_rim * 0.16 * (1.0 - text_protect)) * (0.93 + 0.14 * fine_grain) * crease_abs,
                    0.0,
                    1.38
                );

                vec3 mult_blood = col * pow(max(dye, vec3(0.015)), vec3(optical_d));
                vec3 burn_tint = mix(vec3(1.0), clamp(dye * 1.32, vec3(0.08), vec3(0.95)), clamp(dry_core * 0.78 + soak * 0.22, 0.0, 1.0));
                vec3 burn_blood = 1.0 - clamp((1.0 - col) / max(burn_tint, vec3(0.08)), vec3(0.0), vec3(1.0));
                col = mix(mult_blood, min(mult_blood, burn_blood), clamp(dry_core * 0.58 + cap_rim * 0.34, 0.0, 0.68));
            }
        }
        float tape = (1.0-smoothstep(0.15,0.18,abs(UV.x-0.51))) * (1.0-smoothstep(0.32,0.37,UV.y))
            * smoothstep(0.125,0.19,tex.g-tex.b) * smoothstep(0.40,0.53,tex.g);
        COLOR = vec4(mix(col,tex.rgb,tape), tex.a);
    }
    COLOR.a *= paper_opacity;
}

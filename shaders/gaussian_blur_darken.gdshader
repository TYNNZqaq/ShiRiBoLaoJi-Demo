shader_type canvas_item;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float blur_amount : hint_range(0.0, 5.0) = 2.6;
uniform float dim_amount : hint_range(0.0, 0.9) = 0.52;
uniform float vignette_strength : hint_range(0.0, 1.0) = 0.35;
uniform float grain_amount : hint_range(0.0, 0.05) = 0.015;

float hash12(vec2 p) {
    return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
    // 9-tap 十字+对角像素偏移：即使驱动未生成屏幕 mipmap，也能得到柔焦而非块状伪影。
    float lod = blur_amount * 0.6;
    vec2 px = SCREEN_PIXEL_SIZE * (1.0 + blur_amount * 1.6);
    vec3 acc = textureLod(screen_texture, SCREEN_UV, lod).rgb * 0.20;
    acc += textureLod(screen_texture, SCREEN_UV + vec2(px.x, 0.0), lod).rgb * 0.12;
    acc += textureLod(screen_texture, SCREEN_UV - vec2(px.x, 0.0), lod).rgb * 0.12;
    acc += textureLod(screen_texture, SCREEN_UV + vec2(0.0, px.y), lod).rgb * 0.12;
    acc += textureLod(screen_texture, SCREEN_UV - vec2(0.0, px.y), lod).rgb * 0.12;
    acc += textureLod(screen_texture, SCREEN_UV + px * vec2(0.7, 0.7), lod).rgb * 0.08;
    acc += textureLod(screen_texture, SCREEN_UV + px * vec2(-0.7, 0.7), lod).rgb * 0.08;
    acc += textureLod(screen_texture, SCREEN_UV + px * vec2(0.7, -0.7), lod).rgb * 0.08;
    acc += textureLod(screen_texture, SCREEN_UV + px * vec2(-0.7, -0.7), lod).rgb * 0.08;
    float vig = smoothstep(0.30, 0.95, length((SCREEN_UV - vec2(0.5)) * vec2(1.15, 1.0)));
    float dim = clamp(dim_amount * (1.0 + (vig - 0.5) * vignette_strength * 1.2), 0.0, 0.95);
    vec3 col = mix(acc, vec3(0.08, 0.06, 0.05), dim);
    col += (hash12(floor(SCREEN_UV / SCREEN_PIXEL_SIZE)) - 0.5) * grain_amount * dim_amount;
    COLOR = vec4(col, 1.0);
}

shader_type canvas_item;

uniform float openness : hint_range(0.0, 1.0) = 1.0;
uniform vec2 focus_uv = vec2(0.55, 0.52);
uniform vec4 dark_color : source_color = vec4(0.055, 0.043, 0.035, 1.0);

void fragment() {
    if (openness <= 0.001) {
        COLOR = vec4(dark_color.rgb, 1.0);
    } else {
        vec2 delta = UV - focus_uv;
        float vertical_aperture = max(0.02, openness * 0.58);
        float horizontal_aperture = max(0.08, 0.30 + openness * 0.55);
        vec2 norm = vec2(delta.x / horizontal_aperture, delta.y / vertical_aperture);
        float dist = length(norm);
        float softness = mix(0.18, 0.48, openness);
        float rim = smoothstep(1.0 - softness, 1.08, dist);
        float base_vignette = smoothstep(0.45, 1.25, length(delta * vec2(1.05, 1.35))) * 0.28;
        COLOR = vec4(dark_color.rgb, clamp(max(rim, base_vignette), 0.0, 1.0));
    }
}

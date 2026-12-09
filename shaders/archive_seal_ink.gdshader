shader_type canvas_item;

uniform vec4 pigment_color : source_color = vec4(0.463, 0.173, 0.161, 1.0);
uniform vec2 pigment_range = vec2(0.02, 0.18);
uniform float ink_opacity : hint_range(0.0, 1.0) = 0.9;

void fragment() {
    vec4 source = texture(TEXTURE, UV);
    // Keep the red pigment; pale matte/fringe pixels become the paper showing through.
    float pigment = max(0.0, source.r - max(source.g, source.b));
    float coverage = smoothstep(pigment_range.x, pigment_range.y, pigment);
    COLOR = vec4(pigment_color.rgb, source.a * coverage * ink_opacity);
}

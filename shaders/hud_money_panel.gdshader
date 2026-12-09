shader_type canvas_item;

uniform vec4 original_ruler_uv = vec4(0.0);

void fragment() {
    vec4 source = texture(TEXTURE, UV);
    // Original brass marks are reused as calibrated atlas ticks, not covered by another bar.
    bool inside_ruler = UV.x >= original_ruler_uv.x && UV.y >= original_ruler_uv.y
        && UV.x < original_ruler_uv.z && UV.y < original_ruler_uv.w;
    COLOR = vec4(source.rgb, inside_ruler ? 0.0 : source.a);
}

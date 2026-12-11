shader_type canvas_item;
uniform float feather_px = 2.0;
uniform vec4 uv_rect = vec4(0.0, 0.0, 1.0, 1.0);
void fragment() {
	float left = (UV.x - uv_rect.x) / TEXTURE_PIXEL_SIZE.x;
	float right = (uv_rect.z - UV.x) / TEXTURE_PIXEL_SIZE.x;
	// CanvasItem COLOR already contains the sampled texture and modulate.
	COLOR.a *= smoothstep(0.0, feather_px, min(left, right));
}

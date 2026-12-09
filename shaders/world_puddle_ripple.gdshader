shader_type canvas_item;
render_mode blend_add;
uniform vec4 glow_color : source_color = vec4(1.0, 0.72, 0.41, 1.0);
uniform float intensity : hint_range(0.0, 1.0) = 0.45;
uniform float ripple_density = 9.0;
uniform float ripple_speed = 1.6;
uniform float ripple_strength = 0.018;
uniform float edge_feather : hint_range(0.01, 0.5) = 0.22;
uniform sampler2D ripple_texture : filter_linear, repeat_disable;
uniform bool use_ripple_texture = false;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void fragment() {
	vec2 cell = floor(UV * ripple_density);
	vec2 local = fract(UV * ripple_density) - 0.5;
	float t = fract(TIME * ripple_speed * 0.25 + hash(cell));
	float ring = smoothstep(0.06, 0.0, abs(length(local * vec2(1.0, 2.2)) - t * 0.5)) * (1.0 - t);
	if (use_ripple_texture) {
		// Each cell expands a local ellipse; no screen read or back buffer is used.
		vec2 ring_uv = local / max(t, 0.05) + vec2(0.5);
		float bounds = step(0.0, ring_uv.x) * step(ring_uv.x, 1.0)
			* step(0.0, ring_uv.y) * step(ring_uv.y, 1.0);
		ring = texture(ripple_texture, clamp(ring_uv, vec2(0.0), vec2(1.0))).a * bounds * (1.0 - t);
	}
	vec2 uv = UV + normalize(local + vec2(0.0001)) * ring * ripple_strength;
	float a = texture(TEXTURE, uv).a;
	float f = smoothstep(0.0, edge_feather, UV.x) * smoothstep(0.0, edge_feather, 1.0 - UV.x)
		* smoothstep(0.0, edge_feather, UV.y) * smoothstep(0.0, edge_feather, 1.0 - UV.y);
	COLOR = vec4(glow_color.rgb, clamp((a * intensity + ring * 0.12) * f, 0.0, 1.0));
}

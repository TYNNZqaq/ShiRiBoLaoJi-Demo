shader_type canvas_item;

uniform vec4 grade_tint : source_color = vec4(1.0);
uniform vec4 rim_color : source_color = vec4(1.0, 0.725, 0.41, 1.0);
uniform float rim_strength : hint_range(0.0, 1.5) = 0.0;
uniform float rim_dir = 1.0;            // UV 空间方向：+1 取右侧邻点，-1 取左侧（已考虑 flip_h）
uniform float rim_width_px : hint_range(0.0, 16.0) = 6.0;
uniform float fill_strength : hint_range(0.0, 1.0) = 0.0;
uniform float breath_amp : hint_range(0.0, 0.03) = 0.0;
uniform float breath_speed = 2.0;
uniform float breath_phase = 0.0;
uniform float foot_local_y = 364.0;     // 精灵局部坐标中的脚底 Y（NPC 364 / 主角 190）
uniform float turn_squash : hint_range(0.2, 1.0) = 1.0;
varying vec4 actor_modulate;

void vertex() {
	actor_modulate = COLOR;
	float k = 1.0 + breath_amp * sin(TIME * breath_speed + breath_phase);
	VERTEX.y = foot_local_y + (VERTEX.y - foot_local_y) * k;
	VERTEX.x *= turn_squash;
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	// Fragment COLOR already includes TEXTURE in Godot 4. Sample it only once.
	vec4 c = tex * actor_modulate;
	c.rgb *= grade_tint.rgb;
	if (rim_strength > 0.001 || fill_strength > 0.001) {
		float neighbor = texture(TEXTURE, UV + vec2(rim_dir * rim_width_px, 0.0) * TEXTURE_PIXEL_SIZE).a;
		float edge = clamp(tex.a - neighbor, 0.0, 1.0);
		c.rgb += rim_color.rgb * edge * rim_strength * tex.a;
		c.rgb = mix(c.rgb, c.rgb * rim_color.rgb * 1.15, fill_strength * tex.a);
	}
	COLOR = c;
}

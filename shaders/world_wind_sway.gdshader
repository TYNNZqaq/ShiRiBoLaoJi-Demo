shader_type canvas_item;
uniform float highlight_strength : hint_range(0.0, 1.0) = 0.0;
uniform vec4 highlight_color : source_color = vec4(0.95, 0.84, 0.60, 1.0);
uniform float sway_amp_px = 4.0;
uniform float sway_freq = 1.0;
uniform float sway_phase = 0.0;
uniform float anchor_mode = 0.0;
uniform float light_clock = -1.0;
void vertex() {
	float weight = smoothstep(0.08,1.0,anchor_mode < 0.5 ? UV.y : 1.0-UV.y);
	VERTEX.x += sin((light_clock<0.?TIME:light_clock)*sway_freq*6.28318+sway_phase+UV.y*2.2)*sway_amp_px*weight;
}
void fragment() {
	if (highlight_strength > 0.0) {
		vec3 d = vec3(TEXTURE_PIXEL_SIZE * 2.5,0.0);
		float edge = max(max(texture(TEXTURE,UV+d.xz).a,texture(TEXTURE,UV-d.xz).a),
			max(texture(TEXTURE,UV+d.zy).a,texture(TEXTURE,UV-d.zy).a));
		float glow = highlight_strength * max(0.0,edge-COLOR.a);
		COLOR.rgb = mix(COLOR.rgb + 0.06 * highlight_strength,highlight_color.rgb,glow/max(COLOR.a+glow,0.001));
		COLOR.a += glow;
	}
}

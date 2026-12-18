shader_type canvas_item;
render_mode blend_add;
uniform vec4 beam_color : source_color = vec4(1.0, 0.86, 0.6, 1.0);
uniform float intensity : hint_range(0.0, 1.0) = 0.32;
uniform float sway_amp = 0.012;
uniform float sway_speed = 0.35;
uniform float breath_hz = 0.22;
uniform float light_clock = -1.0;
uniform vec4 clip_box;
varying vec2 wp;
void vertex(){wp=(MODEL_MATRIX*vec4(VERTEX,0.,1.)).xy;}
void fragment() {
	vec2 edge=min(wp-clip_box.xy,clip_box.zw-wp);
	if(min(edge.x,edge.y)<0.) discard;
	float clock = light_clock < 0. ? TIME : light_clock;
	vec2 uv = UV;
	uv.x += sin(clock * sway_speed + uv.y * 6.2831) * sway_amp;
	float a = texture(TEXTURE, uv).a;
	float breath = 0.82 + 0.18 * sin(clock * breath_hz * 6.2831);
	COLOR = vec4(beam_color.rgb, a * intensity * breath);
}

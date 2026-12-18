shader_type canvas_item;
render_mode blend_mul;
#include "res://shaders/sample_leaf.gdshaderinc"
varying vec2 world_pos;
void vertex(){world_pos=(MODEL_MATRIX*vec4(VERTEX,0.,1.)).xy;}
uniform vec4 shadow_color : source_color = vec4(0.62, 0.56, 0.5, 1.0);
uniform float strength : hint_range(0.0, 1.0) = 0.35;
uniform float sway_amp = 0.006;
uniform float sway_speed = 0.6;
void fragment() {
	vec2 uv = UV + vec2(sin(TIME * sway_speed + UV.y * 9.0), cos(TIME * sway_speed * 0.8 + UV.x * 7.0)) * sway_amp;
	float m = texture(TEXTURE, uv).r * texture(TEXTURE, uv).a;
	COLOR = mix(vec4(1.0), vec4(shadow_color.rgb, 1.0), clamp(m * strength, 0.0, 1.0));
	if (leaf_bounds.z>0.) COLOR=vec4(vec3(1.)-canopy(world_pos)*vec3(.155,.18,.205),1.);
}

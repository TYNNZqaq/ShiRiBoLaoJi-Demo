shader_type canvas_item;
#include "res://shaders/sample_leaf.gdshaderinc"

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
varying vec2 world_pos;
uniform bool managed = false;
uniform float light_clock;
uniform vec2 frame_origin;
uniform vec2 frame_size = vec2(1.0);
uniform vec2 upper_range = vec2(0.24, 0.84);
uniform vec2 face_range = vec2(0.08, 0.34);
uniform vec3 left_light;
uniform vec3 right_light;
uniform vec3 top_light;
uniform vec3 ground_light;
uniform vec3 soft_fill;

vec3 frame_sample(vec2 p, vec2 pixel) {
	vec2 last = frame_origin + frame_size;
	bool outside = any(lessThan(p, frame_origin)) || any(greaterThanEqual(p, last));
	return vec3(clamp(p, frame_origin + pixel*0.5, max(frame_origin + pixel*0.5,last - pixel*0.5)), outside ? 0. : 1.);
}

void vertex() {
	actor_modulate = COLOR;
	float k = 1.0 + breath_amp * sin((managed ? light_clock : TIME) * breath_speed + breath_phase);
	VERTEX.y = foot_local_y + (VERTEX.y - foot_local_y) * k;
	VERTEX.x *= turn_squash;
	world_pos = (MODEL_MATRIX * vec4(VERTEX,0.,1.)).xy;
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	// Fragment COLOR already includes TEXTURE in Godot 4. Sample it only once.
	vec4 c = tex * actor_modulate;
	c.rgb *= grade_tint.rgb;
	if (managed) {
		vec2 f = (UV - frame_origin) / max(frame_size,vec2(.0001));
		vec2 px = TEXTURE_PIXEL_SIZE;
		vec2 d = rim_width_px * px;
		float upper = 1.0 - smoothstep(upper_range.x, upper_range.y, f.y);
		vec3 l=frame_sample(UV-vec2(d.x,0.),px);
		vec3 r=frame_sample(UV+vec2(d.x,0.),px);
		vec3 t=frame_sample(UV-vec2(0.,d.y),px);
		vec3 edge = left_light * max(0.,tex.a-texture(TEXTURE,l.xy).a*l.z)
			+ right_light * max(0.,tex.a-texture(TEXTURE,r.xy).a*r.z)
			+ top_light * max(0.,tex.a-texture(TEXTURE,t.xy).a*t.z);
		vec3 energy = (edge + soft_fill * (0.32 + c.rgb)) * mix(0.14,1.,upper)
			+ ground_light * smoothstep(0.64,0.90,f.y);
		c.rgb += tex.a * (1.-c.rgb) * energy / (1.+energy*1.8);
		if (leaf_bounds.z>0.) {
			float face = smoothstep(face_range.x-.04,face_range.x,f.y)*(1.-smoothstep(face_range.y,face_range.y+.06,f.y));
			vec3 mul=vec3(1.)-canopy(world_pos)*vec3(.155,.18,.205);
			c.rgb *= mix(mul,max(mul,vec3(face_floor)),face);
		}
	} else if (rim_strength > 0.001 || fill_strength > 0.001) {
		float neighbor = texture(TEXTURE, UV + vec2(rim_dir * rim_width_px, 0.0) * TEXTURE_PIXEL_SIZE).a;
		float edge = clamp(tex.a - neighbor, 0.0, 1.0);
		c.rgb += rim_color.rgb * edge * rim_strength * tex.a;
		c.rgb = mix(c.rgb, c.rgb * rim_color.rgb * 1.15, fill_strength * tex.a);
	}
	COLOR = c;
}

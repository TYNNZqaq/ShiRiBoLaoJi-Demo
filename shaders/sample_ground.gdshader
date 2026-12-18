shader_type canvas_item;
render_mode blend_add;
uniform sampler2D base_map : source_color, filter_linear, repeat_disable;
uniform vec3 tint;
uniform vec2 guard;
uniform float power;
uniform vec2 bounds;
uniform float slant;
uniform bool wet;
varying vec2 world_pos;
void vertex(){world_pos=(MODEL_MATRIX*vec4(VERTEX,0.,1.)).xy;}
void fragment(){
	vec2 p = UV*2.-1.;
	float wall = smoothstep(bounds.x,bounds.x+18.,world_pos.x)*(1.-smoothstep(bounds.y-18.,bounds.y,world_pos.x));
	// Broad wet scatter, with a narrower back edge behind dry thresholds.
	float spread = wet ? 1. : .84+.19*p.y;
	vec2 q = vec2((p.x-slant*p.y)/spread,p.y*(wet ? 1. : 1.07-.16*p.y));
	vec2 edge = 1.-smoothstep(vec2(.61),vec2(.98),abs(p));
	float aperture = exp(-3.35*dot(q,q))*edge.x*edge.y;
	float luma = dot(texture(base_map,world_pos/vec2(3024.,1296.)).rgb,vec3(.299,.587,.114));
	float headroom = 1.-smoothstep(guard.x,guard.y,luma);
	COLOR=vec4(wet ? tint*vec3(.88,.54,.44) : tint,power*aperture*wall*headroom);
}

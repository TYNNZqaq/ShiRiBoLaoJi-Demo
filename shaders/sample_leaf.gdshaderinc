uniform sampler2D leaf_mask : filter_linear, repeat_disable;
uniform vec4 leaf_bounds;
uniform float leaf_time;
uniform float face_floor = 0.84;
float canopy(vec2 pos){
	vec2 q=(pos-leaf_bounds.xy)/max(leaf_bounds.zw,vec2(1.));
	vec2 border=smoothstep(vec2(0.),vec2(.055),min(q,1.-q));
	q+=vec2(sin(leaf_time*.6+q.y*9.),cos(leaf_time*.48+q.x*7.))*.006;
	vec4 texel=texture(leaf_mask,q);
	return texel.r*texel.a*border.x*border.y;
}

shader_type canvas_item;
render_mode blend_add,unshaded;
void fragment(){
	vec2 e=min(UV,1.-UV);
	COLOR=vec4(1.,.64,.29,.065*smoothstep(0.,.26,min(e.x,e.y)));
}

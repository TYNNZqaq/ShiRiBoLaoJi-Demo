shader_type canvas_item;
render_mode blend_add,unshaded;
uniform float night;
uniform float clock;
uniform float calm;
uniform float power;
uniform float inheritance;
uniform vec4 warm : source_color;
uniform vec2 lamp;
uniform vec4 ray;
void fragment(){
	vec2 p=UV*vec2(3024.,1296.);
	float h=clamp((p.y-ray.y)/(ray.w-ray.y),0.,1.);
	float dx=(p.x-mix(ray.x,ray.z,h)+sin(clock*.48)*6.)/(140.+175.*h);
	float sun=exp(-dx*dx)*smoothstep(0.,.15,h)*(1.-smoothstep(.35,1.,h));
	vec2 d=p-lamp;
	float light=exp(-dot(d,d)/24000.)+.75*exp(-dot(d,d)/880.);
	light*=1.-inheritance*.14*(1.-calm)*sin(clock*1.3);
	COLOR=vec4(power*mix(vec3(1.,.72,.41)*sun*.098,warm.rgb*light*.22,night),1.);
}

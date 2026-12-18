shader_type canvas_item;
render_mode unshaded, blend_disabled;
uniform sampler2D scene : hint_screen_texture,filter_linear,repeat_disable;
uniform vec4 safe_rect;
uniform vec4 ray_a;
uniform vec4 ray_b;
uniform vec2 guard;
uniform int taps = 8;
uniform float clock;
uniform float wall = -1.;
uniform float gain = 1.;
varying vec2 wp;
void vertex(){wp=(MODEL_MATRIX*vec4(VERTEX,0.,1.)).xy;}
vec3 shaft(vec4 ray,vec2 pixel_scale,vec2 suv,float jitter){
	vec2 path=ray.zw-ray.xy;
	if(path.y<=0. || (wall>0. && (ray.x<wall)!=(wp.x<wall))) return vec3(0.);
	float h=clamp((wp.y-ray.y)/path.y,0.,1.);
	float dist=wp.x-ray.x-h*path.x+sin(clock*.64+wp.y*.006)*4.;
	float fade=(1.-smoothstep(85.,285.+80.*h,abs(dist)))*smoothstep(0.,.14,h)*(1.-smoothstep(.48,1.,h));
	float total=0.;
	if (fade>0.){
		for(int i=0;i<12;i++){
			if(i>=taps) break;
			vec2 q=suv-path*pixel_scale*h*((float(i)+jitter)/float(taps));
			vec2 border=min(q-safe_rect.xy,safe_rect.zw-q);
			float inside=smoothstep(0.,.025,min(border.x,border.y));
			vec3 c=textureLod(scene,clamp(q,safe_rect.xy,safe_rect.zw),0.).rgb;
			total+=smoothstep(.22,.86,dot(c,vec3(.299,.587,.114)))*inside;
		}
	}
	return vec3(1.,.68,.32)*(.245*fade*(.075+.925*total/float(taps)));
}
void fragment(){
	vec2 scale=SCREEN_PIXEL_SIZE/vec2(abs(dFdx(wp.x)),abs(dFdy(wp.y)));
	vec3 base=textureLod(scene,SCREEN_UV,0.).rgb;
	float noise=fract(52.982*fract(dot(floor(FRAGCOORD.xy),vec2(.06711056,.00583715))));
	vec3 delta=gain*(shaft(ray_a,scale,SCREEN_UV,noise)+shaft(ray_b,scale,SCREEN_UV,noise));
	vec3 result=base;
	if(max(delta.r,max(delta.g,delta.b))>.0001){
		delta*=1.-smoothstep(guard.x,guard.y,dot(base,vec3(.299,.587,.114)));
		result=pow(clamp(pow(base,vec3(2.2))+delta/(1.+delta*1.85),0.,1.),vec3(1./2.2));
	}
	COLOR=vec4(result,1.);
}

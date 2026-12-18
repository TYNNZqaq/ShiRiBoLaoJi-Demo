uniform sampler2D ripple_texture : filter_linear, repeat_disable;
uniform bool use_ripple_texture;
uniform vec4 band0;
uniform vec4 band1;
uniform vec3 lamp0;
uniform vec3 lamp1;
uniform float clock;
uniform vec2 water_size;
varying vec2 wp;
void vertex(){wp=(MODEL_MATRIX*vec4(VERTEX,0.,1.)).xy;}
float reflection(vec4 band,float x,float y){
	float dx=abs(x-band.x)/max(1.,band.y*.5);
	return band.w*(1.-smoothstep(0.,1.,dx))*(1.-smoothstep(.55,1.,y/max(band.z,1.)));
}
#ifdef MIRROR
uniform sampler2D scene : hint_screen_texture,filter_linear,repeat_disable;
uniform vec4 safe_rect;
uniform int taps=3;
uniform float mirror_depth;
uniform float mirror_lift;
uniform sampler2D facade : source_color,filter_linear,repeat_disable;
uniform vec2 window_band;
#endif
void fragment(){
	vec2 cell=UV*9.;
	vec2 p=fract(cell)-.5;
	float age=fract(clock*.4+fract(sin(dot(floor(cell),vec2(127.1,311.7)))*43758.5453));
	vec2 q=p/max(age,.05)+.5;
	float ripple=(use_ripple_texture?texture(ripple_texture,q).a:1.-smoothstep(.0,.05,abs(length(p)-age*.5)))*(1.-age);
	float wave=sin(wp.y*1.34+clock*2.+wp.x*.019)*.56+sin(wp.y*.46-clock*1.7)*.44;
	float offset=wave*12.+ripple*14.;
	vec3 surface=vec3(.107,.185,.224);
	#ifdef MIRROR
	vec2 scale=SCREEN_PIXEL_SIZE/vec2(abs(dFdx(wp.x)),abs(dFdy(wp.y)));
	vec2 uv=SCREEN_UV+vec2(offset,-mirror_lift-UV.y*(water_size.y+mirror_depth))*scale;
	vec3 mirror=vec3(0.);
	for(int i=0;i<5;i++){
		if(i>=taps) break;
		vec2 s=uv+vec2(0.,(float(i)-float(taps-1)*.5)*2.)*scale;
		vec2 margin=min(s-safe_rect.xy,safe_rect.zw-s);
		float fade=smoothstep(0.,.015,min(margin.x,margin.y));
		mirror+=mix(surface,textureLod(scene,clamp(s,safe_rect.xy,safe_rect.zw),0.).rgb,fade);
	}
	// Keep the nearby rail bed in perspective. Distant windows come from
	// the existing facade map, independent of the screen-copy rectangle.
	vec2 window_uv=vec2(wp.x+offset*1.65,mix(window_band.x,window_band.y,UV.y)+wave*8.)/vec2(3024.,1296.);
	vec3 far_light=texture(facade,window_uv).rgb;
	float glint=smoothstep(.22,.74,far_light.r)*(.66+.43*wave);
	surface=mix(surface,mirror/float(taps),.54)+far_light*glint;
	#endif
	vec2 local=UV*water_size;
	vec3 glow=lamp0*reflection(band0,wp.x+offset,local.y)+lamp1*reflection(band1,wp.x+offset,local.y);
	vec2 edge=smoothstep(vec2(0.),vec2(.06,.13),min(UV,1.-UV));
	float wet=texture(TEXTURE,UV).a;
	float mask=mix(wet,sqrt(wet),.72)*edge.x*edge.y;
	COLOR=vec4(surface+glow*(1.24+.86*wave+.86*smoothstep(.36,.9,wave+ripple))+ripple*.54,mask*clamp(.74+ripple,0.,1.));
}

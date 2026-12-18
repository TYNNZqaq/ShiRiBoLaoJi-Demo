shader_type canvas_item;
render_mode unshaded, blend_add;
uniform float clock;
uniform float calm;
uniform int mode; // dust, fluff, moth, gnat, rain, glint
uniform vec4 beam;
uniform vec4 bounds;
uniform vec3 tint;
uniform float gain;
uniform float salt;
uniform float radius;
varying vec2 origin;
varying float strength;
varying vec2 wp;
varying float flap;
float hash1(float k){return fract(sin(k*47.51)*17341.415);}
void vertex(){
	float n=float(INSTANCE_ID)+salt;
	float a=hash1(n), b=hash1(n+97.), c=hash1(n+303.);
	float t=clock;
	float phase=a*6.283185;
	vec2 center=MODEL_MATRIX[3].xy;
	origin=center;
	vec2 d=vec2(0.);
	vec2 size=vec2(1.);
	float angle=0.;
	strength=1.;
	flap=0.;
	if(mode<=1){
		float u=fract(b+t*(.012+.014*c));
		d=vec2((a-.5)*radius*1.85+sin(t*.52+phase+b)*22.,(1.-u)*510.-105.);
		if(beam.w>0.){
			d=mix(beam.xy,beam.zw,1.-u)-center+vec2(d.x,0.);
		}
		strength=smoothstep(0.,.12,min(u,1.-u));
		angle=sin(t*.7+phase)*.78;
		size=mode==0 ? vec2(4.5+5.*c) : vec2(8.+7.*c,4.+3.*c);
	}else if(mode<=3){
		float f=t*(.78+c*.73)+phase;
		d=vec2(cos(f)*(42.+72.*b),sin(f*1.42)*(28.+45.*c)-20.);
		d+=vec2(sin(t*3.+a),cos(t*4.+b))*mix(5.,1.,calm);
		angle=sin(f)*.64;
		size=vec2(mode==2 ? 13.+4.*a : 4.6);
		flap=step(0.,sin(t*29.+phase))*(1.-step(.5,calm));
	}else if(mode==4){
		float u=fract(b+t*(1.65+.48*c));
		d=vec2((a-.5)*360.-u*119.68,u*480.);
		size=vec2(3.8+2.*c,24.+36.*b);
		angle=radians(14.);
		float x=d.x/(46.+u*109.);
		strength=1.18*exp(-x*x*1.6)*smoothstep(0.,.11,u)*(1.-smoothstep(.6,1.,u));
	}else{
		float age=fract(b+t*(.77+c*.43));
		float cycle=floor(b+t*(.77+c*.43));
		d=vec2((hash1(n+cycle)-.5)*radius, (a-.5)*104.-sin(age*3.14)*4.);
		size=c<.38 ? vec2(6.) : vec2(mix(6.,22.,c),4.+2.*a);
		strength=smoothstep(0.,.09,age)*(1.-smoothstep(.09,.62,age));
	}
	float co=cos(angle),si=sin(angle);
	VERTEX=d+mat2(vec2(co,si),vec2(-si,co))*((UV-.5)*size);
	wp=center+VERTEX;
}
void fragment(){
	vec2 edge=min(wp-bounds.xy,bounds.zw-wp);
	float light=smoothstep(0.,18.,min(edge.x,edge.y));
	if(mode<=1){
		vec2 source=origin;
		if(beam.w>0.){
			float h=clamp((wp.y-beam.y)/(beam.w-beam.y),0.,1.);
			float dx=wp.x-mix(beam.x,beam.z,h);
			light*=1.-smoothstep(65.,160.+185.*h,abs(dx));
		}else{
			vec2 rel=(wp-source)/vec2(radius*.84,386.);
			light*=1.-smoothstep(.26,1.,length(rel));
		}
	}
	vec2 q=UV;
	if(mode==2){
		vec2 inset=.5*TEXTURE_PIXEL_SIZE;
		q=mix(vec2(.5*flap,0.)+inset,vec2(.5*flap+.5,1.)-inset,q);
	}
	float mask=texture(TEXTURE,q).a;
	COLOR=vec4(tint,clamp(mask*strength*gain*light,0.,1.));
}

shader_type canvas_item;
render_mode unshaded;
uniform bool indoor;
uniform float flash;
uniform vec4 panes[16];
uniform int pane_count;
uniform bool entry_edge;
float inside_edge(vec2 p,vec2 a,vec2 b){
	vec2 d=normalize(b-a);
	return dot(p-a,vec2(-d.y,d.x));
}
float aperture(vec2 p,vec4 ab,vec4 cd){
	vec2 a=ab.xy,b=ab.zw,c=cd.xy,d=cd.zw;
	float e=min(min(inside_edge(p,a,b),inside_edge(p,b,c)),min(inside_edge(p,c,d),inside_edge(p,d,a)));
	float h=clamp((p.y-a.y)/max(1.,d.y-a.y),0.,1.);
	float fade=1.-smoothstep(.06,1.,h);
	if(entry_edge) return .42*smoothstep(0.,70.,e)*fade;
	return smoothstep(0.,min(26.,length(b-a)*.47),e)*(.18+.82*fade);
}

void fragment(){
	vec2 p=UV*vec2(3024.,1296.);
	float mask=1.-smoothstep(.06,.58,UV.y);
	mask*=.66+.34*exp(-pow(abs(UV.x-.43)*4.,2.));
	if(indoor){
		mask=0.;
		for(int i=0;i<pane_count;i++){
			mask=max(mask,aperture(p,panes[i*2],panes[i*2+1]));
		}
	}
	float v=indoor ? 0. : .045*smoothstep(.57,1.29,length(UV*2.-1.));
	float a=(flash+(indoor ? .028 : 0.))*mask;
	COLOR=vec4(mix(vec3(.018,.024,.039),vec3(.73,.84,1.),a/max(.0001,a+v)),max(a,v));
}

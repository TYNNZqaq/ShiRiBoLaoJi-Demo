shader_type canvas_item;
render_mode blend_add;
uniform vec4 glow_color : source_color = vec4(1.0, 0.78, 0.48, 1.0);
uniform float base_intensity = 0.5;
uniform float flicker_amount = 0.06;
uniform float flicker_hz = 9.0;
uniform float dropout = 0.0;
uniform float blink_hz = 0.0;           // >0 时为道口信号灯交替闪烁
uniform float blink_floor : hint_range(0.0, 1.0) = 0.22;
uniform float downward_bias : hint_range(0.0, 1.0) = 0.0;
uniform vec4 clip_uv_bounds = vec4(0.0, 0.0, 1.0, 1.0);
uniform float seed = 0.0;
uniform float live_factor = -1.0;
uniform sampler2D night_map : source_color,filter_linear,repeat_disable;
uniform float streak_max = .22;
uniform bool cooler;
uniform bool tube;
uniform bool mercury;
uniform float span;
uniform vec2 wall_bounds;
varying vec2 world_uv;
void vertex(){world_uv=(MODEL_MATRIX*vec4(VERTEX,0.,1.)).xy/vec2(3024.,1296.);}
float h(float n) { return fract(sin(n) * 43758.5453); }
void fragment() {
	float a = texture(TEXTURE, UV).a;
	float slow = 0.5 + 0.5 * sin(TIME * 1.3 + seed);
	float fast = h(floor(TIME * flicker_hz) + seed);
	float drop = step(1.0 - dropout, h(floor(TIME * 3.0) + seed * 7.0));
	float phase = fract(TIME * blink_hz + seed);
	float pulse = smoothstep(0.04, 0.20, phase) * (1.0 - smoothstep(0.52, 0.72, phase));
	float blink = blink_hz > 0.0 ? mix(blink_floor, 1.18, pulse) : 1.0;
	float dir_mask = mix(1.0, smoothstep(0.18, 0.56, UV.y), downward_bias);
	float feather = 0.04;
	float clip_mask = smoothstep(clip_uv_bounds.x - feather, clip_uv_bounds.x, UV.x)
		* (1.0 - smoothstep(clip_uv_bounds.z, clip_uv_bounds.z + feather, UV.x))
		* smoothstep(clip_uv_bounds.y - feather, clip_uv_bounds.y, UV.y)
		* (1.0 - smoothstep(clip_uv_bounds.w, clip_uv_bounds.w + feather, UV.y));
	float k = base_intensity * (1.0 - flicker_amount * (slow * 0.5 + fast * 0.5)) * (1.0 - drop * 0.6) * blink * dir_mask * clip_mask;
	COLOR = vec4(glow_color.rgb, a * k);
	if (live_factor >= 0.0) {
		vec2 p = UV-0.5;
		float r2 = dot(p,p);
		float edge = 1.-smoothstep(.35,.49,sqrt(r2));
		float hot = .87*exp(-r2*1180.);
		float inner = .53*exp(-r2*92.);
		float mist = .86*a + .25*exp(-r2*15.);
		float width = .047+.52*max(p.y,0.);
		float cone = exp(-1.6*p.x*p.x/(width*width))*smoothstep(0.,.075,p.y)*(1.-smoothstep(.12,.49,p.y));
		float streak = streak_max*exp(-abs(p.y)*54.)*(1.-smoothstep(.015,.47,abs(p.x)));
		float profile = blink_hz>0. ? hot+inner+1.23*mist+streak : hot+inner+mist*(.68+.32*dir_mask)+.36*cone;
		float wx=world_uv.x*3024.;
		if(wx<wall_bounds.x || wx>=wall_bounds.y) discard;
		if(mercury){
			float dx=p.x-.29*p.y;
			float w=.065+max(0.,p.y)*.78;
			profile=hot+inner+.05*mist+.28*exp(-dx*dx/(w*w))*smoothstep(0.,.08,p.y);
		}
		if(tube){
			if(any(lessThan(UV,clip_uv_bounds.xy)) || any(greaterThan(UV,clip_uv_bounds.zw))) discard;
			vec2 d=p*span;
			float dist=length(vec2(max(abs(d.x)-span*.31,0.),d.y));
			float core=1.-smoothstep(12.,18.,dist);
			float curtain=(1.-smoothstep(.21,.49,abs(p.x)))*smoothstep(0.,.06,p.y)*(1.-smoothstep(.08,.49,p.y));
			profile=.56*core+.31*exp(-dist*.035)+.28*curtain;
		}
		if(cooler) profile = .74*a+.11*exp(-r2*22.);
		vec3 base = texture(night_map,world_uv).rgb;
		float guard = smoothstep(.58,.90,dot(base,vec3(.299,.587,.114)));
		float room = 1.-guard*(1.-.85*exp(-r2*165.));
		float energy = base_intensity*live_factor*clip_mask*edge*profile;
		float strength = room*energy/(1.+.55*energy);
		float peak = max(base.r,max(base.g,base.b));
		float limit = max(.975-peak,0.)/max(.0001,max(glow_color.r,max(glow_color.g,glow_color.b)));
		float gain = min(limit,strength*min(1.,(1.-peak)*1.85));
		COLOR = vec4(glow_color.rgb*gain,1.);
	}
}

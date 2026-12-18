shader_type canvas_item;
uniform float screen_active = 0.0;
uniform float light_clock = -1.0;
uniform float pulse_weight = 1.0;
void fragment() {
	if (screen_active > 0.5) {
		float screen = 1.0-smoothstep(0.36,0.46,max(abs(UV.x-0.44),abs(UV.y-0.48)));
		float t=light_clock<0.?TIME:light_clock;
		float pulse = 0.08+0.04*pulse_weight*sin(t*7.3)*cos(t*19.1)+0.012*sin(UV.y*320.0);
		COLOR.rgb += vec3(0.48,0.72,0.96)*pulse*screen*smoothstep(0.06,0.32,COLOR.g);
	}
}

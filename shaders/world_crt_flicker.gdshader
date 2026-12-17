shader_type canvas_item;
uniform float screen_active = 0.0;
void fragment() {
	if (screen_active > 0.5) {
		float screen = 1.0-smoothstep(0.36,0.46,max(abs(UV.x-0.44),abs(UV.y-0.48)));
		float pulse = 0.08+0.04*sin(TIME*7.3)*cos(TIME*19.1)+0.012*sin(UV.y*320.0);
		COLOR.rgb += vec3(0.48,0.72,0.96)*pulse*screen*smoothstep(0.06,0.32,COLOR.g);
	}
}

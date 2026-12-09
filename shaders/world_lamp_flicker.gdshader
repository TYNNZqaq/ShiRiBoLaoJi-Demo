shader_type canvas_item;
render_mode blend_add;
uniform vec4 glow_color : source_color = vec4(1.0, 0.78, 0.48, 1.0);
uniform float base_intensity = 0.5;
uniform float flicker_amount = 0.06;
uniform float flicker_hz = 9.0;
uniform float dropout = 0.0;
uniform float blink_hz = 0.0;           // >0 时为道口信号灯交替闪烁
uniform float seed = 0.0;
float h(float n) { return fract(sin(n) * 43758.5453); }
void fragment() {
	float a = texture(TEXTURE, UV).a;
	float slow = 0.5 + 0.5 * sin(TIME * 1.3 + seed);
	float fast = h(floor(TIME * flicker_hz) + seed);
	float drop = step(1.0 - dropout, h(floor(TIME * 3.0) + seed * 7.0));
	float blink = blink_hz > 0.0 ? step(0.5, fract(TIME * blink_hz + seed)) : 1.0;
	float k = base_intensity * (1.0 - flicker_amount * (slow * 0.5 + fast * 0.5)) * (1.0 - drop * 0.6) * blink;
	COLOR = vec4(glow_color.rgb, a * k);
}

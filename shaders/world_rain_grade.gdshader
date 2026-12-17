shader_type canvas_item;
uniform sampler2D scene : hint_screen_texture, repeat_disable, filter_nearest;
uniform float desaturation = 0.0;

void fragment() {
	vec3 light = textureLod(scene, SCREEN_UV, 0.0).rgb;
	float grey = dot(light, vec3(0.299, 0.587, 0.114));
	vec3 muted = mix(light, vec3(grey), desaturation);
	COLOR = vec4(mix(muted, COLOR.rgb, COLOR.a * 0.55), 1.0);
}

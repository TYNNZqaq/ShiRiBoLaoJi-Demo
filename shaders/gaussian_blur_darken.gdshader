shader_type canvas_item;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float blur_amount : hint_range(0.0, 5.0) = 2.6;
uniform float dim_amount : hint_range(0.0, 0.9) = 0.52;

void fragment() {
    vec4 blurred = textureLod(screen_texture, SCREEN_UV, blur_amount);
    COLOR = vec4(mix(blurred.rgb, vec3(0.08, 0.06, 0.05), dim_amount), 1.0);
}

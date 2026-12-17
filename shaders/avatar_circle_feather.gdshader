shader_type canvas_item;
uniform float feather : hint_range(0.0, 0.2) = 0.03;
uniform float sepia_vignette : hint_range(0.0, 1.0) = 0.0;

void fragment() {
    vec4 base = texture(TEXTURE, UV);
    float d = distance(UV, vec2(0.5));
    float edge = 1.0 - smoothstep(0.5 - feather, 0.5, d);
    vec3 sepia = vec3(dot(base.rgb, vec3(0.393, 0.769, 0.189)), dot(base.rgb, vec3(0.349, 0.686, 0.168)), dot(base.rgb, vec3(0.272, 0.534, 0.131)));
    vec3 col = mix(base.rgb, mix(base.rgb, sepia, 0.35), sepia_vignette);
    col *= 1.0 - sepia_vignette * 0.25 * smoothstep(0.25, 0.5, d);
    vec3 paper = vec3(0.84,0.77,0.65)*mix(1.0,0.86,smoothstep(0.15,0.5,d));
    COLOR = vec4(mix(paper,col,base.a),edge);
}

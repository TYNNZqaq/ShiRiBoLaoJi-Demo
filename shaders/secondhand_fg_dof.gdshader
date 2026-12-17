shader_type canvas_item;

uniform float blur_px : hint_range(0.0, 5.0) = 0.0;
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec2 d = TEXTURE_PIXEL_SIZE * blur_px;
	// Accumulate premultiplied samples so transparent edges keep their colour.
	vec4 sum = vec4(0.0);
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec4 tap = texture(TEXTURE, UV + vec2(float(x), float(y)) * d);
			float weight = (x == 0 ? 2.0 : 1.0) * (y == 0 ? 2.0 : 1.0);
			sum += vec4(tap.rgb * tap.a, tap.a) * weight;
		}
	}
	COLOR = tint * vec4(sum.rgb / max(sum.a, 0.00001), sum.a / 16.0);
}

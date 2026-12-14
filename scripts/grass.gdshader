shader_type canvas_item;
// Wind gusts rolling over grass: brighten green pixels in moving bands.
varying vec2 wp;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float green = smoothstep(0.02, 0.1, c.g - max(c.r, c.b));
	float w = sin(wp.x * 0.012 + wp.y * 0.03 - TIME * 1.2) * 0.5 + 0.5;
	float w2 = sin(wp.x * 0.031 - wp.y * 0.017 - TIME * 0.7 + 1.3) * 0.5 + 0.5;
	float g = pow(w, 4.0) * 0.6 + pow(w2, 6.0) * 0.4;
	c.rgb *= 1.0 + green * (g * 0.16 - 0.04);
	c.rgb += green * g * vec3(0.02, 0.035, 0.0);
	COLOR = c * COLOR;
}

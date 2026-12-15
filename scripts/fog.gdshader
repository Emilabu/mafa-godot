shader_type canvas_item;
render_mode unshaded;
// World-anchored drifting fog / mist banks.
uniform vec4 fog_col : source_color = vec4(0.6, 0.65, 0.7, 1.0);
uniform float density = 0.1;
varying vec2 wp;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 3; i++) {
		v += a * noise(p);
		p = p * 2.03 + vec2(1.7, 9.2);
		a *= 0.5;
	}
	return v;
}
void fragment() {
	vec2 p = wp * vec2(0.0035, 0.007);
	float n = fbm(p + vec2(TIME * 0.035, TIME * 0.012));
	float n2 = fbm(p * 1.7 - vec2(TIME * 0.02, -TIME * 0.016));
	float f = smoothstep(0.32, 0.82, n * 0.62 + n2 * 0.48);
	COLOR = vec4(fog_col.rgb, f * density);
}

shader_type canvas_item;
render_mode blend_add;
// Animated caustics and glints on water tiles.
varying vec2 wp;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}
void fragment() {
	vec2 p = wp * vec2(0.05, 0.1);
	float w = sin(p.x * 1.3 + TIME * 1.1) + sin(p.y * 1.7 - TIME * 0.9) + sin((p.x + p.y) * 0.9 + TIME * 0.7) + sin((p.x - p.y) * 2.1 - TIME * 1.6) * 0.5;
	float c = pow(max(0.0, w / 3.5), 5.0);
	float g = step(0.985, fract(sin(dot(floor(wp / 3.0), vec2(12.9898, 78.233))) * 43758.5453 + TIME * 0.15));
	COLOR = vec4(vec3(0.45, 0.72, 0.95) * (0.05 + c * 0.55) + vec3(g * 0.5), 1.0) * COLOR.a;
}

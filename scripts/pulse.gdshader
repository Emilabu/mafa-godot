shader_type canvas_item;
render_mode blend_add, unshaded;
// Crystal glow that breathes on the GPU, so the CPU never has to redraw it.
varying float ph;
void vertex() {
	vec2 wp = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	ph = wp.x * 0.05;
}
void fragment() {
	vec4 c = texture(TEXTURE, UV) * COLOR;
	c.a *= 0.83 + 0.36 * sin(TIME * 3.3 + ph);
	COLOR = c;
}

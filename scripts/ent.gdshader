shader_type canvas_item;
// Shared by every monster, pet, NPC and tall tile so the renderer can batch them.
// A hit flash is signalled through the draw alpha: 0.9 exactly means "flash towards white".
// The player uses its own copy with tinted = true to colour its armour (black/white render pair).
uniform sampler2D wtex : filter_linear;
uniform bool tinted = false;
uniform vec4 tint : source_color = vec4(1.0);
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	if (tinted) {
		vec4 w = texture(wtex, UV);
		c.rgb = c.rgb + tint.rgb * (w.rgb - c.rgb);
	}
	float a = COLOR.a;
	if (abs(a - 0.9) < 0.006) {
		c.rgb = mix(c.rgb, vec3(1.0), 0.55);
		a = 1.0;
	}
	COLOR = vec4(c.rgb * COLOR.rgb, c.a * a);
}

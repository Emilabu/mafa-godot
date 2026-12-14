shader_type canvas_item;
// Entity sprites: optional armour tint (black/white render pair) and hit flash.
uniform sampler2D wtex : filter_linear;
uniform bool tinted = false;
uniform vec4 tint : source_color = vec4(1.0);
uniform float flash = 0.0;
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	if (tinted) {
		vec4 w = texture(wtex, UV);
		c.rgb = c.rgb + tint.rgb * (w.rgb - c.rgb);
	}
	c.rgb = mix(c.rgb, vec3(1.0), flash);
	COLOR = c * COLOR;
}

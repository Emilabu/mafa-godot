shader_type canvas_item;
// Full-screen post-process: bloom, colour grading and vignette.
uniform sampler2D scr : hint_screen_texture, filter_linear_mipmap;
uniform float bloom = 0.5;
uniform float sat = 1.12;
uniform float contrast = 1.06;
uniform float vig = 0.6;
uniform float hq = 1.0;

vec3 bright(vec2 uv, float lod, float thr) {
	return max(textureLod(scr, uv, lod).rgb - thr, vec3(0.0));
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec3 c = textureLod(scr, uv, 0.0).rgb;
	if (hq > 0.5) {
		vec2 px = SCREEN_PIXEL_SIZE;
		vec3 b = vec3(0.0);
		// 12-tap disc at two radii, read from blurred mips where available
		for (int i = 0; i < 6; i++) {
			float a = float(i) * 1.0472 + 0.3;
			vec2 d = vec2(cos(a), sin(a));
			b += bright(uv + d * px * 7.0, 2.0, 0.64) * 0.8;
			b += bright(uv + d * px * 18.0, 3.5, 0.58) * 0.6;
		}
		b /= 6.0;
		c += b * bloom;
		float l = dot(c, vec3(0.299, 0.587, 0.114));
		c = mix(vec3(l), c, sat);
		c = (c - 0.5) * contrast + 0.5;
		c += vec3(0.025, 0.012, -0.012) * smoothstep(0.45, 1.0, l) + vec3(-0.012, 0.0, 0.03) * (1.0 - smoothstep(0.0, 0.35, l));
	}
	float d = distance(uv, vec2(0.5, 0.48));
	c *= 1.0 - vig * smoothstep(0.42, 0.95, d * 1.2);
	COLOR = vec4(max(c, vec3(0.0)), 1.0);
}

shader_type canvas_item;
// Full-screen post-process: bloom, colour grading and vignette.
uniform sampler2D scr : hint_screen_texture, filter_linear_mipmap;
uniform float bloom = 0.5;
uniform float sat = 1.12;
uniform float contrast = 1.06;
uniform float vig = 0.6;
uniform float hq = 1.0;
uniform float rays = 0.0;
uniform float rain = 0.0;
uniform float flash = 0.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

float rain_layer(vec2 p, float sc, float sp) {
	vec2 q = vec2(p.x * sc + p.y * sc * 0.22, p.y * sc * 0.09 + TIME * sp);
	vec2 id = floor(q);
	vec2 f = fract(q);
	float r = hash(id);
	float on = step(0.45, hash(id + 3.1));
	float x = abs(f.x - (r * 0.8 + 0.1));
	return on * smoothstep(0.045, 0.0, x) * smoothstep(0.0, 0.25, f.y) * smoothstep(1.0, 0.55, f.y);
}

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
	if (rays > 0.001) {
		float u = uv.x * 0.85 + uv.y * 0.55;
		float b = sin(u * 19.0 + sin(u * 6.0 + TIME * 0.21) * 2.2 + TIME * 0.12) * 0.5 + 0.5;
		float b2 = sin(u * 41.0 - TIME * 0.17 + 1.7) * 0.5 + 0.5;
		float sh = pow(b, 6.0) * 0.7 + pow(b2, 10.0) * 0.4;
		c += vec3(1.0, 0.9, 0.65) * sh * rays * (1.0 - uv.y * 0.75) * 0.22;
	}
	if (rain > 0.001) {
		vec2 sp = SCREEN_UV / SCREEN_PIXEL_SIZE / 900.0;
		float r = rain_layer(sp, 55.0, 2.6) + rain_layer(sp + 0.37, 90.0, 3.4) * 0.7;
		c = mix(c, vec3(0.78, 0.84, 0.95), clamp(r, 0.0, 1.0) * 0.38 * rain);
		c *= 1.0 - 0.12 * rain;
	}
	c += vec3(0.75, 0.82, 1.0) * flash;
	float d = distance(uv, vec2(0.5, 0.48));
	c *= 1.0 - vig * smoothstep(0.42, 0.95, d * 1.2);
	COLOR = vec4(max(c, vec3(0.0)), 1.0);
}

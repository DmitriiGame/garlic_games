shader_type canvas_item;

// Помехи в пространстве экрана. GL Compatibility (веб и телефон):
// без циклов, без mipmaps и без отдельного вьюпорта.
// В покое один сэмпл screen texture, три — только пока включён RGB-сдвиг.

uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear;

uniform float line_amt = 0.0;
uniform float rgb_amt = 0.0;
uniform float grain_amt = 0.0;
uniform float scan_amt = 0.0;
uniform float roll_amt = 0.0;
uniform float block_amt = 0.0;
uniform float dim_amt = 0.0;
uniform float burst_seed = 1.0;
uniform float burst_t = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 345.45));
	p += dot(p, p + 34.345);
	return fract(p.x * p.y);
}

void fragment() {
	vec2 px = max(SCREEN_PIXEL_SIZE, vec2(0.0001));
	vec2 uv = SCREEN_UV;
	float seed = max(burst_seed, 0.001);
	vec2 edge = vec2(1.0) - px;

	float bands = mix(8.0, 24.0, fract(seed * 0.173));
	float band = floor(uv.y * bands + fract(seed) * 5.0);
	float gate = step(0.42, hash21(vec2(band, floor(seed))));
	float dir = hash21(vec2(band, seed + 2.7)) - 0.5;
	uv.x += dir * gate * line_amt * 0.11;

	float held = (fract(seed * 0.37) - 0.5) * roll_amt * 0.02;
	float drift = (burst_t - 0.4) * roll_amt * 0.01;
	uv.y += held + drift;

	float tick = floor(TIME * 24.0);
	float jx = (hash21(vec2(tick, seed)) - 0.5) * roll_amt * 14.0;
	float jy = (hash21(vec2(tick, seed + 5.0)) - 0.5) * roll_amt * 10.0;
	uv.x += round(jx) * px.x;
	uv.y += round(jy) * px.y;
	uv = clamp(uv, px, edge);

	vec3 col;
	if (rgb_amt > 0.001) {
		vec2 off = vec2(rgb_amt * 8.0, rgb_amt * 1.5) * px;
		col.r = texture(screen_tex, clamp(uv + off, px, edge)).r;
		col.g = texture(screen_tex, uv).g;
		col.b = texture(screen_tex, clamp(uv - off, px, edge)).b;
	} else {
		col = texture(screen_tex, uv).rgb;
	}

	float n = hash21(FRAGCOORD.xy + vec2(seed, floor(TIME * 30.0)));
	col += (n - 0.5) * grain_amt * 0.28;

	float scan = step(0.5, fract(FRAGCOORD.y * 0.5));
	col *= 1.0 - scan_amt * 0.2 * scan;

	float cell = mix(18.0, 42.0, fract(seed * 1.91));
	vec2 id = floor(FRAGCOORD.xy / cell);
	float snow_a = hash21(id + vec2(floor(seed), 4.0));
	float snow_b = hash21(id + vec2(floor(seed) + 8.0, 1.0));
	vec3 snow = vec3(snow_a, snow_a * 0.8, snow_b * 0.66) * 0.42;
	col = mix(col, snow, clamp(block_amt, 0.0, 1.0) * 0.9);

	col *= mix(1.0, 0.2, clamp(dim_amt, 0.0, 1.0));

	COLOR = vec4(clamp(col, vec3(0.0), vec3(1.0)), 1.0);
}

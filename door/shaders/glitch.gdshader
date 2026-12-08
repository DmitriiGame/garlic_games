shader_type canvas_item;

// Кинескоп: плавная волна строк, срыв строчной синхронизации, бегущая полоса,
// мягкая хроматика и эхо. GL Compatibility: без циклов и без своего вьюпорта.
// В покое один сэмпл экрана. Эхо и RGB берутся только пока их сила больше нуля.

uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear;

uniform float wave_amt = 0.0;
uniform float sync_amt = 0.0;
uniform float rgb_amt = 0.0;
uniform float ghost_amt = 0.0;
uniform float grain_amt = 0.0;
uniform float scan_amt = 0.0;
uniform float roll_amt = 0.0;
uniform float roll_phase = 0.2;
uniform float hold_amt = 0.0;
uniform float flicker_amt = 0.0;
uniform float snow_amt = 0.0;
uniform float barrel_amt = 0.0;
uniform float bloom_amt = 0.0;
uniform float burst_seed = 1.0;
uniform float burst_t = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 345.45));
	p += dot(p, p + 34.345);
	return fract(p.x * p.y);
}

vec2 tube(vec2 uv, float amount) {
	vec2 q = uv * 2.0 - 1.0;
	float r2 = dot(q, q);
	q *= 1.0 + amount * 0.055 * r2;
	return q * 0.5 + 0.5;
}

void fragment() {
	vec2 px = max(SCREEN_PIXEL_SIZE, vec2(0.0001));
	vec2 edge = vec2(1.0) - px;
	vec2 suv = SCREEN_UV;
	float seed = max(burst_seed, 0.001);
	vec2 uv = tube(suv, barrel_amt);

	uv.y += hold_amt * 0.034;

	float y = uv.y;
	float f1 = mix(5.0, 11.0, fract(seed * 1.17));
	float f2 = mix(14.0, 28.0, fract(seed * 2.41));
	float f3 = mix(36.0, 70.0, fract(seed * 3.73));
	float w = sin(y * f1 * 6.28318 + seed * 1.7) * 0.46;
	w += sin(y * f2 * 6.28318 + seed * 4.1 + burst_t * 2.0) * 0.33;
	w += sin(y * f3 * 6.28318 + TIME * mix(1.4, 3.2, fract(seed * 0.63)) + seed) * 0.1;

	float ypx = FRAGCOORD.y;
	float n0 = hash21(vec2(floor(ypx), seed));
	float n1 = hash21(vec2(floor(ypx) + 1.0, seed));
	float noise = mix(n0, n1, smoothstep(0.0, 1.0, fract(ypx))) - 0.5;
	float bands = mix(2.2, 5.5, fract(seed * 0.53));
	float bf = fract(y * bands + fract(seed * 0.29));
	float env = sin(bf * 3.14159265);
	w += noise * mix(0.35, 1.0, env) * 0.28;
	w *= mix(0.42, 1.0, env);
	uv.x += w * wave_amt * 0.034;

	float tear_y = fract(seed * 0.71);
	float tear_h = mix(0.07, 0.2, fract(seed * 1.63));
	float win_in = smoothstep(tear_y - tear_h, tear_y, y);
	float win_out = 1.0 - smoothstep(tear_y, tear_y + tear_h * 1.35, y);
	float window = win_in * win_out;
	float side = smoothstep(0.0, 1.0, uv.x);
	uv.x += window * sync_amt * (0.012 + side * 0.05);

	uv = clamp(uv, px, edge);

	vec3 col = texture(screen_tex, uv).rgb;

	if (ghost_amt > 0.001) {
		vec2 goff = vec2(ghost_amt * 18.0, ghost_amt * 1.4) * px;
		vec3 echo = texture(screen_tex, clamp(uv - goff, px, edge)).rgb;
		col = mix(col, echo, ghost_amt * 0.48);
	}

	if (rgb_amt > 0.001) {
		float rad = length((suv - 0.5) * vec2(0.8, 1.15));
		float split = rgb_amt * mix(5.0, 11.0, smoothstep(0.12, 0.95, rad));
		vec2 off = vec2(split, split * 0.22) * px;
		float blend = mix(0.45, 0.82, rgb_amt);
		col.r = mix(col.r, texture(screen_tex, clamp(uv + off, px, edge)).r, blend);
		col.b = mix(col.b, texture(screen_tex, clamp(uv - off, px, edge)).b, blend);
	}

	float tick = floor(TIME * 26.0);
	float snow = hash21(FRAGCOORD.xy + vec2(seed, tick));
	float snow_fine = hash21(FRAGCOORD.xy * 1.73 + vec2(tick * 0.37, seed));
	float grain = snow * 0.62 + snow_fine * 0.38;
	col += (grain - 0.5) * grain_amt * 0.2;
	col = mix(col, vec3(grain * 0.72 + 0.04), clamp(snow_amt, 0.0, 1.0) * 0.28);

	float scan = pow(0.5 + 0.5 * sin(FRAGCOORD.y * 1.35), 1.35);
	col *= 1.0 - scan_amt * 0.16 * (1.0 - scan);

	float d = abs(suv.y - roll_phase);
	d = min(d, 1.0 - d);
	float bar = exp(-d * d * 180.0);
	col += bar * roll_amt * 0.72;

	float luma = dot(col, vec3(0.25, 0.6, 0.15));
	float hot = smoothstep(0.5, 0.92, luma);
	float red = smoothstep(0.06, 0.32, col.r - max(col.g, col.b));
	col += col * (hot * 0.16 + red * 0.14) * bloom_amt;

	vec2 vq = suv * 2.0 - 1.0;
	float vig = smoothstep(0.42, 1.2, length(vq * vec2(0.86, 1.12)));
	col *= mix(1.0, 0.8, vig * mix(0.35, 1.0, barrel_amt));

	float dip = mix(0.64, 0.8, fract(seed * 2.17));
	col *= mix(1.0, dip, clamp(flicker_amt, 0.0, 1.0));

	COLOR = vec4(clamp(col, vec3(0.0), vec3(1.0)), 1.0);
}

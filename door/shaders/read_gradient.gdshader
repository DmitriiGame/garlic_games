shader_type canvas_item;

uniform float top_end = 0.24;
uniform float bottom_start = 0.62;
uniform float top_alpha = 0.70;
uniform float bottom_alpha = 0.86;
uniform float left_alpha = 0.0;
uniform float focus = 0.0;

void fragment() {
	float y = UV.y;
	float top = pow(clamp(1.0 - y / max(top_end, 0.001), 0.0, 1.0), 1.3) * top_alpha;
	float start = mix(bottom_start, 0.46, focus);
	float bottom = pow(clamp((y - start) / max(1.0 - start, 0.001), 0.0, 1.0), 1.1) * bottom_alpha;
	float a = max(top, bottom);
	if (left_alpha > 0.001) {
		float left = pow(clamp(1.0 - UV.x / 0.48, 0.0, 1.0), 1.4) * left_alpha;
		a = 1.0 - (1.0 - a) * (1.0 - left);
	}
	COLOR = vec4(0.02, 0.02, 0.024, a);
}

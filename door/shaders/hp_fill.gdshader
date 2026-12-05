shader_type canvas_item;

uniform float ratio = 1.0;
uniform float bar_px = 200.0;
uniform float mask_px = 28.0;
uniform float mask_edge = 0.286;
uniform sampler2D fill_tex : filter_linear, repeat_disable;
uniform sampler2D edge_mask : filter_linear, repeat_disable;

void fragment() {
	vec4 col = texture(fill_tex, UV);
	float width = max(bar_px, 1.0);
	float x = UV.x * width;
	float edge = clamp(ratio, 0.0, 1.0) * width;
	float u = (x - (edge - mask_edge * mask_px)) / max(mask_px, 1.0);
	float a = 1.0;
	if (ratio <= 0.001) {
		a = 0.0;
	} else if (u <= 0.0) {
		a = 1.0;
	} else if (u >= 1.0) {
		a = 0.0;
	} else {
		a = texture(edge_mask, vec2(u, UV.y)).a;
	}
	col.a *= a;
	COLOR = col;
}

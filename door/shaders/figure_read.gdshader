shader_type canvas_item;

uniform vec3 shade : source_color = vec3(0.047, 0.043, 0.039);

void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE * 4.0;
	vec4 tex = texture(TEXTURE, UV);
	float near = 0.0;
	near = max(near, texture(TEXTURE, UV + vec2(px.x, 0.0)).a);
	near = max(near, texture(TEXTURE, UV + vec2(-px.x, 0.0)).a);
	near = max(near, texture(TEXTURE, UV + vec2(0.0, px.y)).a);
	near = max(near, texture(TEXTURE, UV + vec2(0.0, -px.y)).a);
	float red = tex.r - max(tex.g, tex.b);
	if (tex.a < 0.25 && near > 0.45) {
		COLOR = vec4(shade, 0.9);
	} else if (tex.a >= 0.25) {
		vec3 col = tex.rgb;
		if (red < 0.15) {
			col *= 0.8;
		}
		COLOR = vec4(col, tex.a);
	} else {
		COLOR = vec4(0.0);
	}
}

shader_type canvas_item;

uniform vec3 ink : source_color = vec3(0.835, 0.878, 0.839);
uniform vec3 marker : source_color = vec3(0.753, 0.271, 0.220);

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	float luma = dot(tex.rgb, vec3(0.299, 0.587, 0.114));
	float red = tex.r - max(tex.g, tex.b);
	float mark = smoothstep(0.06, 0.28, red);
	float drawn = 1.0 - smoothstep(0.32, 0.7, luma);
	float alpha = clamp(max(drawn, mark * 0.95), 0.0, 1.0);
	vec3 body = ink * 0.78;
	vec3 col = mix(body, marker, mark);
	vec2 q = UV * 2.0 - 1.0;
	float vig = smoothstep(0.25, 1.05, length(q * vec2(0.9, 1.15)));
	col = mix(col, vec3(0.047, 0.043, 0.039), vig * 0.55);
	COLOR = vec4(col, alpha * tex.a);
}

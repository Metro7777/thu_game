shader_type canvas_item;

uniform float amount : hint_range(0.0, 1.0) = 0.0;
varying vec4 vertex_tint;

void vertex() {
	vertex_tint = COLOR;
}

void fragment() {
	vec2 centered = UV - vec2(0.5);
	float radius = length(centered);
	float angle = amount * (1.4 * (0.75 - radius) + 0.12 * sin(radius * 30.0));
	mat2 rotation = mat2(vec2(cos(angle), sin(angle)), vec2(-sin(angle), cos(angle)));
	vec2 warped = rotation * centered * (1.0 - amount * 0.27);
	warped += vec2(sin(centered.y * 25.0), cos(centered.x * 23.0)) * amount * 0.036;
	vec2 uv = warped + vec2(0.5);
	vec2 step_uv = TEXTURE_PIXEL_SIZE * (1.0 + amount * 9.0) * amount;
	vec4 col = texture(TEXTURE, clamp(uv, vec2(0.0), vec2(1.0))) * 0.28;
	col += texture(TEXTURE, clamp(uv + vec2(step_uv.x, 0.0), vec2(0.0), vec2(1.0))) * 0.18;
	col += texture(TEXTURE, clamp(uv - vec2(step_uv.x, 0.0), vec2(0.0), vec2(1.0))) * 0.18;
	col += texture(TEXTURE, clamp(uv + vec2(0.0, step_uv.y), vec2(0.0), vec2(1.0))) * 0.18;
	col += texture(TEXTURE, clamp(uv - vec2(0.0, step_uv.y), vec2(0.0), vec2(1.0))) * 0.18;
	col.rgb *= 1.0 - smoothstep(0.68, 1.0, amount);
	COLOR = col * vertex_tint;
}

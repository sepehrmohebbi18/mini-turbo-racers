shader_type spatial;
render_mode unshaded, cull_back;

uniform sampler2D lava_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float time_scale : hint_range(0.01, 0.5) = 0.042;
uniform float pattern_scale : hint_range(0.005, 0.2) = 0.026;

varying vec2 world_uv;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_uv = wp.xz * pattern_scale;
}

void fragment() {
	float t = TIME * time_scale;
	vec2 warp = vec2(
		sin(world_uv.y * 5.5 + t * 4.0) * 0.045,
		cos(world_uv.x * 5.0 - t * 3.2) * 0.045
	);
	vec3 c1 = texture(lava_tex, world_uv + warp + vec2(t, t * 0.55)).rgb;
	vec3 c2 = texture(lava_tex, world_uv * 1.55 - warp * 0.8 - vec2(t * 0.65, -t * 0.48)).rgb;
	vec3 c3 = texture(lava_tex, world_uv * 2.8 + vec2(t * 0.35, -t * 0.25)).rgb;

	float heat = clamp((c1.r * 0.50 + c2.r * 0.35 + c3.r * 0.15) * 1.25, 0.0, 1.0);
	float pulse = 0.92 + 0.14 * sin(TIME * 2.4 + (c1.r + c2.r) * 3.6);

	vec3 crust_col = vec3(0.09, 0.035, 0.025);
	vec3 magma_red = vec3(0.95, 0.22, 0.03);
	vec3 magma_gold = vec3(1.45, 0.72, 0.16);

	vec3 col = mix(crust_col, magma_red, smoothstep(0.24, 0.58, heat));
	col = mix(col, magma_gold, smoothstep(0.58, 0.88, heat));
	ALBEDO = col * pulse;
}

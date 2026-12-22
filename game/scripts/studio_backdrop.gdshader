shader_type canvas_item;

uniform vec4 base_color : source_color = vec4(0.035, 0.039, 0.055, 1.0);
uniform float grid_strength : hint_range(0.0, 0.2) = 0.008;

void fragment() {
	vec2 uv = UV;
	vec3 color = base_color.rgb;
	vec2 grid_uv = uv * vec2(72.0, 42.0);
	vec2 grid_line = abs(fract(grid_uv - 0.5) - 0.5) / fwidth(grid_uv);
	float grid = 1.0 - min(min(grid_line.x, grid_line.y), 1.0);
	color += vec3(0.16, 0.28, 0.48) * grid * grid_strength;
	COLOR = vec4(color, 1.0);
}

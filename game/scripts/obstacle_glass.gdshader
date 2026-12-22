shader_type canvas_item;

uniform vec4 deep_color : source_color = vec4(0.035, 0.060, 0.16, 1.0);
uniform vec4 edge_color : source_color = vec4(0.18, 0.78, 1.0, 1.0);
uniform float grid_scale : hint_range(8.0, 96.0) = 36.0;
uniform float grid_strength : hint_range(0.0, 0.5) = 0.12;
uniform float glow_strength : hint_range(0.0, 2.0) = 0.8;
uniform float scan_speed : hint_range(0.0, 2.0) = 0.18;

void fragment() {
	vec2 uv = UV;
	float edge_distance = min(min(uv.x, 1.0 - uv.x), min(uv.y, 1.0 - uv.y));
	float edge = 1.0 - smoothstep(0.0, 0.055, edge_distance);
	vec2 grid_uv = uv * grid_scale;
	vec2 grid_line = abs(fract(grid_uv - 0.5) - 0.5) / fwidth(grid_uv);
	float grid = 1.0 - min(min(grid_line.x, grid_line.y), 1.0);
	float scan = 0.5 + 0.5 * sin((uv.y + TIME * scan_speed) * 28.0);
	vec3 color = deep_color.rgb + edge_color.rgb * edge * glow_strength;
	color += edge_color.rgb * grid * grid_strength;
	color += edge_color.rgb * scan * 0.025;
	COLOR = vec4(color, 1.0);
}

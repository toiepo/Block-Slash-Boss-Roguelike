shader_type canvas_item;

uniform vec4 glow_color : source_color = vec4(1.0, 0.90, 0.35, 1.0);
uniform float progress : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	float center_dist = abs(UV.y - 0.5) * 2.0;
	float core = smoothstep(0.45, 0.0, center_dist);
	float halo = smoothstep(1.0, 0.0, center_dist) * 0.55;
	float sweep = smoothstep(0.0, 0.18, UV.x) * smoothstep(1.0, 0.82, UV.x);
	float fade = 1.0 - progress;
	float alpha = (core + halo) * sweep * fade;
	COLOR = vec4(mix(glow_color.rgb, vec3(1.0), core * 0.7), clamp(alpha, 0.0, 1.0));
}

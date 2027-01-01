shader_type canvas_item;
render_mode blend_add;

uniform vec4 glow_color : source_color = vec4(1.0, 0.90, 0.35, 1.0);
uniform float progress : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	float taper = sin(UV.x * 3.14159265);
	float center_dist = abs(UV.y - 0.5) * 2.0 / max(0.18, taper);
	float core = smoothstep(0.36, 0.0, center_dist);
	float halo = smoothstep(1.0, 0.0, center_dist) * 0.52;
	float sweep = smoothstep(0.0, 0.14, UV.x) * smoothstep(1.0, 0.86, UV.x);
	float fade = 1.0 - progress;
	float alpha = (core + halo) * sweep * fade;
	COLOR = vec4(mix(glow_color.rgb, vec3(1.0), core * 0.85), clamp(alpha, 0.0, 1.0));
}

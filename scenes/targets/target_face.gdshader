// Ring target drawn from UVs: UV (0.5, 0.5) is the bullseye, the quad's edge is the outer ring.
shader_type spatial;
render_mode unshaded;

uniform float rings = 10.0;
uniform float black_rings = 4.0; // innermost rings drawn black

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	vec3 paper = vec3(0.92, 0.89, 0.8);
	if (r > 1.0) {
		ALBEDO = paper * 0.8;
	} else {
		bool black = r < black_rings / rings;
		vec3 base = black ? vec3(0.05) : paper;
		vec3 line = black ? paper : vec3(0.05);
		float edge = smoothstep(0.88, 0.95, fract(r * rings));
		ALBEDO = mix(base, line, edge);
	}
}

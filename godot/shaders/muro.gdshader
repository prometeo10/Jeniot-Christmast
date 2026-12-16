// Muri della Cittadella: pixel nitidi e, vicino all'Apprendista, un taglio a retino
// sulle parti di muro che stanno fra lui e la camera. Così non lo si perde mai dietro un muro.
shader_type spatial;
render_mode cull_back, depth_draw_opaque;

uniform sampler2D tex : source_color, filter_nearest, repeat_enable;
uniform bool use_tex = true;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec2 uv_scale = vec2(1.0);
uniform vec2 uv_offset = vec2(0.0);
uniform float glow = 0.0;
uniform vec3 hero_pos = vec3(-100.0);
uniform float radius = 1.9;     // mezza larghezza del taglio, in caselle
uniform float depth = 3.2;      // quante caselle davanti all'eroe (verso la camera)

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float bayer4(ivec2 p) {
	int i = (p.x & 3) + (p.y & 3) * 4;
	int m[16] = int[](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(m[i]) + 0.5) / 16.0;
}

void fragment() {
	vec4 c = use_tex ? texture(tex, UV * uv_scale + uv_offset) : tint;
	if (c.a < 0.5) discard;
	float dz = wpos.z - hero_pos.z;
	float dx = abs(wpos.x - hero_pos.x);
	if (dz > 0.1 && dz < depth && dx < radius && wpos.y > 0.02) {
		float side = clamp((radius - dx) / 0.7, 0.0, 1.0);
		float far = clamp((depth - dz) / 0.8, 0.0, 1.0);
		float k = side * far * 0.85;   // al centro resta un velo del muro, non un buco
		if (bayer4(ivec2(FRAGCOORD.xy)) < k) discard;
	}
	ALBEDO = c.rgb;
	ROUGHNESS = 0.85;
	EMISSION = c.rgb * glow;
}

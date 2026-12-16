// Muri della Cittadella: pixel nitidi e, vicino all'Apprendista, i muri che stanno fra lui e la camera
// si abbassano alla base (F2, Marco 16/12: niente retini né trasparenze). Così non lo si perde mai dietro un muro.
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
uniform float base = 0.28;      // altezza del muro abbassato, in caselle

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec4 c = use_tex ? texture(tex, UV * uv_scale + uv_offset) : tint;
	if (c.a < 0.5) discard;
	float dz = wpos.z - hero_pos.z;
	float dx = abs(wpos.x - hero_pos.x);
	if (dz > 0.1 && dz < depth && dx < radius && wpos.y > base) discard;
	ALBEDO = c.rgb;
	ROUGHNESS = 0.85;
	EMISSION = c.rgb * glow;
}

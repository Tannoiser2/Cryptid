shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled;
// Acqua dei laghi e della palude (presa dall'acqua del fiume di Ambush): increspature procedurali che scorrono,
// riflesso del cielo con effetto Fresnel, scintillii contenuti. La tessera sotto si intravede.
// palude = 1: acqua ferma, torbida e verde-bruna, con chiazze di lenticchie d'acqua.
uniform float palude = 0.0;
uniform float opacita = 1.0;   // le caselle escluse dalla deduzione diventano trasparenti

varying vec3 mondo;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float rumore(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}
float onde(vec2 p, float t) {
	float v = 0.0;
	float a = 0.5;
	vec2 flusso = vec2(0.3, 0.1) * t;
	for (int i = 0; i < 4; i++) {
		v += a * rumore(p + flusso * (1.0 + float(i) * 0.6));
		p = mat2(vec2(1.6, 1.2), vec2(-1.2, 1.6)) * p;
		a *= 0.5;
	}
	return v;
}

void vertex() {
	mondo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += (1.0 - palude) * 0.008 * sin(mondo.x * 3.0 + TIME * 1.3) * sin(mondo.z * 2.6 - TIME);
}

void fragment() {
	vec2 p = mondo.xz * mix(5.0, 3.0, palude);
	float t = TIME * mix(1.0, 0.25, palude);
	float e = 0.08;
	float h0 = onde(p, t);
	float hx = onde(p + vec2(e, 0.0), t);
	float hz = onde(p + vec2(0.0, e), t);
	float forza = mix(4.0, 1.6, palude);
	vec3 n_mondo = normalize(vec3((h0 - hx) * forza, 1.0, (h0 - hz) * forza));
	NORMAL = normalize((VIEW_MATRIX * vec4(n_mondo, 0.0)).xyz);
	vec3 acqua = mix(vec3(0.10, 0.30, 0.44), vec3(0.16, 0.42, 0.55), h0);
	vec3 torba = mix(vec3(0.30, 0.28, 0.17), vec3(0.38, 0.40, 0.22), h0);
	vec3 col = mix(acqua, torba, palude);
	float fres = pow(1.0 - clamp(dot(normalize(VIEW), NORMAL), 0.0, 1.0), 4.0);
	col = mix(col, vec3(0.55, 0.62, 0.66), fres * mix(0.45, 0.15, palude));
	// lenticchie d'acqua sulla palude
	float lente = smoothstep(0.62, 0.7, rumore(mondo.xz * 7.0)) * palude;
	col = mix(col, vec3(0.30, 0.42, 0.14), lente * 0.8);
	ALBEDO = col;
	ROUGHNESS = mix(0.12, 0.6, palude);
	METALLIC = 0.0;
	SPECULAR = mix(0.45, 0.2, palude);
	ALPHA = (mix(0.7, 0.5, palude) + lente * 0.3) * opacita;
}

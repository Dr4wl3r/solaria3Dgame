shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Grama estilizada limpa (estilo Zelda low-poly): dois/três tons de verde fresco em manchas
// grandes e suaves, grão fino bem discreto e relevo leve. Sem manchas de lama/terra.

uniform vec3 cor_grama_sombra : source_color = vec3(0.19, 0.46, 0.21);
uniform vec3 cor_grama_sol : source_color = vec3(0.38, 0.66, 0.28);
uniform vec3 cor_grama_clara : source_color = vec3(0.52, 0.74, 0.34);
uniform float escala : hint_range(0.01, 1.0) = 0.035;
uniform float escala_grao : hint_range(1.0, 40.0) = 11.0;
uniform float relevo : hint_range(0.0, 1.0) = 0.1;
uniform float aspereza : hint_range(0.0, 1.0) = 0.95;

varying vec3 pos_mundo;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float ruido(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 3; i++) {
		v += a * ruido(p);
		p *= 2.03;
		a *= 0.5;
	}
	return v;
}

void vertex() {
	pos_mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = pos_mundo.xz * escala;
	float grande = fbm(p);
	float media = fbm(p * 3.1 + vec2(7.3, 2.1));
	// Manchas amplas e legíveis entre o verde de sombra e o verde ensolarado.
	float g = smoothstep(0.24, 0.76, grande * 0.72 + media * 0.28);
	vec3 base = mix(cor_grama_sombra, cor_grama_sol, g);
	// Toques mais claros nas cristas das manchas (luz de sol batendo na grama).
	float claro = smoothstep(0.6, 0.86, media) * 0.5;
	base = mix(base, cor_grama_clara, claro);
	// Grão fino de grama, bem sutil, para não parecer plástico.
	float grao = ruido(pos_mundo.xz * escala_grao) - 0.5;
	base += base * grao * 0.1;
	ALBEDO = base;
	ROUGHNESS = aspereza;
	SPECULAR = 0.2;
	// Relevo quase imperceptível: normal inclinada só pelas manchas grandes.
	float e = 0.05;
	float nx = fbm(p + vec2(e, 0.0)) - grande;
	float nz = fbm(p + vec2(0.0, e)) - grande;
	vec3 nrm = normalize(vec3(-nx * relevo * 5.0, 1.0, -nz * relevo * 5.0));
	NORMAL = normalize((VIEW_MATRIX * vec4(nrm, 0.0)).xyz);
}

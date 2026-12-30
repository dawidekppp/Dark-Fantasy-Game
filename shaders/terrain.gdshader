shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Ground: biome weight maps choose two texture layers per biome, slope adds rock, altitude adds snow, rivers add mud.

uniform sampler2DArray ground_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray ground_normal : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D biome_a : filter_linear, repeat_disable;
uniform sampler2D biome_b : filter_linear, repeat_disable;
uniform sampler2D aux_map : filter_linear, repeat_disable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec4 biome_layers[10];   // primary, secondary, secondary amount, unused
uniform vec3 biome_tint[10] : source_color;
uniform vec2 settlement;
uniform float snow_line = 300.0;
global uniform float wetness;
global uniform float snow_cover;

varying vec3 wpos;
varying vec3 wnormal;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnormal = NORMAL;
}

void add(inout float w[8], inout vec3 tint, int b, float amount, float n) {
	vec4 l = biome_layers[b];
	float s = smoothstep(-0.12, 0.12, l.z - n);
	w[int(l.x)] += amount * (1.0 - s);
	w[int(l.y)] += amount * s;
	tint += biome_tint[b] * amount;
}

vec4 layer_albedo(vec2 uv, float i, float far) {
	vec4 a = texture(ground_albedo, vec3(uv, i));
	// A second, rotated and larger sample hides tiling away from the camera.
	vec4 b = texture(ground_albedo, vec3(vec2(uv.y, -uv.x) * 0.19 + 0.37, i));
	return mix(a, b, far);
}

void fragment() {
	vec2 muv = (wpos.xz + 4096.0) / 8208.0 + 0.5 / 513.0;
	vec3 n1 = texture(noise_tex, wpos.xz * 0.0031).rgb;
	vec3 n2 = texture(noise_tex, wpos.xz * 0.021).rgb;
	vec3 n3 = texture(noise_tex, wpos.xz * 0.00043).rgb;
	vec2 wob = (n1.rg - 0.5) * 0.0042 + (n2.rg - 0.5) * 0.0016;
	vec4 ba = texture(biome_a, muv + wob);
	vec4 bb = texture(biome_b, muv + wob);
	vec4 aux = texture(aux_map, muv);
	float w[8] = float[8](0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0);
	vec3 tint = vec3(0.0);
	float pick = n1.b * 0.55 + n2.g * 0.45;
	if (ba.r > 0.01) { add(w, tint, 0, ba.r, pick); }
	if (ba.g > 0.01) { add(w, tint, 1, ba.g, pick); }
	if (ba.b > 0.01) { add(w, tint, 2, ba.b, pick); }
	if (ba.a > 0.01) { add(w, tint, 3, ba.a, pick); }
	if (bb.r > 0.01) { add(w, tint, 4, bb.r, pick); }
	if (bb.g > 0.01) { add(w, tint, 5, bb.g, pick); }
	if (bb.b > 0.01) { add(w, tint, 6, bb.b, pick); }
	if (bb.a > 0.01) { add(w, tint, 7, bb.a, pick); }
	float slope = 1.0 - normalize(wnormal).y;
	// Coast: sand below a wandering line, except in the swamp.
	float sand = smoothstep(3.4 + n1.r * 2.5, 1.6, wpos.y) * (1.0 - bb.r) * (1.0 - bb.b);
	for (int i = 0; i < 8; i++) { w[i] *= 1.0 - sand; }
	w[5] += sand;
	// River banks and the trampled settlement ground.
	float bank = smoothstep(0.35, 0.95, aux.r + (n2.r - 0.5) * 0.5) * (1.0 - bb.b);
	float town = smoothstep(46.0, 14.0, distance(wpos.xz, settlement) + (n2.g - 0.5) * 46.0);
	float mud = max(bank * 0.75, town * 0.85);
	for (int i = 0; i < 8; i++) { w[i] *= 1.0 - mud; }
	float river_mud = bank * 0.75 * (1.0 - town);
	w[2] += river_mud * 0.65 + (mud - river_mud) * 0.42;
	w[6] += river_mud * 0.35;
	w[5] += (mud - river_mud) * 0.58;   // packed earth
	// Rock on steep ground.
	float rock = smoothstep(0.17, 0.34, slope + (n2.b - 0.5) * 0.14);
	for (int i = 0; i < 8; i++) { w[i] *= 1.0 - rock; }
	w[3] += rock;
	// Snow settles by altitude, in the frozen north and during snowfall.
	float snow = max(smoothstep(-28.0, 40.0, wpos.y - snow_line + (n1.g - 0.5) * 130.0), max(bb.b, 0.0) * step(0.02, bb.b));
	snow = max(snow, snow_cover * bb.g * 0.8) * smoothstep(0.46, 0.24, slope + (n2.r - 0.5) * 0.12);
	for (int i = 0; i < 8; i++) { w[i] *= 1.0 - snow; }
	w[4] += snow;

	float dist = length(VERTEX);
	float far = smoothstep(18.0, 120.0, dist);
	vec2 uv = wpos.xz / 4.2;
	vec2 duvx = dFdx(uv);
	vec2 duvy = dFdy(uv);
	vec3 bl = pow(abs(normalize(wnormal)), vec3(4.0));
	bl /= bl.x + bl.y + bl.z;
	// Height blend: the layer whose texture stands higher wins near borders.
	vec4 cols[8];
	float best = 0.0;
	for (int i = 0; i < 8; i++) {
		if (w[i] > 0.02) {
			vec4 c;
			if (i == 3) {
				float s = 0.115;
				c = layer_albedo(wpos.zy * s, 3.0, far) * bl.x + layer_albedo(wpos.xz * s, 3.0, far) * bl.y + layer_albedo(wpos.xy * s, 3.0, far) * bl.z;
			} else {
				c = layer_albedo(uv, float(i), far);
			}
			cols[i] = c;
			best = max(best, w[i] + c.a * 0.55 * min(w[i] * 4.0, 1.0));
		}
	}
	vec3 alb = vec3(0.0);
	vec4 nr = vec4(0.0);
	float sum = 0.0;
	for (int i = 0; i < 8; i++) {
		if (w[i] > 0.02) {
			float k = max(w[i] + cols[i].a * 0.55 * min(w[i] * 4.0, 1.0) - best + 0.22, 0.0);
			if (k > 0.0) {
				vec4 q;
				if (i == 3) {
					q = texture(ground_normal, vec3(wpos.zy * 0.115, 3.0)) * bl.x + texture(ground_normal, vec3(wpos.xz * 0.115, 3.0)) * bl.y + texture(ground_normal, vec3(wpos.xy * 0.115, 3.0)) * bl.z;
				} else {
					q = textureGrad(ground_normal, vec3(uv, float(i)), duvx, duvy);
				}
				alb += cols[i].rgb * k * ((i == 4 || i == 5) ? vec3(1.0) : tint / max(tint.r + tint.g + tint.b, 0.01) * (tint.r + tint.g + tint.b));
				nr += q * k;
				sum += k;
			}
		}
	}
	alb /= sum;
	nr /= sum;
	// Broad colour variation so kilometres of ground never read as one flat tone.
	alb *= mix(vec3(0.80, 0.84, 0.86), vec3(1.16, 1.10, 1.0), n3.r) * mix(0.86, 1.12, n1.g);
	float wet = max(wetness * (1.0 - snow), smoothstep(1.1, 0.1, wpos.y) * 0.8);
	wet = max(wet, bank * 0.5);
	float rough = clamp(nr.b, 0.05, 1.0);
	ALBEDO = alb * mix(1.0, 0.56, wet);
	ROUGHNESS = mix(rough, max(rough * 0.42, 0.12), wet);
	SPECULAR = mix(0.3, 0.5, wet);
	AO = mix(nr.a, 1.0, far * 0.6);
	AO_LIGHT_AFFECT = 0.35;
	vec3 tn = vec3(nr.rg * 2.0 - 1.0, 0.0) * mix(1.0, 0.35, far);
	vec3 wn = normalize(wnormal + vec3(tn.x, 0.0, -tn.y) * (1.0 - bl.x * 0.6 - bl.z * 0.6) + vec3(0.0, tn.y, tn.x) * bl.x * 0.6 + vec3(tn.x, tn.y, 0.0) * bl.z * 0.6);
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
}

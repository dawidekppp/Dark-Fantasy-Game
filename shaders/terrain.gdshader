shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Ground: biome weight maps choose texture layers per biome. Slope adds scree, rock and layered cliffs, altitude adds snow,
// water adds mud and pebbles, and the road field adds worn earth with wheel ruts.
// Layers: 0 grass 1 forest 2 mud 3 rock 4 snow 5 sand 6 cracked 7 moss 8 gravel 9 heath 10 root floor 11 strata
#define L 12

uniform sampler2DArray ground_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray ground_normal : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D biome_a : filter_linear, repeat_disable;
uniform sampler2D biome_b : filter_linear, repeat_disable;
uniform sampler2D aux_map : filter_linear, repeat_disable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D road_map : filter_linear, repeat_disable;
uniform vec4 biome_layers[10];   // primary, secondary, secondary amount, accent layer (patches)
uniform vec3 biome_tint[10] : source_color;
uniform vec2 settlement;
uniform float trodden = 1.0;   // How busy the property is: 0 a meadow with a path, 1 a worn yard with gravel in the middle.
uniform float snow_line = 300.0;
global uniform float wetness;
global uniform float snow_cover;

varying vec3 wpos;
varying vec3 wnormal;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnormal = NORMAL;
}

void add(inout float w[L], inout vec3 tint, int b, float amount, float n, float patch) {
	vec4 l = biome_layers[b];
	float s = smoothstep(-0.12, 0.12, l.z - n);
	w[int(l.x)] += amount * (1.0 - s) * (1.0 - patch);
	w[int(l.y)] += amount * s * (1.0 - patch);
	w[int(l.w)] += amount * patch;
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
	vec2 np = wpos.xz + wpos.yy * vec2(0.83, -0.57);   // height mixed in, so patterns do not smear down cliffs
	vec3 n1 = texture(noise_tex, np * 0.0031).rgb;
	vec3 n2 = texture(noise_tex, np * 0.021).rgb;
	vec3 n3 = texture(noise_tex, wpos.xz * 0.00043).rgb;
	vec2 wob = (n1.rg - 0.5) * 0.0042 + (n2.rg - 0.5) * 0.0016;
	vec4 ba = texture(biome_a, muv + wob);
	vec4 bb = texture(biome_b, muv + wob);
	vec4 aux = texture(aux_map, muv);
	float w[L];
	for (int i = 0; i < L; i++) { w[i] = 0.0; }
	vec3 tint = vec3(0.0);
	float pick = n1.b * 0.55 + n2.g * 0.45;
	float patch = smoothstep(0.56, 0.66, n1.r * 0.7 + n2.b * 0.3);
	if (ba.r > 0.01) { add(w, tint, 0, ba.r, pick, patch); }
	if (ba.g > 0.01) { add(w, tint, 1, ba.g, pick, patch); }
	if (ba.b > 0.01) { add(w, tint, 2, ba.b, pick, patch); }
	if (ba.a > 0.01) { add(w, tint, 3, ba.a, pick, patch); }
	if (bb.r > 0.01) { add(w, tint, 4, bb.r, pick, patch); }
	if (bb.g > 0.01) { add(w, tint, 5, bb.g, pick, patch); }
	if (bb.b > 0.01) { add(w, tint, 6, bb.b, pick, patch); }
	if (bb.a > 0.01) { add(w, tint, 7, bb.a, pick, patch); }
	float slope = 1.0 - normalize(wnormal).y;
	float rough_n = (n2.b - 0.5) * 0.14;
	// Foothills: gentle ground in the mountains still carries grass and moss below the tree line.
	float meadow = bb.g * smoothstep(0.16, 0.06, slope + rough_n) * smoothstep(250.0, 170.0, wpos.y + (n1.g - 0.5) * 90.0) * smoothstep(0.35, 0.6, n1.b + n2.r * 0.2);
	for (int i = 0; i < L; i++) { w[i] *= 1.0 - meadow; }
	w[9] += meadow * 0.55;
	w[7] += meadow * 0.45;
	// Coast: sand below a wandering line, with stretches of shingle; not in the swamp.
	float sand = smoothstep(3.4 + n1.r * 2.5, 1.6, wpos.y) * (1.0 - bb.r) * (1.0 - bb.b);
	float shingle = smoothstep(0.52, 0.6, n3.g * 0.7 + n1.b * 0.3) * smoothstep(-1.5, 0.4, wpos.y);
	for (int i = 0; i < L; i++) { w[i] *= 1.0 - sand; }
	w[5] += sand * (1.0 - shingle);
	w[8] += sand * shingle;
	// Stream banks: mud, with gravel right at the water in the hills.
	float bank = smoothstep(0.35, 0.95, aux.r + (n2.r - 0.5) * 0.5) * (1.0 - bb.b);
	float shoal = smoothstep(0.78, 0.98, aux.r + (n2.g - 0.5) * 0.3) * (1.0 - bb.r) * (1.0 - bb.b);
	float lake_edge = smoothstep(0.2, 0.7, aux.b + (n2.g - 0.5) * 0.4) * (1.0 - bb.b);
	bank = max(bank, lake_edge * 0.8);
	for (int i = 0; i < L; i++) { w[i] *= 1.0 - bank * 0.8; }
	w[2] += bank * 0.8 * (1.0 - shoal * 0.8);
	w[8] += bank * 0.8 * shoal * 0.8;
	// The village: trampled earth that thins out towards the fence, cobbles of gravel around the well.
	float td = distance(wpos.xz, settlement);
	float town = smoothstep(70.0, 20.0, td + 34.0 * (1.0 - trodden) + (n2.g - 0.5) * 60.0 + (n1.r - 0.5) * 30.0) * mix(0.3, 0.8, trodden);
	float square = smoothstep(15.0, 10.0, td + (n2.r - 0.5) * 7.0) * smoothstep(0.35, 0.9, trodden);
	// Roads.
	vec2 rd = texture(road_map, (wpos.xz + 4096.0) / 8192.0).rg;
	float road_d = rd.r * 24.0 + (n2.r - 0.5) * 1.6;
	float road = smoothstep(2.7, 1.5, road_d);
	float verge = smoothstep(5.0, 2.4, road_d) * 0.35;
	float side = (rd.g - 128.0 / 255.0) * 255.0 / 127.0 * 24.0;
	float rut = smoothstep(0.34, 0.12, abs(abs(side) - 0.78)) * road;
	float crown = smoothstep(0.42, 0.18, abs(side) + (n2.b - 0.5) * 0.9) * road * 0.4;   // grass left between the wheels
	float dirt = max(max(town, road * (1.0 - crown)), verge * (1.0 - n2.g));
	for (int i = 0; i < L; i++) { w[i] *= 1.0 - dirt; }
	float sandy = max(0.40 - 0.42 * square, 0.0) * mix(0.3, 1.0, road);   // Wind ripples only show on the road.
	w[2] += dirt * (0.46 - 0.3 * square) + dirt * (max(0.40 - 0.42 * square, 0.0) - sandy);
	w[8] += dirt * (0.08 + 0.16 * smoothstep(0.5, 0.7, n1.g) + 0.7 * square);
	w[5] += dirt * sandy;
	// Steep ground: loose stone first, then bare rock, then layered cliffs.
	float hard = max(bb.g, bb.a) + smoothstep(0.1, 0.5, aux.g) + smoothstep(12.0, 30.0, wpos.y) * 0.15;
	float scree = smoothstep(0.085, 0.16, slope + rough_n) * clamp(hard, 0.0, 1.0) * (1.0 - road);
	for (int i = 0; i < L; i++) { w[i] *= 1.0 - scree * 0.75; }
	w[8] += scree * 0.75;
	float rock = smoothstep(0.17, 0.30, slope + rough_n);
	for (int i = 0; i < L; i++) { w[i] *= 1.0 - rock; }
	float cliff = smoothstep(0.30, 0.44, slope + rough_n);
	w[3] += rock * (1.0 - cliff);
	w[11] += rock * cliff;
	// Snow settles by altitude, in the frozen north and during snowfall. Wind keeps some ground bare.
	float snow = max(smoothstep(-28.0, 40.0, wpos.y - snow_line + (n1.g - 0.5) * 130.0), bb.b * step(0.02, bb.b) * smoothstep(0.16, 0.30, n1.r * 0.6 + n2.g * 0.4 + bb.b * 0.12));
	snow = max(snow, snow_cover * bb.g * 0.8) * smoothstep(0.46, 0.24, slope + (n2.r - 0.5) * 0.12) * (1.0 - road * 0.75);
	for (int i = 0; i < L; i++) { w[i] *= 1.0 - snow; }
	w[4] += snow;

	float dist = length(VERTEX);
	float far = smoothstep(18.0, 120.0, dist);
	vec2 uv = wpos.xz / 4.2;
	vec2 duvx = dFdx(uv);
	vec2 duvy = dFdy(uv);
	vec3 bl = pow(abs(normalize(wnormal)), vec3(4.0));
	bl /= bl.x + bl.y + bl.z;
	// Height blend: the layer whose texture stands higher wins near borders.
	vec4 cols[L];
	float best = 0.0;
	for (int i = 0; i < L; i++) {
		if (w[i] > 0.02) {
			vec4 c;
			if (i == 3) {
				float s = 0.115;
				c = layer_albedo(wpos.zy * s, 3.0, far) * bl.x + layer_albedo(wpos.xz * s, 3.0, far) * bl.y + layer_albedo(wpos.xy * s, 3.0, far) * bl.z;
			} else if (i == 11) {
				// Beds stay level along the whole mountain side; a slow wobble tilts them a little.
				float s = 0.052;
				float up = -wpos.y + (n3.r - 0.5) * 60.0;
				c = texture(ground_albedo, vec3(vec2(wpos.z, up) * s, 11.0)) * (bl.x / max(bl.x + bl.z, 0.001)) + texture(ground_albedo, vec3(vec2(wpos.x, up) * s, 11.0)) * (bl.z / max(bl.x + bl.z, 0.001));
				c.rgb *= mix(1.0, texture(ground_albedo, vec3(vec2(wpos.x + wpos.z, up) * 0.011, 11.0)).a * 1.5 + 0.35, 0.7);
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
	for (int i = 0; i < L; i++) {
		if (w[i] > 0.02) {
			float k = max(w[i] + cols[i].a * 0.55 * min(w[i] * 4.0, 1.0) - best + 0.22, 0.0);
			if (k > 0.0) {
				vec4 q;
				if (i == 3) {
					q = texture(ground_normal, vec3(wpos.zy * 0.115, 3.0)) * bl.x + texture(ground_normal, vec3(wpos.xz * 0.115, 3.0)) * bl.y + texture(ground_normal, vec3(wpos.xy * 0.115, 3.0)) * bl.z;
				} else if (i == 11) {
					float up = -wpos.y + (n3.r - 0.5) * 60.0;
					q = mix(texture(ground_normal, vec3(vec2(wpos.x, up) * 0.052, 11.0)), texture(ground_normal, vec3(vec2(wpos.z, up) * 0.052, 11.0)), bl.x / max(bl.x + bl.z, 0.001));
				} else {
					q = textureGrad(ground_normal, vec3(uv, float(i)), duvx, duvy);
				}
				alb += cols[i].rgb * k * ((i == 4 || i == 5 || i == 8 || i == 11) ? vec3(1.0) : tint / max(tint.r + tint.g + tint.b, 0.01) * (tint.r + tint.g + tint.b));
				nr += q * k;
				sum += k;
			}
		}
	}
	alb /= sum;
	nr /= sum;
	// Broad colour variation so kilometres of ground never read as one flat tone.
	alb *= mix(vec3(0.80, 0.84, 0.86), vec3(1.16, 1.10, 1.0), n3.r) * mix(0.86, 1.12, n1.g);
	alb *= 1.0 - rut * 0.34;
	float wet = max(wetness * (1.0 - snow), smoothstep(1.1, 0.1, wpos.y) * 0.8);
	wet = max(wet, bank * 0.5);
	// Rain collects in hollows, wheel ruts and trampled ground.
	float hollow = smoothstep(0.60, 0.72, n2.r * 0.5 + n1.b * 0.3 + (rut + town * 0.5 + bb.r * 0.4) * 0.28) * smoothstep(0.05, 0.015, slope) * (1.0 - snow) * (1.0 - sand);
	float puddle = hollow * smoothstep(0.35, 0.9, wetness);
	wet = max(wet, puddle);
	float rough = clamp(nr.b, 0.05, 1.0);
	ALBEDO = alb * mix(1.0, 0.56, wet) * mix(1.0, 0.7, puddle);
	ROUGHNESS = mix(mix(rough, max(rough * 0.42, 0.12), wet), 0.03, puddle);
	SPECULAR = mix(0.3, 0.5, wet);
	AO = mix(nr.a, 1.0, far * 0.6);
	AO_LIGHT_AFFECT = 0.35;
	vec3 tn = vec3(nr.rg * 2.0 - 1.0, 0.0) * mix(1.0, 0.35, far) * (1.0 - puddle);
	vec3 wn = normalize(wnormal + vec3(tn.x, 0.0, -tn.y) * (1.0 - bl.x * 0.6 - bl.z * 0.6) + vec3(0.0, tn.y, tn.x) * bl.x * 0.6 + vec3(tn.x, tn.y, 0.0) * bl.z * 0.6);
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
}

shader_type sky;
render_mode use_half_res_pass;
uniform vec3 zenith : source_color = vec3(0.12, 0.19, 0.30);
uniform vec3 horizon : source_color = vec3(0.50, 0.56, 0.60);
uniform vec3 glow : source_color = vec3(0.9, 0.5, 0.25);
uniform vec3 cloud_lit : source_color = vec3(0.75);
uniform vec3 cloud_dark : source_color = vec3(0.25);
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
uniform vec3 moon_dir = vec3(0.0, -1.0, 0.0);
uniform float glow_amount = 0.0;
uniform float stars = 0.0;
uniform float coverage = 0.4;
uniform float haze = 0.0;
uniform vec3 haze_color : source_color = vec3(0.5);
uniform float cloud_time = 0.0;
uniform float flash = 0.0;
uniform float aurora = 0.0;   // Northern lights over the frozen lands.
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;

float hash(vec3 p) { p = fract(p * 0.3183 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }

float clouds(vec2 p) {
	float n = texture(noise_tex, p * 0.035 + cloud_time * 0.0011).r * 0.55;
	n += texture(noise_tex, p * 0.09 + cloud_time * 0.002).g * 0.28;
	n += texture(noise_tex, p * 0.24 - cloud_time * 0.003).b * 0.17;
	return n;
}

void sky() {
	if (AT_HALF_RES_PASS) {
		vec4 c = vec4(0.0);
		if (EYEDIR.y > 0.015) {
			vec2 p = EYEDIR.xz / (EYEDIR.y + 0.09) * 2.2;
			float d = clouds(p);
			float lo = mix(0.72, 0.18, coverage);
			float a = smoothstep(lo, lo + mix(0.16, 0.34, coverage), d);
			float toward = clouds(p + normalize(sun_dir.xz + 0.001) * 0.35);
			float light = clamp(0.55 + (d - toward) * 3.2, 0.0, 1.0) * mix(1.0, 0.55, smoothstep(lo + 0.1, lo + 0.45, d));
			float sil = pow(max(dot(EYEDIR, sun_dir), 0.0), 9.0) * (1.0 - a * 0.7) * glow_amount;
			c.rgb = mix(cloud_dark, cloud_lit, light) + glow * sil * 1.2 + flash * 0.7;
			c.a = a * smoothstep(0.015, 0.16, EYEDIR.y);
		}
		COLOR = c.rgb;
		ALPHA = c.a;
	} else {
		float y = max(EYEDIR.y, 0.0);
		vec3 col = mix(horizon, zenith, pow(y, 0.55));
		float s = max(dot(EYEDIR, sun_dir), 0.0);
		col += glow * (pow(s, 5.0) * 0.45 * exp(-y * 3.5) + pow(s, 48.0) * 0.35) * glow_amount;
		if (stars > 0.01 && !AT_CUBEMAP_PASS) {
			vec3 q = EYEDIR * 210.0;
			vec3 id = floor(q);
			float h = hash(id);
			float r = length(fract(q) - 0.5);
			col += vec3(0.85, 0.9, 1.0) * step(0.9965, h) * smoothstep(0.42, 0.0, r) * stars * smoothstep(0.02, 0.3, y) * (0.3 + 0.9 * fract(h * 911.0));
		}
		if (aurora > 0.01 && EYEDIR.y > 0.04) {
			vec2 p = EYEDIR.xz / (EYEDIR.y + 0.16);
			float bend = texture(noise_tex, p * 0.05 + cloud_time * 0.0012).r * 2.4;
			float band = 0.0;
			for (int i = 0; i < 2; i++) {
				float c = abs(p.y * 0.55 + float(i) * 0.9 + bend + 0.4 - texture(noise_tex, vec2(p.x * 0.09, float(i) * 0.37 + cloud_time * 0.0016)).g * 1.9);
				band += smoothstep(0.42, 0.0, c) * (0.35 + 0.9 * texture(noise_tex, vec2(p.x * 0.55 + bend, cloud_time * 0.004)).b);
			}
			col += mix(vec3(0.04, 0.42, 0.24), vec3(0.26, 0.12, 0.42), smoothstep(0.15, 0.8, EYEDIR.y)) * band * aurora * 0.5 * smoothstep(0.04, 0.25, EYEDIR.y);
		}
		if (!AT_CUBEMAP_PASS) {
			col += vec3(1.0, 0.86, 0.68) * smoothstep(0.99985, 0.99994, dot(EYEDIR, sun_dir)) * 9.0 * (1.0 - coverage * 0.8);
			float md = dot(EYEDIR, moon_dir);
			float disc = smoothstep(0.99955, 0.99965, md);
			vec3 mt = normalize(cross(moon_dir, vec3(0.0, 1.0, 0.0)));
			vec2 muv = vec2(dot(EYEDIR, mt), dot(EYEDIR, cross(mt, moon_dir))) * 9.0;
			col = mix(col, vec3(0.80, 0.84, 0.90) * (0.55 + 0.6 * texture(noise_tex, muv).g), disc * stars);
			col += vec3(0.10, 0.13, 0.18) * pow(max(md, 0.0), 220.0) * stars;
		}
		vec4 cl = AT_CUBEMAP_PASS ? vec4(mix(cloud_dark, cloud_lit, 0.5), coverage * smoothstep(0.0, 0.2, EYEDIR.y)) : HALF_RES_COLOR;
		col = mix(col, cl.rgb, cl.a);
		float hz = max(haze, exp(-y * 9.0) * 0.55);
		col = mix(col, haze_color, hz * (1.0 - smoothstep(0.0, 0.9, y) * (1.0 - haze)));
		if (EYEDIR.y < 0.0) { col = mix(haze_color, haze_color * 0.35, clamp(-EYEDIR.y * 3.0, 0.0, 1.0)); }
		COLOR = col + flash * 0.15;
	}
}

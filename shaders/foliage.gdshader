shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;
// Leaves, needles, ferns, bushes and grass cards.
#include "wind.gdshaderinc"

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float tree_height = 0.0;       // > 0 for tree canopies
uniform vec3 tint : source_color = vec3(1.0);
uniform float fade_distance = 0.0;     // > 0: shrink into the ground at this distance (grass)
uniform float alpha_cut = 0.45;
global uniform float wetness;
varying float shade;
varying vec3 inst_tint;
varying vec3 world_pos;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	float d = distance(origin.xz, focus_position.xz);
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	inst_tint = INSTANCE_CUSTOM.rgb;
	if (tree_height > 0.0) {
		float k = clamp(VERTEX.y / tree_height, 0.0, 1.0);
		wp += wind_bend(origin, k, tree_height * 0.022);
		wp += sin(wind_time * 2.7 + dot(wp, vec3(0.9, 0.7, 1.1)) + UV.y * 3.0) * 0.035 * wind_strength * (1.0 - UV.y) * vec3(1.0, 0.6, 1.0);
		vec3 c = vec3(0.0, tree_height * 0.52, 0.0);
		NORMAL = normalize(mix(normalize((VERTEX - c) * vec3(1.0, 0.55, 1.0) + vec3(0.0, tree_height * 0.05, 0.0)), vec3(0.0, 1.0, 0.0), 0.15));
		shade = mix(0.7, 1.15, smoothstep(0.0, 1.0, length((VERTEX - c).xz) / (tree_height * 0.26) * 0.6 + k * 0.55));
		if (d > tree_mesh_distance) { wp = origin - vec3(0.0, 60.0, 0.0); }
	} else {
		float k = 1.0 - UV.y;
		wp += wind_bend(origin, k, 0.16) + sin(wind_time * 3.1 + origin.x * 1.7 + origin.z * 1.3) * 0.03 * wind_strength * k * vec3(1.0, 0.0, 1.0);
		if (fade_distance > 0.0) {
			// Tufts part around the player and sink away at the edge of the grass ring.
			vec2 away = origin.xz - focus_position.xz;
			float push = smoothstep(0.95, 0.15, length(away)) * k;
			wp.xz += normalize(away + 0.001) * push * 0.32;
			wp.y -= push * 0.22 + smoothstep(fade_distance * 0.72, fade_distance, d) * 1.1;
		}
		NORMAL = normalize(vec3(0.0, 1.0, 0.0) + NORMAL * 0.25);
		shade = mix(0.62, 1.22, smoothstep(0.0, 0.8, k));
	}
	world_pos = wp;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(wp, 1.0)).xyz;
}

void fragment() {
	vec4 t = texture(albedo_tex, UV);
	// Keep coverage stable in the distance, otherwise foliage thins out through its mip levels.
	float lod = log2(max(max(length(dFdx(UV)), length(dFdy(UV))) * 512.0, 1.0));
	ALPHA = t.a * (1.0 + min(lod, 4.0) * 0.09);
	ALPHA_SCISSOR_THRESHOLD = alpha_cut;
	if (tree_height > 0.0 && !IN_SHADOW_PASS) {
		// Branches between the camera and the player dissolve, so they never hide the character.
		float near = distance(world_pos, CAMERA_POSITION_WORLD);
		float gap = distance(CAMERA_POSITION_WORLD, focus_position) + 0.4;
		float side = length(cross(normalize(focus_position + vec3(0.0, 1.2, 0.0) - CAMERA_POSITION_WORLD), world_pos - CAMERA_POSITION_WORLD));
		float keep = max(smoothstep(gap, gap + 1.5, near), smoothstep(1.0, 2.4, side) * smoothstep(0.5, 2.0, near));
		float dither = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
		if (keep <= dither) { discard; }
	}
	ALBEDO = t.rgb * tint * mix(vec3(1.0), inst_tint * 2.0, step(0.01, inst_tint.r)) * shade * mix(1.0, 0.8, wetness);
	ROUGHNESS = 0.9;
	BACKLIGHT = t.rgb * vec3(0.8, 0.85, 0.4) * shade;
	if (!FRONT_FACING) { NORMAL = -NORMAL; }  // Undo the automatic flip: both sides use the canopy normal.
}

shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled, shadows_disabled;
// One camera-facing quad per distant tree. INSTANCE_CUSTOM: x = atlas column, y = width, z = height, w = brightness.
#include "wind.gdshaderinc"
uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform float columns = 11.0;
varying float bright;
varying vec2 atlas_uv;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec3 to_cam = CAMERA_POSITION_WORLD - origin;
	vec3 right = normalize(vec3(to_cam.z, 0.0, -to_cam.x));
	float s = length(MODEL_MATRIX[1].xyz);
	vec3 wp = origin + right * VERTEX.x * INSTANCE_CUSTOM.y * s + vec3(0.0, VERTEX.y * INSTANCE_CUSTOM.z * s, 0.0);
	if (distance(origin.xz, focus_position.xz) <= tree_mesh_distance) { wp = origin - vec3(0.0, 90.0, 0.0); }
	atlas_uv = vec2((INSTANCE_CUSTOM.x + clamp(UV.x, 0.01, 0.99)) / columns, UV.y);
	bright = INSTANCE_CUSTOM.w;
	vec3 fwd = normalize(vec3(to_cam.x, 0.0, to_cam.z));
	NORMAL = normalize(right * VERTEX.x * 1.5 + vec3(0.0, 0.35 + VERTEX.y * 0.7, 0.0) + fwd * 0.55);
	VERTEX = wp;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(wp, 1.0)).xyz;
	NORMAL = normalize(transpose(mat3(MODEL_MATRIX)) * NORMAL);
}

void fragment() {
	vec4 t = texture(atlas, atlas_uv);
	float lod = log2(max(length(fwidth(atlas_uv * vec2(256.0 * columns, 512.0))), 1.0));
	ALPHA = t.a * (1.0 + lod * 0.2);
	ALPHA_SCISSOR_THRESHOLD = 0.4;
	ALBEDO = t.rgb * bright * 1.12;
	ROUGHNESS = 1.0;
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
}

shader_type spatial;
// Laid over the object the player can use right now.
render_mode blend_add, unshaded, depth_draw_never, shadows_disabled, fog_disabled;
void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	ALBEDO = vec3(1.0, 0.78, 0.42) * (0.035 + rim * 0.32) * (0.8 + 0.2 * sin(TIME * 3.0));
}

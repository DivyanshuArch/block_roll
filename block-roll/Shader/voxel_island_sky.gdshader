// =============================================================================
// Simple Stylized Voxel Island Sky Shader for Godot 4.x
// =============================================================================
// Gives warm, clean stylized ambient lighting + teal ocean ground bounce that
// pairs with `voxel_island_water.gdshader` and keeps limestone/grass shadows
// bright and vibrant instead of muddy gray.
//
// Setup in Godot 4:
//   1. Add a WorldEnvironment node -> new Environment.
//   2. Set Background -> Mode = Sky, create a new Sky -> Sky Material = ShaderMaterial.
//   3. Load this `.gdshader` file into the ShaderMaterial.
//   4. Under Ambient Light, set Source = Sky (and Reflected Light = Sky) so your
//      voxel island and water pick up the warm sky + turquoise sea bounce.
//   5. Add a DirectionalLight3D for the sun — the sky sun disc automatically
//      tracks its rotation via `LIGHT0_DIRECTION`.
// =============================================================================

shader_type sky;

group_uniforms Sky_Gradient;
uniform vec3 sky_top_color     : source_color = vec3(0.32, 0.72, 0.84); // Soft sunny teal-blue
uniform vec3 sky_horizon_color : source_color = vec3(0.86, 0.95, 0.91); // Warm misty aqua-cream
uniform vec3 ground_color      : source_color = vec3(0.08, 0.50, 0.52); // Turquoise ocean bounce
uniform float horizon_curve    : hint_range(0.05, 4.0) = 0.55;
uniform float ground_curve     : hint_range(0.05, 4.0) = 0.35;
uniform float sky_energy       : hint_range(0.1, 4.0)  = 1.15;

group_uniforms Sun;
uniform vec3 sun_color         : source_color = vec3(1.0, 0.94, 0.78);  // Warm sunlight
uniform float sun_disc_size    : hint_range(0.005, 0.2) = 0.035;
uniform float sun_halo_size    : hint_range(0.05, 1.0)  = 0.32;
uniform float sun_halo_energy  : hint_range(0.0, 3.0)   = 0.55;

group_uniforms Stylized_Clouds;
uniform bool enable_clouds     = true;
uniform vec3 cloud_color       : source_color = vec3(0.98, 0.99, 0.97);
uniform float cloud_scale      : hint_range(0.5, 8.0)  = 2.2;
uniform float cloud_coverage   : hint_range(0.0, 1.0)  = 0.45;
uniform float cloud_speed      : hint_range(0.0, 0.2)  = 0.015;

// Simple procedural value noise for optional soft stylized clouds
float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float y = dir.y;

	// 1. Upper sky vs. lower sea-bounce gradient
	vec3 col;
	if (y >= 0.0) {
		float t = pow(clamp(y, 0.0, 1.0), horizon_curve);
		col = mix(sky_horizon_color, sky_top_color, t);
	} else {
		float t = pow(clamp(-y, 0.0, 1.0), ground_curve);
		col = mix(sky_horizon_color, ground_color, t);
	}

	// 2. Optional soft stylized cloud layer above the horizon
	if (enable_clouds && y > 0.02) {
		vec2 cloud_uv = (dir.xz / (y + 0.18)) * cloud_scale + vec2(TIME * cloud_speed, TIME * cloud_speed * 0.4);
		float n = value_noise(cloud_uv) * 0.65 + value_noise(cloud_uv * 2.1 + 3.7) * 0.35;
		float mask = smoothstep(1.0 - cloud_coverage, 1.0 - cloud_coverage + 0.22, n);
		float horizon_fade = smoothstep(0.02, 0.22, y);
		col = mix(col, cloud_color, mask * horizon_fade * 0.65);
	}

	// 3. Sun disc & warm atmospheric halo (tracks DirectionalLight3D automatically)
	if (LIGHT0_ENABLED) {
		float sun_dot = max(dot(dir, normalize(LIGHT0_DIRECTION)), 0.0);
		float disc = smoothstep(1.0 - sun_disc_size * 0.05, 1.0 - sun_disc_size * 0.01, sun_dot);
		float halo = pow(sun_dot, 1.0 / max(sun_halo_size * 0.12, 0.005)) * sun_halo_energy;
		col += sun_color * (disc * 2.5 + halo);
	}

	COLOR = col * sky_energy;
}

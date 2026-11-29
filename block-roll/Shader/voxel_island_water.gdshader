// =============================================================================
// Stylized Voxel Island Water Shader for Godot 4.3+ (Forward+ / Mobile / Compat)
// =============================================================================
// Inspired by isometric turquoise voxel dioramas:
//   - Works with BOTH Orthographic (isometric) and Perspective cameras
//   - Beer-Lambert depth color absorption (bright aqua shallows -> deep teal)
//   - Submerged voxel visibility with subtle screen-space refraction
//   - Soft shoreline contact foam & optional voxel-stepped ripple quantization
//   - 100% procedural (zero external texture files required)
//
// Setup in Godot 4:
//   1. Create a MeshInstance3D (e.g., PlaneMesh with Subdivide W/D = 32, or
//      apply to your Terrain_Water_Block mesh).
//   2. Assign a new ShaderMaterial and load this `.gdshader` file.
//   3. Make sure your ocean plane sits above submerged seabed/rock blocks so
//      depth absorption and shoreline foam can read the geometry underneath.
// =============================================================================

shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_back, specular_schlick_ggx;

// --- Color & Depth Absorption (sampled from the voxel island palette) ---
group_uniforms Water_Colors;
uniform vec3 color_shallow : source_color = vec3(0.18, 0.72, 0.69); // Bright aqua (#2EB8B0)
uniform vec3 color_deep    : source_color = vec3(0.03, 0.36, 0.39); // Rich deep teal (#085C63)
uniform vec3 color_fresnel : source_color = vec3(0.42, 0.86, 0.83); // Grazing sky tint (#6BDBD4)
uniform float depth_fade_distance : hint_range(0.1, 20.0) = 4.5;
uniform float beers_law : hint_range(0.1, 6.0) = 1.6;
uniform float water_opacity_min : hint_range(0.0, 1.0) = 0.28;
uniform float water_opacity_max : hint_range(0.0, 1.0) = 0.94;

// --- Shoreline Foam ---
group_uniforms Shoreline_Foam;
uniform vec3 foam_color : source_color = vec3(0.84, 0.97, 0.96);    // Crisp seafoam (#D6F7F5)
uniform float foam_edge_width : hint_range(0.0, 2.0) = 0.32;
uniform float foam_softness : hint_range(0.01, 0.5) = 0.08;
uniform float foam_opacity : hint_range(0.0, 1.0) = 0.72;
uniform float foam_wave_speed : hint_range(0.0, 4.0) = 1.1;

// --- Surface Waves, Ripples & Refraction ---
group_uniforms Surface_Motion;
uniform float wave_height : hint_range(0.0, 0.25) = 0.03;
uniform float wave_speed : hint_range(0.0, 3.0) = 0.65;
uniform float ripple_scale : hint_range(0.5, 12.0) = 2.6;
uniform float ripple_strength : hint_range(0.0, 0.5) = 0.09;
uniform float refraction_strength : hint_range(0.0, 0.08) = 0.015;
uniform bool voxel_quantize_ripples = false;                        // Enable for blocky pixel ripples
uniform float voxel_steps : hint_range(2.0, 16.0) = 6.0;

// --- PBR Surface Finish ---
group_uniforms Surface_Finish;
uniform float roughness : hint_range(0.0, 1.0) = 0.14;
uniform float specular : hint_range(0.0, 1.0) = 0.55;
uniform float metallic : hint_range(0.0, 1.0) = 0.0;
uniform float fresnel_power : hint_range(1.0, 8.0) = 3.5;

// --- Built-in Screen & Depth Textures ---
uniform sampler2D depth_texture  : hint_depth_texture,  repeat_disable, filter_nearest;
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear_mipmap;

varying vec3 world_pos;

// =============================================================================
// PROCEDURAL VALUE NOISE (NO EXTERNAL TEXTURES NEEDED)
// =============================================================================
float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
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

float water_pattern(vec2 uv, float t) {
	vec2 uv1 = uv * ripple_scale + vec2(t * 0.28, t * 0.19);
	vec2 uv2 = uv * (ripple_scale * 1.45) - vec2(t * 0.22, -t * 0.25);
	float n = (value_noise(uv1) + value_noise(uv2)) * 0.5;
	if (voxel_quantize_ripples) {
		n = floor(n * voxel_steps) / voxel_steps;
	}
	return n;
}

// =============================================================================
// VERTEX SHADER: GENTLE STYLIZED SWELL
// =============================================================================
void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (wave_height > 0.0001) {
		float t = TIME * wave_speed;
		float swell = sin(world_pos.x * 1.1 + t) * cos(world_pos.z * 0.9 + t * 0.8);
		VERTEX.y += swell * wave_height;
		world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	}
}

// =============================================================================
// FRAGMENT SHADER: DEPTH ABSORPTION, REFRACTION & SHORELINE FOAM
// =============================================================================
void fragment() {
	float t = TIME * wave_speed;

	// 1. Procedural ripple normal via finite differences
	float eps = 0.06;
	float h0 = water_pattern(world_pos.xz, t);
	float hx = water_pattern(world_pos.xz + vec2(eps, 0.0), t);
	float hz = water_pattern(world_pos.xz + vec2(0.0, eps), t);
	vec3 ripple_normal = normalize(vec3((h0 - hx) * ripple_strength * 8.0, 1.0, (h0 - hz) * ripple_strength * 8.0));

	// 2. Camera-agnostic linear depth (works for BOTH Orthographic & Perspective)
	float depth_raw = texture(depth_texture, SCREEN_UV).r;
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, depth_raw);
	vec4 view_scene = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	view_scene.xyz /= view_scene.w;
	float water_depth = max((-view_scene.z) - (-VERTEX.z), 0.0);

	// 3. Refracted screen sample (only refract underwater geometry, not above-water cliffs)
	vec2 refract_uv = SCREEN_UV + ripple_normal.xz * refraction_strength * clamp(water_depth, 0.0, 1.0);
	float refract_depth_raw = texture(depth_texture, refract_uv).r;
	vec4 view_refract = INV_PROJECTION_MATRIX * vec4(refract_uv * 2.0 - 1.0, refract_depth_raw, 1.0);
	view_refract.xyz /= view_refract.w;
	float refract_water_depth = (-view_refract.z) - (-VERTEX.z);
	vec2 final_uv = refract_water_depth > 0.0 ? refract_uv : SCREEN_UV;
	vec3 underwater_col = texture(screen_texture, final_uv).rgb;

	// 4. Beer-Lambert depth color absorption (submerged voxels gently fade into teal)
	float depth_factor = clamp(water_depth / depth_fade_distance, 0.0, 1.0);
	float absorption = exp(-water_depth * beers_law / max(depth_fade_distance, 0.001));
	vec3 water_tint = mix(color_deep, color_shallow, clamp(absorption, 0.0, 1.0));

	// Blend refracted submerged geometry with stylized turquoise absorption
	float opacity = mix(water_opacity_min, water_opacity_max, smoothstep(0.0, 1.0, depth_factor));
	vec3 base_col = mix(underwater_col * mix(vec3(1.0), color_shallow * 1.15, 0.45), water_tint, opacity);

	// 5. Soft Fresnel grazing highlight
	float fresnel = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), fresnel_power);
	base_col = mix(base_col, color_fresnel, fresnel * 0.35);

	// 6. Stylized animated shoreline contact foam
	float foam_noise = water_pattern(world_pos.xz * 1.6, TIME * foam_wave_speed);
	float animated_edge = foam_edge_width + sin(TIME * foam_wave_speed * 2.0 + foam_noise * 6.2831) * 0.04;
	float foam_mask = 1.0 - smoothstep(animated_edge - foam_softness, animated_edge + foam_softness, water_depth);
	// Add faint surface crest sparkle on top of ripples
	float crest_sparkle = smoothstep(0.76, 0.92, h0) * 0.14;
	float total_foam = clamp(foam_mask * foam_opacity + crest_sparkle, 0.0, 1.0);

	ALBEDO = mix(base_col, foam_color, total_foam);
	ROUGHNESS = mix(roughness, 0.45, total_foam);
	SPECULAR = specular;
	METALLIC = metallic;
	NORMAL_MAP = vec3(ripple_normal.x * 0.5 + 0.5, ripple_normal.z * 0.5 + 0.5, ripple_normal.y * 0.5 + 0.5);
	NORMAL_MAP_DEPTH = 0.65;
}

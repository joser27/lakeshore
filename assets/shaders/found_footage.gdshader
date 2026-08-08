shader_type canvas_item;
render_mode unshaded;

// Full-screen found-footage / VHS treatment.
// Put this on a full-rect ColorRect above the 3D viewport.

uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;

uniform float grain_strength : hint_range(0.0, 1.0) = 0.18;
uniform float chromatic_aberration : hint_range(0.0, 8.0) = 1.2;
uniform float scanline_strength : hint_range(0.0, 1.0) = 0.12;
uniform float scanline_count : hint_range(64.0, 2048.0) = 720.0;
uniform float vignette_strength : hint_range(0.0, 2.0) = 0.55;
uniform float vignette_softness : hint_range(0.01, 1.0) = 0.45;
uniform float warp_strength : hint_range(0.0, 1.0) = 0.15;
uniform float tape_noise : hint_range(0.0, 1.0) = 0.08;
uniform float bleed : hint_range(0.0, 1.0) = 0.25;
uniform float saturation : hint_range(0.0, 2.0) = 0.85;
uniform float contrast : hint_range(0.5, 2.0) = 1.05;
uniform float brightness : hint_range(0.0, 2.0) = 1.0;
uniform vec4 tint : source_color = vec4(0.82, 0.88, 1.0, 1.0);
uniform float speed : hint_range(0.0, 4.0) = 1.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	float t = TIME * speed;
	vec2 uv = SCREEN_UV;

	// Horizontal tape wobble plus rare head-switching jumps.
	float wobble = sin(uv.y * 120.0 + t * 4.0) * 0.0006;
	wobble += sin(uv.y * 13.0 - t * 1.3) * 0.0015;
	float band = step(0.995, hash(vec2(floor(t * 8.0), floor(uv.y * 24.0))));
	uv.x += (wobble + band * 0.012) * warp_strength * 8.0;

	// Chromatic aberration grows toward the edges of the frame.
	vec2 center_offset = uv - vec2(0.5);
	vec2 ca = center_offset * SCREEN_PIXEL_SIZE.x * chromatic_aberration * 60.0;
	vec3 color;
	color.r = texture(screen_texture, uv + ca).r;
	color.g = texture(screen_texture, uv).g;
	color.b = texture(screen_texture, uv - ca).b;

	// Cheap horizontal luminance bleed, the classic composite-video smear.
	if (bleed > 0.0) {
		vec3 smear = texture(screen_texture, uv - vec2(SCREEN_PIXEL_SIZE.x * 2.0, 0.0)).rgb;
		color = mix(color, max(color, smear * 0.9), bleed);
	}

	// Film grain.
	float grain = hash(uv * vec2(1024.0, 768.0) + vec2(t * 91.7, t * 47.3));
	color += (grain - 0.5) * grain_strength;

	// Dropout streaks.
	float streak = step(0.998, hash(vec2(floor(uv.y * 200.0), floor(t * 20.0))));
	color = mix(color, vec3(0.75), streak * tape_noise);

	// Scanlines.
	float scan = sin(uv.y * scanline_count * 3.14159);
	color *= 1.0 - scanline_strength * (0.5 + 0.5 * scan);

	// Vignette.
	float dist = length(center_offset * vec2(1.1, 1.0));
	float vignette = smoothstep(0.85, 0.85 - vignette_softness, dist);
	color *= mix(1.0, vignette, clamp(vignette_strength, 0.0, 1.0));

	// Grade: desaturate slightly, add contrast, push a cold tint.
	float luma = dot(color, vec3(0.299, 0.587, 0.114));
	color = mix(vec3(luma), color, saturation);
	color = (color - 0.5) * contrast + 0.5;
	color *= tint.rgb * brightness;

	COLOR = vec4(clamp(color, vec3(0.0), vec3(1.0)), 1.0);
}

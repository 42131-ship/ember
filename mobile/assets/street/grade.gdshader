shader_type canvas_item;
render_mode unshaded;

// 城南的胶片：冷暗部、暖高光、轻颗粒与暗角。挂在 CanvasLayer(0)，UI 在它上面。
uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;
uniform float warmth : hint_range(0.0, 1.0) = 0.0;
uniform float night : hint_range(0.0, 1.0) = 0.0;
uniform float vignette : hint_range(0.0, 1.0) = 0.30;
uniform float grain : hint_range(0.0, 0.08) = 0.020;
uniform float contrast : hint_range(0.8, 1.4) = 1.10;
uniform float saturation : hint_range(0.5, 1.5) = 1.05;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec3 c = texture(screen_texture, uv).rgb;
	float l = dot(c, vec3(0.2126, 0.7152, 0.0722));
	c = mix(vec3(l), c, saturation);
	c = (c - 0.42) * contrast + 0.42;
	vec3 shadow_tint = vec3(0.86, 0.97, 1.07);
	vec3 light_tint = vec3(1.09, 1.00, 0.88);
	c *= mix(shadow_tint, light_tint, smoothstep(0.06, 0.70, l));
	c = mix(c, c * vec3(1.10, 1.02, 0.90) + vec3(0.014, 0.006, 0.0), warmth * 0.48);
	c = mix(c, vec3(l) * vec3(0.78, 0.90, 1.03) + c * 0.26, night * 0.35);
	vec2 q = uv - vec2(0.5);
	float len = length(q * vec2(1.0, 0.86));
	float v = 1.0 - smoothstep(0.28, 0.84, len);
	c *= mix(1.0, mix(0.55, 1.0, v), vignette);
	float n = hash21(floor(uv * vec2(1920.0, 1080.0)) + floor(TIME * 24.0));
	c += (n - 0.5) * grain * (1.0 - l * 0.4);
	COLOR = vec4(clamp(c, 0.0, 1.0), 1.0);
}

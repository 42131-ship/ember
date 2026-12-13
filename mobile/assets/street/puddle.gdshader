shader_type spatial;
render_mode cull_disabled, depth_draw_never;
uniform sampler2D pavement : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D water_sky : source_color, repeat_enable, filter_linear_mipmap;
uniform float rain;
uniform float night;
varying vec3 world_at;
void vertex() { world_at=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; }
void fragment() {
	vec3 grit=texture(pavement,world_at.xz*.32).rgb;
	float radius=length((UV-.5)*2.0);
	float shore=1.0-smoothstep(.66,1.0,radius+(grit.r-.45)*.43);
	vec3 direction=normalize((INV_VIEW_MATRIX*vec4(-VIEW,0.0)).xyz);
	vec3 ray=reflect(direction,vec3(0.0,1.0,0.0));
	vec2 sky_uv=vec2(fract(.22+atan(ray.x,ray.z)/6.28318),acos(clamp(ray.y,-1.0,1.0))/3.14159);
	float rings=sin(length(fract(world_at.xz*3.1)-.5)*31.0-TIME*11.5);
	vec3 reflected=texture(water_sky,sky_uv+vec2(rings*.003*rain)).rgb*(.64-.42*night);
	float grazing=pow(1.0-clamp(abs(direction.y),0.0,1.0),3.0);
	ALBEDO=mix(grit*vec3(.105,.12,.13),reflected*.42,.18+.66*grazing);
	ROUGHNESS=.23;
	SPECULAR=.56;
	ALPHA=shore*(.56+rain*.28);
}

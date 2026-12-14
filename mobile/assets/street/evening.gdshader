shader_type sky;
uniform sampler2D cloud_panorama : source_color, filter_linear_mipmap, repeat_enable;
uniform float night : hint_range(0.0,1.0);
uniform float amber : hint_range(0.0,1.0);
uniform float rain;
uniform float haze;
void sky(){
	vec2 p=SKY_COORDS;
	p.x=fract(p.x+0.22+TIME*.00043);
	vec3 photograph=texture(cloud_panorama,p).rgb;
	float gray=dot(photograph,vec3(.25,.57,.18));
	float air=exp(-max(EYEDIR.y,0.0)*4.4);
	vec3 overcast=mix(vec3(gray)*vec3(.76,.86,.98),photograph,.38);
	overcast*=vec3(.50,.58,.64)*(1.0-rain*.43);
	// 地平线余烬：低角度天空染橙，高云保持冷蓝，形成概念图的冷暖对撞。
	float glow=pow(max(0.0,1.0-max(EYEDIR.y,0.0)*1.5),2.0);
	vec3 ember=vec3(.96,.53,.26);
	overcast=mix(overcast,overcast*vec3(1.20,1.00,.85)+ember*glow*.38,amber);
	overcast=mix(overcast,vec3(.29,.34,.37),haze*.42);
	vec3 dusk=overcast*vec3(.20,.27,.40)+vec3(.018,.024,.034);
	COLOR=mix(overcast,dusk,night);
}

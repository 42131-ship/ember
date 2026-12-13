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
	vec3 overcast=mix(vec3(gray)*vec3(.74,.84,.96),photograph,.35);
	overcast=mix(overcast,vec3(.80,.55,.35),air*.17*amber);
	overcast*=vec3(.44,.52,.57)*(1.0-rain*.43);
	overcast=mix(overcast,vec3(.27,.32,.34),haze*.51);
	vec3 dusk=overcast*vec3(.15,.21,.32)+vec3(.009,.012,.020);
	COLOR=mix(overcast,dusk,night);
}

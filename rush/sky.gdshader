shader_type sky;
uniform sampler2D pano:source_color,filter_linear_mipmap,repeat_enable;
uniform float offset=0.;
void sky(){
 float u=atan(EYEDIR.x,-EYEDIR.z)*.159155+.601;
 float v=.546-asin(clamp(EYEDIR.y,-1.,1.))*.352+offset;
 vec3 s=texture(pano,vec2(u,v)).rgb;
 COLOR=s;
}

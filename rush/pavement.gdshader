shader_type spatial;
render_mode cull_disabled,diffuse_lambert,specular_disabled;
uniform sampler2D grain:repeat_enable,filter_linear_mipmap_anisotropic;
void fragment(){
 vec2 a=UV;
 float b=abs(a.x);
 float k=texture(grain,a*.036).r;
 float fine=texture(grain,a*.34).r;
 float n=.95+.29*(k-.5)+.61*(fine-.5);
 vec3 color=COLOR.rgb*n;
 if(COLOR.a>.6){
  float tracks=(1.-smoothstep(.26,.61,abs(b-2.65)))+(1.-smoothstep(.26,.61,abs(b-4.45)));
  color*=1.-.116*tracks;
  float line=1.-smoothstep(.078,.104,b);
  float repeat1=mod(UV.y,12.);
  line*=1.-step(5.,repeat1);
  float shoulder=smoothstep(6.79,6.84,b)*(1.-smoothstep(6.99,7.,b));
  float curb=smoothstep(7.3,7.32,b);
  vec3 paint=vec3(.925,.928,.855);
  if(COLOR.a>.94){
   color=mix(color,paint*n,max(shoulder,line));
   color=mix(color,mix(vec3(.91,.248,.085),paint,step(3.,mod(UV.y,6.)))*n,curb);
  }
 }
 ALBEDO=color;
 if(!FRONT_FACING)NORMAL=-NORMAL;
 ROUGHNESS=.86;
}

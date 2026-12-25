shader_type spatial;
render_mode cull_disabled,diffuse_lambert,specular_disabled;
uniform sampler2D grain:repeat_enable,filter_linear_mipmap_anisotropic;
uniform float night=0.;
void fragment(){
 vec2 a=UV;
 float b=abs(a.x);
 float k=texture(grain,a*.036).r;
 float fine=texture(grain,a*.34).r;
 float n=.95+.29*(k-.5)+.61*(fine-.5);
 vec3 color=COLOR.rgb*n;
 vec3 emit=vec3(0.);
 if(COLOR.a>.6){
  // Subtle wet-sheen dark asphalt contrast at night
  float wet_contrast=mix(1.,.78+.22*k,night);
  color*=wet_contrast;
  float tracks=(1.-smoothstep(.26,.61,abs(b-2.65)))+(1.-smoothstep(.26,.61,abs(b-4.45)));
  color*=1.-(.116+.05*night)*tracks;
  // Subtle night moonlight sheen along smooth tire tracks
  if(night>.001){
   float fres=pow(1.-clamp(abs(dot(NORMAL,VIEW)),0.,1.),3.);
   emit+=vec3(.018,.032,.058)*fres*(.35+.65*tracks)*smoothstep(.35,.75,k)*night;
  }
  // Bridge transverse expansion joints every 28m (matches physics/audio cadence)
  bool is_bridge=(COLOR.a>.95&&COLOR.a<.985)||(COLOR.b-COLOR.r>.076&&COLOR.a>.94);
  if(is_bridge&&b<7.25){
   float jd=abs(mod(UV.y+14.,28.)-14.);
   float joint=1.-smoothstep(.08,.15,jd);
   float bevel=smoothstep(.09,.17,jd)*(1.-smoothstep(.17,.28,jd));
   color=mix(color,vec3(.09,.10,.13)*n,joint*.85);
   color+=vec3(.07,.08,.10)*bevel;
  }
  float line=1.-smoothstep(.072,.096,b);
  float repeat1=mod(UV.y,12.);
  line*=1.-step(5.,repeat1);
  float shoulder=smoothstep(6.77,6.82,b)*(1.-smoothstep(7.00,7.04,b));
  float curb=smoothstep(7.28,7.31,b);
  vec3 white_paint=vec3(.95,.96,.92);
  vec3 center_paint=mix(vec3(.95,.91,.74),vec3(1.,.78,.28),night*.65);
  if(COLOR.a>.94){
   color=mix(color,center_paint*(.88+.12*n),line);
   color=mix(color,white_paint*(.88+.12*n),shoulder);
   float curb_alt=step(3.,mod(UV.y,6.));
   vec3 curb_col=mix(vec3(.96,.22,.07),white_paint,curb_alt);
   color=mix(color,curb_col*(.88+.12*n),curb);
   if(night>.001){
    emit+=center_paint*line*.36*night;
    emit+=white_paint*shoulder*.28*night;
    emit+=curb_col*curb*.20*night;
   }
  }
 }
 ALBEDO=color;
 EMISSION=emit;
 if(!FRONT_FACING)NORMAL=-NORMAL;
 ROUGHNESS=mix(.86,.62,night);
}


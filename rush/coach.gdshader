shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D pano:source_color,filter_linear_mipmap,repeat_enable;
uniform float brake=0.;
uniform float boost=0.;
uniform float finish=0.;
uniform float night=0.;
uniform float backfire=0.;
varying vec3 local;
void vertex(){local=VERTEX;}
float hash31(vec3 p){
 p=fract(p*0.1031);
 p+=dot(p,p.yzx+33.33);
 return fract((p.x+p.y)*p.z);
}
void fragment(){
 vec3 N=normalize((INV_VIEW_MATRIX*vec4(NORMAL,0.)).xyz);
 vec3 V=normalize((INV_VIEW_MATRIX*vec4(VIEW,0.)).xyz);
 if(dot(N,V)<0.)N=-N;
 vec3 R=reflect(-V,N);
 float y=R.y;
 vec3 env=textureLod(pano,vec2(atan(R.x,-R.z)*0.159155+.601,.54-asin(clamp(y,-1.,1.))*.32),1.8).rgb;
 env=mix(vec3(.065,.081,.095),env,smoothstep(-.15,.15,y));
 vec3 night_env=mix(vec3(.018,.032,.064),vec3(.11,.17,.30),smoothstep(-.12,.45,y));
 env=mix(env,env*.24+night_env,night);
 float ndv=clamp(dot(N,V),0.,1.);
 float f=pow(1.-ndv,3.);
 vec3 sun=normalize(vec3(.45,.38,-.8));
 float glare=pow(max(0.,dot(R,sun)),64.);
 vec3 b=COLOR.rgb;
 float type=COLOR.a;
 float day_shade=.61+.29*N.y+.2*max(0.,dot(N,sun));
 float night_shade=.26+.24*N.y+.18*max(0.,dot(N,sun))+.12*f;
 float shade=mix(day_shade,night_shade,night);
 vec3 glare_col=mix(vec3(1.,.8,.64),vec3(.65,.82,1.),night);
 vec3 color=b*shade+env*(.16+.32*f)+vec3(.13)*glare;
 if(type>.95){
  float contour=1.-smoothstep(.01,.28,abs(R.y-.12));
  vec3 paint_base=b;
  float env_mul=1.;
  float glare_mul=1.;
  float contour_mul=1.;
  float flake=0.;
  if(finish>2.5){
   // Chameleon iridescent shift by view angle
   vec3 irid=0.5+0.5*cos(6.28318*(ndv*0.92+R.y*0.28+vec3(0.0,0.33,0.67)));
   float shift_w=clamp(0.45+0.48*pow(1.-ndv,1.35),0.,0.92);
   paint_base=mix(b,mix(b*irid*1.45,irid,0.58),shift_w);
   env_mul=1.22;
   glare_mul=1.18;
  } else if(finish>1.5){
   // Matte stealth
   env_mul=0.22;
   glare_mul=0.14;
   contour_mul=0.28;
  } else if(finish>0.5){
   // Metallic flake sparkle
   vec3 cell=floor(local*135.);
   float h=hash31(cell);
   float spark=smoothstep(0.86,0.995,h)*pow(max(0.,dot(N,normalize(sun+V))),6.);
   flake=spark*(0.55+0.45*ndv);
   env_mul=1.16;
   glare_mul=1.25;
  }
  color=paint_base*(shade+.22*R.y*(1.-night*.45))+env*(.21+.4*f)*env_mul+vec3(.24,.2,.17)*contour*contour_mul*(1.-night*.55)+glare_col*glare*glare_mul;
  color+=mix(vec3(.23,.19,.14),vec3(.10,.15,.24),night)*pow(max(dot(N,sun),0.),16.)*glare_mul;
  color+=mix(vec3(1.,.96,.88),vec3(.75,.9,1.),night)*flake*0.85;
  color*=.60+.4*smoothstep(.12,.78,local.y);
  color+=mix(vec3(.08,.086,.091),vec3(.07,.11,.18),night)*pow(1.-abs(dot(N,V)),4.)*(finish>1.5&&finish<2.5?1.5:1.);
  color+=mix(vec3(.14,.11,.088),vec3(.07,.10,.16),night)*smoothstep(.934,.995,N.y)*smoothstep(.67,.96,abs(local.x))*contour_mul;
 } else if(type>.79){
  color=vec3(.009,.028,.052)+env*(.19+.41*f)+.51*glare*mix(1.,.65,night);
 } else if(type>.65){
  float tail_boost=1.+night*.42+brake*.55;
  color=vec3(1.,.043+.44*brake,.018+.21*brake)*tail_boost;
 } else if(type>.54){
  float lum=dot(b,vec3(.3,.6,.1));
  color=b*(1.+night*(.25+.75*smoothstep(.5,.9,lum)));
 } else if(type>.4){
  color=b*(.57+shade*.48)+(.04+f*.22)*env;
 } else if(type>.26){
  color=b*(.33+.58*shade)+.017*f;
 } else if(type>.15){
  vec3 pipe=mix(vec3(.06,.073,.1),vec3(.15,.86,1.)*(1.+night*.35),boost);
  vec3 fire_col=vec3(1.65,.82,.18)*(1.+night*.25);
  color=mix(pipe,fire_col,clamp(backfire,0.,1.));
 } else if(type<.06){
  color=b*(1.2+night*.9);
 } else {
  color=b*(.55+.5*shade)+env*.34+glare*.52*mix(1.,.7,night);
 }
 ALBEDO=color;
}


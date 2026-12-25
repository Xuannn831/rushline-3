shader_type sky;
uniform sampler2D pano:source_color,filter_linear_mipmap,repeat_enable;
uniform float offset=0.;
uniform float night=0.;
float hash21(vec2 p){
 p=fract(p*vec2(123.34,456.21));
 p+=dot(p,p+45.32);
 return fract(p.x*p.y);
}
float star_layer(vec2 uv,float scale,float thresh,float time_s){
 vec2 gv=fract(uv*scale)-.5;
 vec2 id=floor(uv*scale);
 float h=hash21(id);
 if(h<thresh)return 0.;
 vec2 jitter=(vec2(hash21(id+19.1),hash21(id+47.7))-.5)*.62;
 float d=length(gv-jitter);
 float core=1.0-smoothstep(.015,.16,d);
 float twinkle=.65+.35*sin(time_s*(1.8+fract(h*31.7)*3.4)+h*62.83);
 return core*twinkle*smoothstep(thresh,1.,h);
}
void sky(){
 float u=atan(EYEDIR.x,-EYEDIR.z)*.159155+.601;
 float v=.546-asin(clamp(EYEDIR.y,-1.,1.))*.352+offset;
 vec3 s=texture(pano,vec2(u,v)).rgb;
 if(night>.001){
  float up=clamp(EYEDIR.y,0.,1.);
  vec3 horizon_col=vec3(.038,.078,.155);
  vec3 mid_col=vec3(.011,.026,.068);
  vec3 zenith_col=vec3(.004,.008,.024);
  vec3 night_sky=mix(horizon_col,mid_col,smoothstep(0.,.28,up));
  night_sky=mix(night_sky,zenith_col,smoothstep(.22,.82,up));
  float cloud_hint=dot(s,vec3(.299,.587,.114));
  night_sky+=vec3(.014,.024,.045)*cloud_hint*(1.-up*.7);
  // Horizon moon glow & moon disc aligned with ocean reflection direction
  vec3 moon_dir=normalize(vec3(.416,.24,-.876));
  float mdot=max(0.,dot(normalize(EYEDIR),moon_dir));
  float moon_disc=smoothstep(.9986,.9994,mdot);
  float moon_halo=pow(mdot,28.)*.34+pow(mdot,6.)*.11;
  night_sky+=vec3(.52,.72,.98)*moon_halo+vec3(.92,.96,1.)*moon_disc*1.35;
  // Soft coastal horizon rim
  float hband=exp(-abs(EYEDIR.y)*9.5);
  night_sky+=vec3(.04,.085,.16)*hband*(.55+.45*mdot);
  // Crisp twinkling procedural stars in upper dome
  if(EYEDIR.y>.03){
   vec2 suv=vec2(atan(EYEDIR.x,-EYEDIR.z),asin(clamp(EYEDIR.y,-1.,1.)));
   float mask=smoothstep(.03,.22,EYEDIR.y)*(1.-moon_halo*1.8);
   float st1=star_layer(suv,42.,.945,TIME);
   float st2=star_layer(suv+vec2(3.7,1.9),76.,.965,TIME*1.2);
   vec3 star_tint=mix(vec3(.78,.88,1.),vec3(1.,.93,.80),hash21(floor(suv*42.)));
   night_sky+=star_tint*(st1*1.15+st2*.75)*max(0.,mask);
  }
  s=mix(s,night_sky,night);
 }
 COLOR=s;
}


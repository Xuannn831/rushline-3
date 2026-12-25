shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D pano:source_color,filter_linear_mipmap,repeat_enable;
uniform float brake=0.;
uniform float boost=0.;
varying vec3 local;
void vertex(){local=VERTEX;}
void fragment(){
 vec3 N=normalize((INV_VIEW_MATRIX*vec4(NORMAL,0.)).xyz);
 vec3 V=normalize((INV_VIEW_MATRIX*vec4(VIEW,0.)).xyz);
 if(dot(N,V)<0.)N=-N;
 vec3 R=reflect(-V,N);
 float y=R.y;
 vec3 env=textureLod(pano,vec2(atan(R.x,-R.z)*0.159155+.601,.54-asin(clamp(y,-1.,1.))*.32),1.8).rgb;
 env=mix(vec3(.065,.081,.095),env,smoothstep(-.15,.15,y));
 float ndv=clamp(dot(N,V),0.,1.);
 float f=pow(1.-ndv,3.);
 vec3 sun=normalize(vec3(.45,.38,-.8));
 float glare=pow(max(0.,dot(R,sun)),64.);
 vec3 b=COLOR.rgb;
 float type=COLOR.a;
 float shade=.61+.29*N.y+.2*max(0.,dot(N,sun));
 vec3 color=b*shade+env*(.16+.32*f)+vec3(.13)*glare;
 if(type>.95){
  float contour=1.-smoothstep(.01,.28,abs(R.y-.12));
  color=b*(shade+.22*R.y)+env*(.21+.4*f)+vec3(.24,.2,.17)*contour+vec3(1.,.8,.64)*glare;
  color+=vec3(.23,.19,.14)*pow(max(dot(N,sun),0.),16.);
  color*=.60+.4*smoothstep(.12,.78,local.y);
  color+=vec3(.08,.086,.091)*pow(1.-abs(dot(N,V)),4.);
  color+=vec3(.14,.11,.088)*smoothstep(.934,.995,N.y)*smoothstep(.67,.96,abs(local.x));
 } else if(type>.79){
  color=vec3(.009,.028,.052)+env*(.19+.41*f)+.51*glare;
 } else if(type>.65){
  color=vec3(1.,.043+.44*brake,.018+.21*brake);
 } else if(type>.54){
  color=b;
 } else if(type>.4){
  color=b*(.57+shade*.48)+(.04+f*.22)*env;
 } else if(type>.26){
  color=b*(.33+.58*shade)+.017*f;
 } else if(type>.15){
  color=mix(vec3(.06,.073,.1),vec3(.15,.86,1.),boost);
 } else {
  color=b*(.55+.5*shade)+env*.34+glare*.52;
 }
 ALBEDO=color;
}

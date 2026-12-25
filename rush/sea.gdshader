shader_type spatial;
render_mode unshaded,cull_disabled;
uniform sampler2D noise_map:repeat_enable,filter_linear_mipmap;
uniform float daylight=0.;
uniform float night=0.;
varying vec3 pos;
void vertex(){pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
 vec2 a=pos.xz*vec2(.015,.085);
 float n=texture(noise_map,a*.17+TIME*.0075).r*.72+texture(noise_map,a*.063-TIME*.005).r*.28;
 vec3 V=normalize((INV_VIEW_MATRIX*vec4(VIEW,0.)).xyz);
 float rim=pow(1.-abs(V.y),6.);
 vec3 water=mix(vec3(.022,.309,.353),vec3(.19,.419,.506),rim);
 float l=pow(max(0.,dot(normalize(-V.xz),normalize(vec2(.416,-1.)))),66.);
 water+=vec3(.05,.146,.141)*(n-.42)*2.1;
 water+=mix(vec3(1.,.558,.156),vec3(.57,.87,.92),daylight)*l*(.4+smoothstep(.51,.65,n)*.62)*rim;
 if(night>.001){
  vec3 night_water=mix(vec3(.008,.026,.064),vec3(.034,.086,.168),rim);
  night_water+=vec3(.016,.045,.082)*(n-.42)*2.0;
  float ml=pow(max(0.,dot(normalize(-V.xz),normalize(vec2(.416,-1.)))),48.);
  float sparkle=smoothstep(.47,.68,n);
  night_water+=vec3(.62,.86,1.)*ml*(.35+sparkle*.95)*(.35+.65*rim);
  night_water+=vec3(.14,.28,.48)*pow(max(0.,dot(normalize(-V.xz),normalize(vec2(.416,-1.)))),12.)*.18*rim;
  water=mix(water,night_water,night);
 }
 ALBEDO=water;
}


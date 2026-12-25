shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never;
void fragment(){
 vec2 a=abs(UV-.5)*2.;
 ALBEDO=vec3(.007,.011,.02);
 ALPHA=(1.-smoothstep(.46,1.,length(a*a)))*.83;
}

shader_type spatial;
render_mode cull_disabled,unshaded,depth_draw_opaque;
uniform sampler2D leaves:source_color,filter_linear_mipmap;
void vertex(){
 vec3 p=MODEL_MATRIX[3].xyz;
}
void fragment(){
 vec4 t=texture(leaves,UV);
 if(t.a<.49)discard;
 ALBEDO=t.rgb*COLOR.rgb;
}

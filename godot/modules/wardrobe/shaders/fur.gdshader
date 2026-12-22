shader_type spatial;
uniform vec4 fur_color : source_color = vec4(1.0);
void fragment() { ALBEDO = fur_color.rgb; }

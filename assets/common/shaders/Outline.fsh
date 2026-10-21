varying vec2 v_texCoord;
varying vec4 v_fragmentColor;

uniform vec3 u_color;
uniform float u_alpha;
uniform float u_stroke;

void main(void)
{
    vec2 size = vec2(0.001 * u_stroke, 0.001 * u_stroke);

    float l = texture2D(CC_Texture0, v_texCoord + vec2(-size.x, 0)).a;
    float u = texture2D(CC_Texture0, v_texCoord + vec2(0, size.y)).a;
    float r = texture2D(CC_Texture0, v_texCoord + vec2(size.x, 0)).a;
    float d = texture2D(CC_Texture0, v_texCoord + vec2(0, -size.y)).a;
    float lu = texture2D(CC_Texture0, v_texCoord + vec2(-size.x, size.y)).a;
    float ru = texture2D(CC_Texture0, v_texCoord + vec2(size.x, size.y)).a;
    float ld = texture2D(CC_Texture0, v_texCoord + vec2(-size.x, -size.y)).a;
    float rd = texture2D(CC_Texture0, v_texCoord + vec2(size.x, -size.y)).a;

    vec4 color = texture2D(CC_Texture0, v_texCoord);
    float _outline = min(1.0, l+r+u+d+lu+ru+ld+rd) - color.a;
    float _inline = (1.0 - l * r * u * d * lu * ru * rd * ld) * color.a;

    vec4 line_color = vec4(u_color.r, u_color.g, u_color.b, u_alpha * color.a);
    vec4 outlined_result = mix(color, line_color, _outline + _inline);
    gl_FragColor = v_fragmentColor * mix(color, outlined_result, outlined_result.a);
}
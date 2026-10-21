varying vec2 v_texCoord;
varying vec2 v_transformTexCoord;
varying vec4 v_fragmentColor;

uniform float u_wr;
uniform float u_wg;
uniform float u_wb;

void main()
{
    gl_FragColor = v_fragmentColor * texture2D(CC_Texture0, v_texCoord);
    float gray = gl_FragColor.r * u_wr + gl_FragColor.g * u_wg + gl_FragColor.b * u_wb;
    gl_FragColor.rgb = vec3(gray);
}